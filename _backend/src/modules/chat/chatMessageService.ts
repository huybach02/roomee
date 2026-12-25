import { injectable } from "tsyringe";
import { EntityManager } from "typeorm";
import { AppDataSource } from "../../config/data-source.js";
import { Conversation } from "../../entities/conversation.js";
import {
  ListingCardPayload,
  Message,
  SystemMessagePayload,
} from "../../entities/message.js";
import { MessageMention } from "../../entities/messageMention.js";
import { User } from "../../entities/user.js";
import { ChatQueue } from "../../queues/chat/chatQueue.js";
import { ImageCleanupQueue } from "../../queues/image/imageCleanupQueue.js";
import { Rooms } from "../../realtime/realtimeRooms.js";
import { RealtimeService } from "../../realtime/realtimeService.js";
import {
  RealtimeAction,
  type RealtimeActionType,
  RealtimeEntity,
  type RealtimeEntityType,
} from "../../realtime/realtimeTypes.js";
import { ConversationRepository } from "../../repositories/conversationRepository.js";
import { MessageMentionRepository } from "../../repositories/messageMentionRepository.js";
import {
  MessageReactionRepository,
  type MessageReactionRow,
} from "../../repositories/messageReactionRepository.js";
import { MessageRepository } from "../../repositories/messageRepository.js";
import { UserRepository } from "../../repositories/userRepository.js";
import { ImageService } from "../../services/imageService.js";
import { AppError } from "../../utils/appError.js";
import {
  CHAT_MAX_PINS,
  CHAT_RECALL_WINDOW_MINUTES,
  ConversationType,
  ImageEntityType,
  MessageSenderRole,
  MessageType,
  MessageVisibility,
} from "../../utils/constanst.js";
import { t } from "../../utils/i18n.js";
import { SendMessageDto } from "./chatSchema.js";

export interface MentionDto {
  userId: string;
  name: string | null;
  isOwner: boolean;
}

export type ReactionDto = Omit<MessageReactionRow, "messageId">;

export interface MessageDto {
  id: string;
  seq: string;
  conversationId: string;
  type: MessageType;
  visibility: MessageVisibility;
  senderRole: MessageSenderRole;
  sender: { id: string; name: string | null } | null;
  content: string | null;
  mentions: MentionDto[];
  images: { url: string; thumbnailUrl: string }[];
  reactions: ReactionDto[];
  pinnedAt: Date | null;
  /** Nội dung và ảnh đã bị xoá. */
  isRecalled: boolean;
  listing: ListingCardPayload | null;
  system: {
    event: SystemMessagePayload["event"];
    targetName: string | null;
    targetRole: MessageSenderRole | null;
  } | null;
  clientId: string | null;
  /** Tin được trả lời; tin đó lại trả lời tin khác thì không lấy tiếp. */
  replyTo: Omit<MessageDto, "replyTo"> | null;
  createdAt: Date;
}

export interface SendMessageResult {
  conversationId: string;
  messages: MessageDto[];
}

/** Một người của phía bên kia đã đọc tới đâu. */
export interface ReadReceiptDto {
  /** null khi trả cho người thuê: chỉ biết khu trọ đã xem, không biết là ai. */
  userId: string | null;
  name: string | null;
  seq: string;
}

export interface TypingDto {
  userId: string;
  name: string | null;
  senderRole: MessageSenderRole;
}

const minSeq = (a: string, b: string): string => (BigInt(a) < BigInt(b) ? a : b);

export type NewMessage = Pick<Message, "type" | "senderRole"> &
  Partial<Message>;

/** Các tin chèn quanh tin của người dùng trong cùng một lần gửi. */
interface ExtraMessages {
  before?: NewMessage[];
  after?: NewMessage[];
}

/** Kết quả của một transaction ghi tin, dùng để báo realtime sau commit. */
interface WriteResult {
  conversation: Conversation;
  messages: Message[];
}

