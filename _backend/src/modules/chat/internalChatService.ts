import { injectable } from "tsyringe";
import { Conversation } from "../../entities/conversation.js";
import { User } from "../../entities/user.js";
import { Workspace } from "../../entities/workspace.js";
import { ConversationRepository } from "../../repositories/conversationRepository.js";
import { MessageRepository } from "../../repositories/messageRepository.js";
import { RoleAssignmentRepository } from "../../repositories/roleAssignmentRepository.js";
import { UserRepository } from "../../repositories/userRepository.js";
import { WorkspaceRepository } from "../../repositories/workspaceRepository.js";
import { WorkspaceStaffRepository } from "../../repositories/workspaceStaffRepository.js";
import { PermissionService } from "../../services/permissionService.js";
import { AppError } from "../../utils/appError.js";
import { parseMentionIds } from "../../utils/chatMention.js";
import { ConversationType, MessageSenderRole } from "../../utils/constanst.js";
import { t } from "../../utils/i18n.js";
import { NotificationService } from "../notification/notificationService.js";
import {
  ChatMessageService,
  MentionDto,
  MessageDto,
  ReadReceiptDto,
  SendMessageResult,
} from "./chatMessageService.js";
import { MessageQueryDto, ReactDto, SendMessageDto } from "./chatSchema.js";
import { ChatWorkspaceDto, toWorkspaceDto } from "./chatService.js";

/** `left`: không còn ở khu trọ. Chỉ `active` mới nhắn được. */
export type InternalUserState = "active" | "on_leave" | "locked" | "left";

export interface InternalUserDto {
  userId: string;
  name: string | null;
  avatarUrl: string | null;
  isOwner: boolean;
  roleName: string | null;
  /** Người của khu trọ khác, đang có vai trò tạm ở đây. */
  isTemporary: boolean;
  state: InternalUserState;
}

export interface InternalThreadDto {
  /** null nếu chưa mở lần nào. */
  conversationId: string | null;
  lastMessage: MessageDto | null;
  unreadCount: number;
}

export interface InternalChatWorkspaceDto {
  workspace: ChatWorkspaceDto;
  group: InternalThreadDto;
  people: (InternalUserDto & InternalThreadDto)[];
}

export interface InternalConversationDto {
  id: string;
  type: ConversationType;
  workspace: ChatWorkspaceDto;
  /** Nhóm chung: mọi người của khu trọ. 1-1: hai người trong cuộc. */
  members: InternalUserDto[];
  canSend: boolean;
}

/** Cuộc trò chuyện mà người gọi được đọc. */
interface InternalContext {
  conversation: Conversation;
  workspace: Workspace;
}

const byName = (a: InternalUserDto, b: InternalUserDto): number =>
  (a.name ?? "").localeCompare(b.name ?? "", "vi");

@injectable()
export class InternalChatService {
  constructor(
    private chatMessageService: ChatMessageService,
    private conversationRepository: ConversationRepository,
    private messageRepository: MessageRepository,
    private roleAssignmentRepository: RoleAssignmentRepository,
    private staffRepository: WorkspaceStaffRepository,
    private userRepository: UserRepository,
    private workspaceRepository: WorkspaceRepository,
    private permissionService: PermissionService,
    private notificationService: NotificationService,
  ) {}

  // ─── Danh sách ───────────────────────────────────────────────