/**
 * Ghi tin, báo realtime và dựng dữ liệu tin, dùng chung cho mọi loại cuộc trò chuyện.
 * Không kiểm tra quyền: nơi gọi phải kiểm tra trước.
 */
@injectable()
export class ChatMessageService {
  constructor(
    private conversationRepository: ConversationRepository,
    private messageRepository: MessageRepository,
    private mentionRepository: MessageMentionRepository,
    private reactionRepository: MessageReactionRepository,
    private userRepository: UserRepository,
    private imageService: ImageService,
    private realtimeService: RealtimeService,
    private chatQueue: ChatQueue,
    private imageCleanupQueue: ImageCleanupQueue,
  ) {}

  // ─── Ghi tin ─────────────────────────────────────────────────

  public async sendMessage(input: {
    senderId: string;
    senderRole: MessageSenderRole;
    dto: SendMessageDto;
    visibility?: MessageVisibility;
    mentionedIds?: string[];
    resolveConversationId: (manager: EntityManager) => Promise<string>;
    beforeSave: (
      manager: EntityManager,
      conversationId: string,
    ) => Promise<ExtraMessages>;
  }): Promise<SendMessageResult> {
    const {
      senderId,
      senderRole,
      dto,
      visibility = MessageVisibility.ALL,
      mentionedIds = [],
    } = input;

    const result = await AppDataSource.transaction(async (manager) => {
      const conversation = await this.lockOrFail(
        manager,
        await input.resolveConversationId(manager),
      );

      // Kiểm tra sau khi khoá để hai lần gửi lại cùng lúc không cùng ghi.
      const sent = await this.messageRepository.findByClientId(
        manager,
        conversation.id,
        dto.clientId,
      );
      if (sent) {
        const messages = await this.messageRepository.findSentTogether(
          manager,
          conversation.id,
          sent.id,
          senderRole === MessageSenderRole.TENANT,
        );
        return { conversation, messages, messageId: sent.id };
      }
      if (
        dto.replyToId &&
        !(await this.messageRepository.isReplyable(
          manager,
          conversation.id,
          dto.replyToId,
          visibility === MessageVisibility.ALL,
        ))
      ) {
        throw AppError.badRequest(t("chat.invalidReply"));
      }

      const { before = [], after = [] } = await input.beforeSave(
        manager,
        conversation.id,
      );
      const messages = await this.saveMessages(manager, conversation.id, [
        ...before,
        {
          type:
            dto.imagePaths.length > 0 ? MessageType.IMAGE : MessageType.TEXT,
          visibility,
          senderRole,
          senderId,
          content: dto.content || null,
          clientId: dto.clientId,
          replyToId: dto.replyToId ?? null,
        },
        ...after,
      ]);
      const { id: messageId, seq } = messages[before.length];
      await this.imageService.attachToMessage(
        manager,
        messageId,
        dto.imagePaths,
        senderId,
      );
      await manager.save(
        MessageMention,
        mentionedIds.map((userId) =>
          manager.create(MessageMention, {
            messageId,
            userId,
            conversationId: conversation.id,
            seq,
          }),
        ),
      );
      const previousSeq = await this.conversationRepository.findReadSeq(
        conversation.id,
        senderId,
        manager,
      );
      await this.conversationRepository.markRead(
        conversation.id,
        senderId,
        messages[messages.length - 1].seq,
        manager,
      );
      return { conversation, messages, messageId, previousSeq };
    });

    const messages = await this.toMessageDtos(result.messages);
    // Gửi lại cũng báo, phòng khi lần trước server dừng ngay sau commit.
    // Không trùng: app gộp tin theo `id`, hàng đợi bỏ qua jobId đã có.
    this.emitWritten(result.conversation, messages);
    if (result.previousSeq !== undefined) {
      // Gửi tin nghĩa là đã đọc các tin trước đó.
      await this.emitRead(
        result.conversation,
        senderId,
        result.previousSeq,
        result.conversation.lastMessageSeq,
      );
    }
    // Không chờ: tin đã lưu, hàng đợi lỗi chỉ làm mất push.
    this.chatQueue
      .addPushJob({ messageId: result.messageId })
      .catch((error) => {
        console.error("[ChatService] Failed to enqueue push:", error);
      });
    return { conversationId: result.conversation.id, messages };
  }

  /** Thu hồi tin của chính mình ở mọi phía; thu hồi lại tin đã thu hồi thì không làm gì. */
  public async recall(
    userId: string,
    conversationId: string,
    messageId: string,
  ): Promise<MessageDto> {
    const result = await AppDataSource.transaction(async (manager) => {
      const conversation = await this.lockOrFail(manager, conversationId);
      const message = await manager.findOneBy(Message, {
        id: messageId,
        conversationId,
      });
      if (!message) throw AppError.notFound(t("chat.messageNotFound"));
      if (
        message.senderId !== userId ||
        ![MessageType.TEXT, MessageType.IMAGE].includes(message.type)
      ) {
        throw AppError.forbidden(t("chat.cannotRecall"));
      }
      if (message.recalledAt) return { conversation, removedImageIds: [] };

      if (!(await this.messageRepository.recall(manager, messageId))) {
        throw AppError.conflict(
          t("chat.recallExpired", { minutes: CHAT_RECALL_WINDOW_MINUTES }),
        );
      }
      const removedImageIds = await this.imageService.detachFromMessage(
        manager,
        messageId,
      );
      const last = await this.messageRepository.findLastPublicByUser(
        manager,
        conversationId,
      );
      await this.conversationRepository.updateLastMessage(
        manager,
        conversationId,
        { awaitingReply: last?.senderRole === MessageSenderRole.TENANT },
      );
      return { conversation, removedImageIds };
    });

    const [message] = await this.toMessageDtos(
      await this.messageRepository.findByIds([messageId]),
    );
    this.emitWritten(result.conversation, [message], RealtimeAction.UPDATED);
    if (result.removedImageIds.length > 0) {
      // Không chờ: hàng đợi lỗi thì cron dọn ảnh tạm vẫn xoá file.
      this.imageCleanupQueue
        .addCleanupJob(result.removedImageIds)
        .catch((error) => {
          console.error("[ChatService] Failed to enqueue cleanup:", error);
        });
    }
    return message;
  }

  /**
   * Ghim hoặc bỏ ghim, kèm tin hệ thống báo cho những người thấy được tin đó.
   * Trả về tin vừa đổi rồi tới tin hệ thống; không có gì đổi thì chỉ có tin.
   */
  public async setPinned(input: {
    userId: string;
    role: MessageSenderRole;
    conversationId: string;
    messageId: string;
    isPinned: boolean;
  }): Promise<MessageDto[]> {
    const { userId, role, conversationId, messageId, isPinned } = input;

    const result = await AppDataSource.transaction(
      async (manager): Promise<WriteResult> => {
        const conversation = await this.lockOrFail(manager, conversationId);
        const message = await manager.findOneBy(Message, { id: messageId });
        const isAllowed = await this.messageRepository.isReplyable(
          manager,
          conversationId,
          messageId,
          role === MessageSenderRole.TENANT,
        );
        if (!message || !isAllowed) {
          throw AppError.notFound(t("chat.messageNotFound"));
        }
        if ((message.pinnedAt !== null) === isPinned) {
          return { conversation, messages: [] };
        }

        if (isPinned) {
          const count = await this.messageRepository.countPinned(
            manager,
            conversationId,
            message.visibility,
          );
          if (count >= CHAT_MAX_PINS) {
            throw AppError.conflict(t("chat.pinLimit", { max: CHAT_MAX_PINS }));
          }
        }
        await manager.update(
          Message,
          { id: messageId },
          { pinnedAt: isPinned ? new Date() : null },
        );
        return {
          conversation,
          messages: await this.saveMessages(manager, conversationId, [
            {
              type: MessageType.SYSTEM,
              senderRole: MessageSenderRole.SYSTEM,
              // Tin báo ghim ghi chú nội bộ cũng phải là nội bộ.
              visibility: message.visibility,
              payload: {
                event: isPinned ? "pinned" : "unpinned",
                targetUserId: userId,
                targetRole: role,
              },
              replyToId: messageId,
            },
          ]),
        };
      },
    );

    const [message, ...notices] = await this.toMessageDtos([
      ...(await this.messageRepository.findByIds([messageId])),
      ...result.messages,
    ]);
    if (notices.length > 0) {
      this.emitMessages(
        result.conversation,
        [message],
        RealtimeAction.UPDATED,
      );
      this.emitWritten(result.conversation, notices);
    }
    return [message, ...notices];
  }