  /** Nhóm chung và mọi người ở từng khu trọ mà `userId` vào được. */
  public async getWorkspaces(
    userId: string,
  ): Promise<InternalChatWorkspaceDto[]> {
    const workspaceIds = Object.keys(
      await this.permissionService.getUserPermissions(userId),
    );
    if (workspaceIds.length === 0) return [];

    const [workspaces, conversations] = await Promise.all([
      this.workspaceRepository
        .createQueryBuilder("workspace")
        .where("workspace.id IN (:...workspaceIds)", { workspaceIds })
        .orderBy("workspace.name", "ASC")
        .getMany(),
      this.conversationRepository.findInternalByUser(workspaceIds, userId),
    ]);
    const directs = conversations.filter(
      (conversation) => conversation.type === ConversationType.INTERNAL_DIRECT,
    );
    const [people, threads] = await Promise.all([
      this.findPeople(
        workspaces,
        directs
          .filter((conversation) => conversation.lastMessageId)
          .map((conversation) => ({
            workspaceId: conversation.workspaceId,
            userId: this.partnerIdOf(conversation, userId),
          })),
      ),
      this.toThreads(conversations, userId),
    ]);

    return workspaces.flatMap((workspace) => {
      const group = conversations.find(
        (conversation) =>
          conversation.workspaceId === workspace.id &&
          conversation.type === ConversationType.INTERNAL_GROUP,
      );
      const directByUser = new Map(
        directs
          .filter((conversation) => conversation.workspaceId === workspace.id)
          .map((conversation) => [
            this.partnerIdOf(conversation, userId),
            conversation,
          ]),
      );
      const lastSeqOf = (person: InternalUserDto): bigint =>
        BigInt(directByUser.get(person.userId)?.lastMessageSeq ?? 0);

      const others = (people.get(workspace.id) ?? [])
        .filter((person) => person.userId !== userId)
        .sort((a, b) => {
          const left = Number(a.state === "left") - Number(b.state === "left");
          if (left !== 0) return left;
          const [seqA, seqB] = [lastSeqOf(a), lastSeqOf(b)];
          if (seqA !== seqB) return seqA > seqB ? -1 : 1;
          return byName(a, b);
        });
      if (others.length === 0 && !group?.lastMessageId) return [];

      const threadOf = (conversation?: Conversation): InternalThreadDto =>
        threads.get(conversation?.id ?? "") ?? {
          conversationId: null,
          lastMessage: null,
          unreadCount: 0,
        };
      return {
        workspace: toWorkspaceDto(workspace),
        group: threadOf(group),
        people: others.map((person) => ({
          ...person,
          ...threadOf(directByUser.get(person.userId)),
        })),
      };
    });
  }

  /** Số cuộc nội bộ có tin chưa đọc, khớp với các dòng chưa đọc trong danh sách. */
  public async countUnreadConversations(userId: string): Promise<number> {
    const workspaceIds = Object.keys(
      await this.permissionService.getUserPermissions(userId),
    );
    const conversations = await this.conversationRepository.findInternalByUser(
      workspaceIds,
      userId,
    );
    return (await this.countUnread(conversations, userId)).size;
  }

  // ─── Mở cuộc trò chuyện ──────────────────────────────────────

  public async openGroup(
    userId: string,
    workspaceId: string,
  ): Promise<InternalConversationDto> {
    const workspace = await this.getWorkspaceOrFail(userId, workspaceId);
    const conversation =
      (await this.conversationRepository.findInternal(workspace.id, null)) ??
      (await this.conversationRepository.ensureInternal(
        workspace.id,
        null,
        userId,
      ));
    return this.toConversationDto({ conversation, workspace }, userId);
  }

  public async openDirect(
    userId: string,
    workspaceId: string,
    partnerId: string,
  ): Promise<InternalConversationDto> {
    const workspace = await this.getWorkspaceOrFail(userId, workspaceId);
    const pair: [string, string] =
      userId < partnerId ? [userId, partnerId] : [partnerId, userId];

    let conversation = await this.conversationRepository.findInternal(
      workspace.id,
      pair,
    );
    if (!conversation) {
      if (
        partnerId === userId ||
        !(await this.canReceive(workspace.id, partnerId))
      ) {
        throw AppError.notFound(t("chat.internalUserNotFound"));
      }
      conversation = await this.conversationRepository.ensureInternal(
        workspace.id,
        pair,
        userId,
      );
    }
    return this.toConversationDto({ conversation, workspace }, userId);
  }

  public async getConversation(
    userId: string,
    id: string,
  ): Promise<InternalConversationDto> {
    return this.toConversationDto(
      await this.getInternalConversationOrFail(userId, id),
      userId,
    );
  }

  // ─── Đọc tin ─────────────────────────────────────────────────

  public async getMessages(
    userId: string,
    id: string,
    query: MessageQueryDto,
  ): Promise<MessageDto[]> {
    const { conversation } = await this.getInternalConversationOrFail(
      userId,
      id,
    );
    return this.chatMessageService.toMessageDtos(
      await this.messageRepository.findPage(conversation.id, {
        ...query,
        publicOnly: false,
        viewerId: userId,
      }),
    );
  }

  public async getPins(userId: string, id: string): Promise<MessageDto[]> {
    const { conversation } = await this.getInternalConversationOrFail(
      userId,
      id,
    );
    return this.chatMessageService.toMessageDtos(
      await this.messageRepository.findPinned(conversation.id, {
        publicOnly: false,
        viewerId: userId,
      }),
    );
  }

  public async markRead(
    userId: string,
    id: string,
    seq: string,
  ): Promise<void> {
    const { conversation } = await this.getInternalConversationOrFail(
      userId,
      id,
    );
    await this.chatMessageService.markRead(
      conversation,
      userId,
      seq,
      conversation.lastMessageSeq,
    );
  }