  /** Không tính là tin mới: không push, không đổi số chưa đọc và thứ tự cuộc trò chuyện. */
  public async react(
    userId: string,
    conversationId: string,
    messageId: string,
    emoji: string | null,
    publicOnly: boolean,
  ): Promise<MessageDto> {
    const conversation = await AppDataSource.transaction(async (manager) => {
      // Khoá để không thả vào tin đang được thu hồi.
      const conversation = await this.lockOrFail(manager, conversationId);
      const isAllowed = await this.messageRepository.isReplyable(
        manager,
        conversationId,
        messageId,
        publicOnly,
      );
      if (!isAllowed) throw AppError.notFound(t("chat.messageNotFound"));
      await this.reactionRepository.setReaction(
        manager,
        messageId,
        userId,
        emoji,
      );
      return conversation;
    });

    const [message] = await this.toMessageDtos(
      await this.messageRepository.findByIds([messageId]),
    );
    this.emitMessages(conversation, [message], RealtimeAction.UPDATED);
    return message;
  }

  /** Xoá tin chỉ ở phía `userId`. */
  public async hide(
    conversation: Conversation,
    userId: string,
    messageId: string,
    publicOnly: boolean,
  ): Promise<void> {
    const { id, workspaceId } = conversation;
    const [message] = await this.messageRepository.findByIds([messageId]);
    if (
      message?.conversationId !== id ||
      message.type === MessageType.SYSTEM ||
      (publicOnly && message.visibility !== MessageVisibility.ALL)
    ) {
      throw AppError.notFound(t("chat.messageNotFound"));
    }

    await this.messageRepository.hide(messageId, userId);
    const room = Rooms.user(userId);
    this.realtimeService.emit(room, {
      entity: RealtimeEntity.CHAT_MESSAGE,
      action: RealtimeAction.DELETED,
      id: messageId,
      workspaceId,
    });
    this.realtimeService.emit(room, {
      entity: this.entityOf(conversation),
      action: RealtimeAction.UPDATED,
      id,
      workspaceId,
    });
  }

  /** Đổi thành viên và ghi tin hệ thống kèm theo; `change` trả về null nghĩa là không có gì đổi. */
  public async changeMembers(
    conversationId: string,
    change: (manager: EntityManager) => Promise<NewMessage | null>,
  ): Promise<void> {
    const result = await AppDataSource.transaction(
      async (manager): Promise<WriteResult | null> => {
        const conversation = await this.lockOrFail(manager, conversationId);
        const message = await change(manager);
        if (!message) return null;
        return {
          conversation,
          messages: await this.saveMessages(manager, conversationId, [message]),
        };
      },
    );
    if (!result) return;

    this.emitWritten(
      result.conversation,
      await this.toMessageDtos(result.messages),
    );
  }

  /** `isShared`: phía bên kia được biết người này đã xem. */
  public async markRead(
    conversation: Conversation,
    userId: string,
    seq: string,
    maxSeq: string,
    isShared: boolean = true,
  ): Promise<void> {
    // Không cho đánh dấu vượt quá tin cuối, nếu không tin đến sau sẽ bị coi là đã đọc.
    const readSeq = minSeq(seq, maxSeq);
    const previousSeq = await this.conversationRepository.findReadSeq(
      conversation.id,
      userId,
    );
    await this.conversationRepository.markRead(
      conversation.id,
      userId,
      readSeq,
    );
    this.realtimeService.emit(Rooms.user(userId), {
      entity: this.entityOf(conversation),
      action: RealtimeAction.UPDATED,
      id: conversation.id,
      workspaceId: conversation.workspaceId,
    });
    if (isShared) {
      await this.emitRead(conversation, userId, previousSeq, readSeq);
    }
  }

  /** Báo cho những người khác đang xem là người này đang nhập tin gửi cho họ. */
  public async notifyTyping(
    conversation: Conversation,
    userId: string,
    senderRole: MessageSenderRole,
  ): Promise<void> {
    const rooms = this.roomsOf(conversation, true);
    const names = await this.findUserNames([userId]);
    const typing: TypingDto = {
      userId,
      name: names.get(userId) ?? null,
      senderRole,
    };
    this.realtimeService.emit(
      // Người thuê đang nhập thì không cần báo lại cho máy khác của chính họ.
      rooms.filter((room) => room !== Rooms.user(userId)),
      {
        entity: RealtimeEntity.CHAT_TYPING,
        action: RealtimeAction.UPDATED,
        id: conversation.id,
        workspaceId: conversation.workspaceId,
        data: typing,
      },
    );
  }

  /** Báo cho phía bên kia là `userId` đã đọc thêm; không có gì mới với họ thì không báo. */
  private async emitRead(
    conversation: Conversation,
    userId: string,
    previousSeq: string,
    seq: string,
  ): Promise<void> {
    const { id, workspaceId, type, tenantId, lastPublicMessageSeq } =
      conversation;
    const isTenantChat = type === ConversationType.TENANT;
    const isForTenant = isTenantChat && userId !== tenantId;
    // Với khách chỉ tính tới tin công khai cuối, nếu không sẽ đoán ra có ghi chú nội bộ.
    const visibleSeq = isTenantChat ? minSeq(seq, lastPublicMessageSeq) : seq;
    if (BigInt(visibleSeq) <= BigInt(previousSeq)) return;

    const receipt: ReadReceiptDto = isForTenant
      ? { userId: null, name: null, seq: visibleSeq }
      : {
          userId,
          name: (await this.findUserNames([userId])).get(userId) ?? null,
          seq: visibleSeq,
        };
    let rooms = this.roomsOf(conversation, false);
    if (isForTenant && tenantId) rooms = [Rooms.user(tenantId)];
    this.realtimeService.emit(rooms, {
      entity: RealtimeEntity.CHAT_READ,
      action: RealtimeAction.UPDATED,
      id,
      workspaceId,
      ...(isForTenant && { actorId: null }),
      data: receipt,
    });
  }

  /** Lưu lần lượt để thứ tự `seq` đúng thứ tự trong mảng, rồi cập nhật tin cuối của cuộc trò chuyện. */
  private async saveMessages(
    manager: EntityManager,
    conversationId: string,
    inputs: NewMessage[],
  ): Promise<Message[]> {
    const messages: Message[] = [];
    for (const input of inputs) {
      messages.push(
        await manager.save(
          Message,
          manager.create(Message, {
            visibility: MessageVisibility.ALL,
            ...input,
            conversationId,
          }),
        ),
      );
    }

    const newestFirst = [...messages].reverse();
    const last = newestFirst[0];
    const lastPublic = newestFirst.find(
      (message) => message.visibility === MessageVisibility.ALL,
    );
    // Ghi chú nội bộ chưa phải là câu trả lời cho người thuê.
    const lastByUser = newestFirst.find(
      (message) =>
        message.type !== MessageType.SYSTEM &&
        message.visibility === MessageVisibility.ALL,
    );
    await this.conversationRepository.updateLastMessage(
      manager,
      conversationId,
      {
        lastMessageId: last.id,
        lastMessageSeq: last.seq,
        ...(lastPublic && {
          lastPublicMessageId: lastPublic.id,
          lastPublicMessageSeq: lastPublic.seq,
        }),
        ...(lastByUser && {
          awaitingReply: lastByUser.senderRole === MessageSenderRole.TENANT,
        }),
      },
    );
    return messages;
  }