  /** Những người khác đã xem tới đâu. */
  public async getReads(
    userId: string,
    id: string,
  ): Promise<ReadReceiptDto[]> {
    const { conversation } = await this.getInternalConversationOrFail(
      userId,
      id,
    );
    const reads = (
      await this.conversationRepository.findReads(conversation.id)
    ).filter((read) => read.userId !== userId);
    const names = await this.chatMessageService.findUserNames(
      reads.map((read) => read.userId),
    );
    return reads.map((read) => ({
      ...read,
      name: names.get(read.userId) ?? null,
    }));
  }

  public async notifyTyping(userId: string, id: string): Promise<void> {
    const { conversation, workspace } =
      await this.getWritableConversationOrFail(userId, id);
    await this.chatMessageService.notifyTyping(
      conversation,
      userId,
      this.senderRoleOf(workspace, userId),
    );
  }

  public async hideMessage(
    userId: string,
    id: string,
    messageId: string,
  ): Promise<void> {
    const { conversation } = await this.getInternalConversationOrFail(
      userId,
      id,
    );
    await this.chatMessageService.hide(conversation, userId, messageId, false);
  }

  /** Những người nhắc được, chủ trọ đứng đầu. Cuộc 1-1 không có ai. */
  public async getMentionables(
    userId: string,
    id: string,
  ): Promise<MentionDto[]> {
    const context = await this.getInternalConversationOrFail(userId, id);
    return (await this.findMentionable(context, userId))
      .sort((a, b) => Number(b.isOwner) - Number(a.isOwner) || byName(a, b))
      .map(({ userId, name, isOwner }) => ({ userId, name, isOwner }));
  }

  // ─── Ghi tin ─────────────────────────────────────────────────

  public async sendMessage(
    userId: string,
    id: string,
    dto: SendMessageDto,
  ): Promise<SendMessageResult> {
    const context = await this.getWritableConversationOrFail(userId, id);

    const mentionedIds = parseMentionIds(dto.content).filter(
      (mentionedId) => mentionedId !== userId,
    );
    if (mentionedIds.length > 0) {
      const allowed = new Set(
        (await this.findMentionable(context, userId)).map(
          (person) => person.userId,
        ),
      );
      if (mentionedIds.some((mentionedId) => !allowed.has(mentionedId))) {
        throw AppError.badRequest(t("chat.invalidMention"));
      }
    }

    const { conversation, workspace } = context;
    const result = await this.chatMessageService.sendMessage({
      senderId: userId,
      senderRole: this.senderRoleOf(workspace, userId),
      dto,
      mentionedIds,
      resolveConversationId: async () => conversation.id,
      beforeSave: async () => ({}),
    });

    if (mentionedIds.length > 0) {
      const [message] = result.messages;
      // Không chờ: tin đã lưu, hàng đợi lỗi chỉ làm mất thông báo.
      void this.notificationService.notify({
        eventId: message.id,
        type: "chat.internalMention",
        to: { users: mentionedIds },
        workspaceId: workspace.id,
        entityId: conversation.id,
        params: {
          senderName: message.sender?.name ?? workspace.name,
          workspaceName: workspace.name,
        },
      });
    }
    return result;
  }

  public async recallMessage(
    userId: string,
    id: string,
    messageId: string,
  ): Promise<MessageDto> {
    const { conversation } = await this.getWritableConversationOrFail(
      userId,
      id,
    );
    return this.chatMessageService.recall(userId, conversation.id, messageId);
  }

  public async setPinned(
    userId: string,
    id: string,
    messageId: string,
    isPinned: boolean,
  ): Promise<MessageDto[]> {
    const { conversation, workspace } =
      await this.getWritableConversationOrFail(userId, id);
    return this.chatMessageService.setPinned({
      userId,
      role: this.senderRoleOf(workspace, userId),
      conversationId: conversation.id,
      messageId,
      isPinned,
    });
  }

  public async react(
    userId: string,
    id: string,
    messageId: string,
    dto: ReactDto,
  ): Promise<MessageDto> {
    const { conversation } = await this.getWritableConversationOrFail(
      userId,
      id,
    );
    return this.chatMessageService.react(
      userId,
      conversation.id,
      messageId,
      dto.emoji,
      false,
    );
  }

  // ─── Kiểm tra & tra cứu ──────────────────────────────────────