  private async lockOrFail(
    manager: EntityManager,
    id: string,
  ): Promise<Conversation> {
    const conversation = await this.conversationRepository.lockById(
      manager,
      id,
    );
    if (!conversation) throw AppError.notFound(t("chat.notFound"));
    return conversation;
  }

  /** Gọi sau khi commit. `conversation` là trạng thái trước khi ghi. */
  private emitWritten(
    conversation: Conversation,
    messages: MessageDto[],
    action: RealtimeActionType = RealtimeAction.CREATED,
  ): void {
    this.emitMessages(conversation, messages, action);

    const { id, workspaceId, lastMessageId } = conversation;
    this.realtimeService.emit(this.roomsFor(conversation, messages), {
      entity: this.entityOf(conversation),
      action: lastMessageId ? RealtimeAction.UPDATED : RealtimeAction.CREATED,
      id,
      workspaceId,
    });
  }

  private emitMessages(
    conversation: Conversation,
    messages: MessageDto[],
    action: RealtimeActionType,
  ): void {
    for (const message of messages) {
      this.realtimeService.emit(this.roomsFor(conversation, [message]), {
        entity: RealtimeEntity.CHAT_MESSAGE,
        action,
        id: message.id,
        workspaceId: conversation.workspaceId,
        data: message,
      });
    }
  }

  /** Chat nội bộ dùng entity riêng để danh sách khách thuê không phải tải lại. */
  private entityOf({ type }: Conversation): RealtimeEntityType {
    return type === ConversationType.TENANT
      ? RealtimeEntity.CONVERSATION
      : RealtimeEntity.INTERNAL_CONVERSATION;
  }

  /** Người thuê chỉ được báo khi có ít nhất một tin công khai. */
  private roomsFor(
    conversation: Conversation,
    messages: MessageDto[],
  ): string[] {
    return this.roomsOf(
      conversation,
      messages.some((message) => message.visibility === MessageVisibility.ALL),
    );
  }

  /** Những phòng thấy được cuộc trò chuyện. Tin 1-1 chỉ báo cho hai người trong cuộc. */
  private roomsOf(
    {
      type,
      workspaceId,
      tenantId,
      directUserLowId,
      directUserHighId,
    }: Conversation,
    includeTenant: boolean,
  ): string[] {
    if (type === ConversationType.INTERNAL_GROUP) {
      return [Rooms.workspace(workspaceId)];
    }
    if (type === ConversationType.INTERNAL_DIRECT) {
      return [directUserLowId, directUserHighId]
        .filter((userId) => userId !== null)
        .map(Rooms.user);
    }

    const workspaceRoom = Rooms.workspaceModule(workspaceId, "chat");
    return tenantId && includeTenant
      ? [workspaceRoom, Rooms.user(tenantId)]
      : [workspaceRoom];
  }

  // ─── Dựng DTO ────────────────────────────────────────────────

  public async toMessageDtos(messages: Message[]): Promise<MessageDto[]> {
    const replied = await this.messageRepository.findByIds([
      ...new Set(
        messages.flatMap((message) => message.replyToId ?? []),
      ),
    ]);
    const dtos = await this.buildMessageDtos([...messages, ...replied]);
    const repliedDtos = new Map(
      dtos.slice(messages.length).map((dto) => [dto.id, dto]),
    );
    return messages.map((message, index) => ({
      ...dtos[index],
      replyTo: repliedDtos.get(message.replyToId ?? "") ?? null,
    }));
  }

  private async buildMessageDtos(
    messages: Message[],
  ): Promise<Omit<MessageDto, "replyTo">[]> {
    const targetIdOf = (message: Message): string | null =>
      message.type === MessageType.SYSTEM
        ? (message.payload as SystemMessagePayload).targetUserId
        : null;

    const mentions = await this.mentionRepository.findByMessages(
      messages.map((message) => message.id),
    );
    const reactions = await this.reactionRepository.findByMessages(
      messages.map((message) => message.id),
    );
    const images = await this.imageService.getImagesMap(
      ImageEntityType.MESSAGE,
      messages
        .filter(
          (message) =>
            message.type === MessageType.IMAGE && !message.recalledAt,
        )
        .map((message) => message.id),
    );
    const names = await this.findUserNames(
      messages.flatMap((message) => [message.senderId, targetIdOf(message)]),
    );

    return messages.map((message) => {
      const targetId = targetIdOf(message);
      return {
        id: message.id,
        seq: message.seq,
        conversationId: message.conversationId,
        type: message.type,
        visibility: message.visibility,
        senderRole: message.senderRole,
        sender: message.senderId
          ? { id: message.senderId, name: names.get(message.senderId) ?? null }
          : null,
        content: message.content ?? null,
        mentions: mentions
          .filter((mention) => mention.messageId === message.id)
          .map(({ userId, name, isOwner }) => ({ userId, name, isOwner })),
        images: (images.get(message.id) ?? []).map(({ url, path }) => ({
          url,
          thumbnailUrl: this.imageService.buildThumbnailUrl(path),
        })),
        reactions: reactions
          .filter((reaction) => reaction.messageId === message.id)
          .map(({ messageId: _, ...reaction }) => reaction),
        pinnedAt: message.pinnedAt ?? null,
        isRecalled: message.recalledAt != null,
        listing:
          message.type === MessageType.LISTING
            ? (message.payload as ListingCardPayload)
            : null,
        system: targetId
          ? {
              event: (message.payload as SystemMessagePayload).event,
              targetName: names.get(targetId) ?? null,
              targetRole:
                (message.payload as SystemMessagePayload).targetRole ?? null,
            }
          : null,
        clientId: message.clientId ?? null,
        createdAt: message.createdAt,
      };
    });
  }

  /** Gồm cả tài khoản đã xoá mềm để tin cũ vẫn hiện tên. */
  public async findUserNames(
    userIds: (string | null)[],
  ): Promise<Map<string, string | null>> {
    const ids = [...new Set(userIds.filter((id) => id !== null))];
    if (ids.length === 0) return new Map();

    const users: Pick<User, "id" | "fullName">[] = await this.userRepository
      .createQueryBuilder("user")
      .withDeleted()
      .select(["user.id", "user.fullName"])
      .where("user.id IN (:...ids)", { ids })
      .getMany();
    return new Map(users.map((user) => [user.id, user.fullName]));
  }

  /** id tin cuối → tin hiện ở dòng xem trước. `viewerId` đã xoá tin cuối thì lấy tin liền trước còn thấy được. */
  public async findLastMessageMap(
    ids: (string | null)[],
    viewerId: string,
    publicOnly: boolean,
  ): Promise<Map<string, MessageDto>> {
    const messages = await this.messageRepository.findByIds(
      ids.filter((id) => id !== null),
    );
    const hiddenIds = await this.messageRepository.findHiddenIds(
      messages.map((message) => message.id),
      viewerId,
    );
    const shown = await Promise.all(
      messages.map(async (message) =>
        hiddenIds.has(message.id)
          ? this.messageRepository.findPage(message.conversationId, {
              limit: 1,
              publicOnly,
              viewerId,
            })
          : [message],
      ),
    );
    const dtos = await this.toMessageDtos(shown.flat());
    const byId = new Map(dtos.map((dto) => [dto.id, dto]));
    return new Map(
      messages.flatMap((message, index) => {
        const dto = byId.get(shown[index][0]?.id ?? "");
        return dto ? [[message.id, dto] as const] : [];
      }),
    );
  }
}