  /** Khu trọ mà `userId` vào được. Không có ngoại lệ cho ADMIN. */
  private async getWorkspaceOrFail(
    userId: string,
    id: string,
  ): Promise<Workspace> {
    const permissions = await this.permissionService.getWorkspacePermissions(
      userId,
      id,
    );
    const workspace =
      permissions && (await this.workspaceRepository.findOneBy({ id }));
    if (!workspace) throw AppError.notFound(t("chat.notFound"));
    return workspace;
  }

  /** Mọi thao tác trên một cuộc trò chuyện phải đi qua đây: cuộc 1-1 chỉ hai người trong cuộc thấy, kể cả với chủ trọ. */
  private async getInternalConversationOrFail(
    userId: string,
    id: string,
  ): Promise<InternalContext> {
    const conversation = await this.conversationRepository.findOneBy({ id });
    const isAllowed =
      conversation?.type === ConversationType.INTERNAL_GROUP ||
      (conversation?.type === ConversationType.INTERNAL_DIRECT &&
        [conversation.directUserLowId, conversation.directUserHighId].includes(
          userId,
        ));
    if (!conversation || !isAllowed) {
      throw AppError.notFound(t("chat.notFound"));
    }
    return {
      conversation,
      workspace: await this.getWorkspaceOrFail(
        userId,
        conversation.workspaceId,
      ),
    };
  }

  private async getWritableConversationOrFail(
    userId: string,
    id: string,
  ): Promise<InternalContext> {
    const context = await this.getInternalConversationOrFail(userId, id);
    const { conversation, workspace } = context;
    if (
      conversation.type === ConversationType.INTERNAL_DIRECT &&
      !(await this.canReceive(
        workspace.id,
        this.partnerIdOf(conversation, userId),
      ))
    ) {
      throw AppError.conflict(t("chat.internalReadOnly"));
    }
    return context;
  }

  /** Tương đương `state` là `active`: còn vào được khu trọ và tài khoản không bị khoá. */
  private async canReceive(
    workspaceId: string,
    userId: string,
  ): Promise<boolean> {
    const [permissions, user] = await Promise.all([
      this.permissionService.getWorkspacePermissions(userId, workspaceId),
      this.userRepository.findOneBy({ id: userId }),
    ]);
    return permissions !== null && user?.isActive === true;
  }

  private partnerIdOf(conversation: Conversation, userId: string): string {
    const { directUserLowId, directUserHighId } = conversation;
    return (directUserLowId === userId ? directUserHighId : directUserLowId)!;
  }

  private senderRoleOf(
    workspace: Workspace,
    userId: string,
  ): MessageSenderRole {
    return workspace.userId === userId
      ? MessageSenderRole.LANDLORD
      : MessageSenderRole.STAFF;
  }

  private async findMentionable(
    { conversation, workspace }: InternalContext,
    userId: string,
  ): Promise<InternalUserDto[]> {
    if (conversation.type !== ConversationType.INTERNAL_GROUP) return [];
    return (await this.findWorkspacePeople(workspace)).filter(
      (person) => person.state === "active" && person.userId !== userId,
    );
  }

  private async findWorkspacePeople(
    workspace: Workspace,
    formerIds: string[] = [],
  ): Promise<InternalUserDto[]> {
    const people = await this.findPeople(
      [workspace],
      formerIds.map((userId) => ({ workspaceId: workspace.id, userId })),
    );
    return people.get(workspace.id) ?? [];
  }

  /**
   * workspaceId → chủ trọ, nhân sự và người có vai trò tạm.
   * Người đã rời khu trọ chỉ có mặt nếu nằm trong `former`.
   */
  private async findPeople(
    workspaces: Workspace[],
    former: { workspaceId: string; userId: string }[],
  ): Promise<Map<string, InternalUserDto[]>> {
    const workspaceIds = workspaces.map((workspace) => workspace.id);
    const [staffs, assignments] = await Promise.all([
      this.staffRepository.findByWorkspaces(workspaceIds),
      this.roleAssignmentRepository.findActiveByWorkspaces(workspaceIds),
    ]);

    const users = await this.findUsers([
      ...workspaces.map((workspace) => workspace.userId),
      ...[...staffs, ...assignments, ...former].map((item) => item.userId),
    ]);
    const accessible = new Map(
      await Promise.all(
        [...users.keys()].map(
          async (userId) =>
            [
              userId,
              await this.permissionService.getUserPermissions(userId),
            ] as const,
        ),
      ),
    );

    return new Map(
      workspaces.map((workspace) => {
        const inWorkspace = (item: { workspaceId: string }): boolean =>
          item.workspaceId === workspace.id;
        const staffIds = new Set(
          staffs.filter(inWorkspace).map((staff) => staff.userId),
        );
        const formerIds = new Set(
          former.filter(inWorkspace).map((item) => item.userId),
        );
        const roles = assignments.filter((assignment) =>
          inWorkspace(assignment.role),
        );
        const ids = new Set([
          workspace.userId,
          ...staffIds,
          ...roles.map((assignment) => assignment.userId),
          ...formerIds,
        ]);

        const people = [...ids].flatMap((userId): InternalUserDto[] => {
          const user = users.get(userId);
          if (!user) return [];

          const isOwner = userId === workspace.userId;
          const isStaff = staffIds.has(userId);
          const hasAccess = accessible.get(userId)?.[workspace.id] != null;
          const isMember = isOwner || isStaff || hasAccess;
          if (!isMember && !formerIds.has(userId)) return [];

          let state: InternalUserState = "active";
          if (!isMember) state = "left";
          else if (!user.isActive) state = "locked";
          else if (!hasAccess) state = "on_leave";
          return [
            {
              userId,
              name: user.fullName,
              avatarUrl: user.avatarUrl,
              isOwner,
              roleName: isMember
                ? (roles.find((assignment) => assignment.userId === userId)
                    ?.role.name ?? null)
                : null,
              isTemporary: isMember && !isOwner && !isStaff,
              state,
            },
          ];
        });
        return [workspace.id, people];
      }),
    );
  }

  /** Gồm cả tài khoản đã xoá mềm để người cũ vẫn hiện tên. */
  private async findUsers(userIds: string[]): Promise<Map<string, User>> {
    const users = await this.userRepository
      .createQueryBuilder("user")
      .withDeleted()
      .select(["user.id", "user.fullName", "user.avatarUrl", "user.isActive"])
      .where("user.id IN (:...ids)", { ids: [...new Set(userIds)] })
      .getMany();
    return new Map(users.map((user) => [user.id, user]));
  }

  /** conversationId → số tin `userId` chưa đọc (đã đọc hết thì không có trong map). */
  private async countUnread(
    conversations: Conversation[],
    userId: string,
  ): Promise<Map<string, number>> {
    if (conversations.length === 0) return new Map();

    const idsOf = (type: ConversationType): string[] =>
      conversations
        .filter((conversation) => conversation.type === type)
        .map((conversation) => conversation.id);
    const viewer = await this.userRepository.findOneBy({ id: userId });
    const [directs, groups] = await Promise.all([
      this.messageRepository.countUnread(
        idsOf(ConversationType.INTERNAL_DIRECT),
        userId,
        false,
      ),
      // Tin có trước khi người này vào làm thì đọc được nhưng không tính là chưa đọc.
      this.messageRepository.countUnread(
        idsOf(ConversationType.INTERNAL_GROUP),
        userId,
        false,
        viewer?.createdAt,
      ),
    ]);
    return new Map([...directs, ...groups]);
  }

  // ─── Dựng DTO ────────────────────────────────────────────────

  private async toConversationDto(
    { conversation, workspace }: InternalContext,
    userId: string,
  ): Promise<InternalConversationDto> {
    const isGroup = conversation.type === ConversationType.INTERNAL_GROUP;
    const partnerId = isGroup ? null : this.partnerIdOf(conversation, userId);
    const people = await this.findWorkspacePeople(
      workspace,
      partnerId ? [partnerId] : [],
    );
    return {
      id: conversation.id,
      type: conversation.type,
      workspace: toWorkspaceDto(workspace),
      members: isGroup
        ? people
        : people.filter((person) => [userId, partnerId].includes(person.userId)),
      canSend:
        isGroup ||
        people.some(
          (person) => person.userId === partnerId && person.state === "active",
        ),
    };
  }

  /** conversationId → tin cuối và số tin chưa đọc của `userId`. */
  private async toThreads(
    conversations: Conversation[],
    userId: string,
  ): Promise<Map<string, InternalThreadDto>> {
    const [lastMessages, unreadCounts] = await Promise.all([
      this.chatMessageService.findLastMessageMap(
        conversations.map((conversation) => conversation.lastMessageId),
        userId,
        false,
      ),
      this.countUnread(conversations, userId),
    ]);

    return new Map(
      conversations.map(({ id, lastMessageId }) => [
        id,
        {
          conversationId: id,
          lastMessage: lastMessages.get(lastMessageId ?? "") ?? null,
          unreadCount: unreadCounts.get(id) ?? 0,
        },
      ]),
    );
  }
}
