import { injectable } from "tsyringe";
import { EntityManager, SelectQueryBuilder } from "typeorm";
import { AppDataSource } from "../../config/data-source.js";
import { Conversation } from "../../entities/conversation.js";
import { ConversationMember } from "../../entities/conversationMember.js";
import { Listing } from "../../entities/listing.js";
import {
  ListingCardPayload,
  Message,
  SystemMessagePayload,
} from "../../entities/message.js";
import { MessageMention } from "../../entities/messageMention.js";
import { User } from "../../entities/user.js";
import { Workspace } from "../../entities/workspace.js";
import { ChatQueue } from "../../queues/chat/chatQueue.js";
import { ImageCleanupQueue } from "../../queues/image/imageCleanupQueue.js";
import { Rooms } from "../../realtime/realtimeRooms.js";
import { RealtimeService } from "../../realtime/realtimeService.js";
import {
  RealtimeAction,
  type RealtimeActionType,
  RealtimeEntity,
} from "../../realtime/realtimeTypes.js";
import { ConversationMemberRepository } from "../../repositories/conversationMemberRepository.js";
import {
  ConversationCounters,
  ConversationRepository,
} from "../../repositories/conversationRepository.js";
import { ListingRepository } from "../../repositories/listingRepository.js";
import { MessageMentionRepository } from "../../repositories/messageMentionRepository.js";
import {
  MessageReactionRepository,
  type MessageReactionRow,
} from "../../repositories/messageReactionRepository.js";
import { MessageRepository } from "../../repositories/messageRepository.js";
import { RoleAssignmentRepository } from "../../repositories/roleAssignmentRepository.js";
import { UserRepository } from "../../repositories/userRepository.js";
import { WorkspaceRepository } from "../../repositories/workspaceRepository.js";
import { ImageService } from "../../services/imageService.js";
import { PermissionService } from "../../services/permissionService.js";
import { AppError } from "../../utils/appError.js";
import {
  CHAT_MAX_PINNED_CONVERSATIONS,
  CHAT_MAX_PINS,
  CHAT_RECALL_WINDOW_MINUTES,
  ConversationJoinedVia,
  ConversationType,
  ImageEntityType,
  MessageSenderRole,
  MessageType,
  MessageVisibility,
  UserRole,
} from "../../utils/constanst.js";
import { parseMentionIds } from "../../utils/chatMention.js";
import { t } from "../../utils/i18n.js";
import { PaginationResult, QueryHelper } from "../../utils/queryHelper.js";
import { todayInVietnam } from "../listing/listingService.js";
import { NotificationService } from "../notification/notificationService.js";
import {
  MessageQueryDto,
  ReactDto,
  SendMessageDto,
  SendTenantMessageDto,
  SendWorkspaceMessageDto,
  TenantConversationQueryDto,
  WorkspaceConversationQueryDto,
} from "./chatSchema.js";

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

interface ChatWorkspaceDto {
  id: string;
  name: string;
  code: string;
  icon: string | null;
  color: string | null;
}

export interface TenantConversationDto {
  id: string;
  workspace: ChatWorkspaceDto & { isDeleted: boolean };
  lastMessage: MessageDto | null;
  unreadCount: number;
  /** Người đang xem đã ghim. */
  isPinned: boolean;
}

export interface WorkspaceConversationDto {
  id: string;
  workspaceId: string;
  tenant: { id: string; name: string | null; avatarUrl: string | null };
  lastMessage: MessageDto | null;
  awaitingReply: boolean;
  unreadCount: number;
  mentionedMe: boolean;
  /** Người đang xem đã ghim. */
  isPinned: boolean;
  isMember: boolean;
  memberCount: number;
}

export interface WorkspaceConversationDetailDto
  extends WorkspaceConversationDto {
  workspace: ChatWorkspaceDto;
  members: {
    userId: string;
    name: string | null;
    joinedVia: ConversationJoinedVia;
    isOwner: boolean;
  }[];
  canLeave: boolean;
}

export interface ListingChatContext {
  workspace: Omit<ChatWorkspaceDto, "code">;
  conversation: TenantConversationDto | null;
  listingCard: ListingCardPayload;
  /** false nếu thẻ gần nhất trong cuộc trò chuyện đã là tin đăng này. */
  attachListing: boolean;
}

export interface ChatWorkspaceSummary extends ConversationCounters {
  workspace: ChatWorkspaceDto;
  lastMessage: MessageDto | null;
  attention: number;
}

type NewMessage = Pick<Message, "type" | "senderRole"> & Partial<Message>;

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

function toWorkspaceDto(workspace: Workspace): ChatWorkspaceDto {
  return {
    id: workspace.id,
    name: workspace.name,
    code: workspace.code,
    icon: workspace.icon,
    color: workspace.color,
  };
}

@injectable()
export class ChatService {
  constructor(
    private conversationRepository: ConversationRepository,
    private messageRepository: MessageRepository,
    private mentionRepository: MessageMentionRepository,
    private reactionRepository: MessageReactionRepository,
    private memberRepository: ConversationMemberRepository,
    private roleAssignmentRepository: RoleAssignmentRepository,
    private listingRepository: ListingRepository,
    private workspaceRepository: WorkspaceRepository,
    private userRepository: UserRepository,
    private imageService: ImageService,
    private permissionService: PermissionService,
    private realtimeService: RealtimeService,
    private notificationService: NotificationService,
    private chatQueue: ChatQueue,
    private imageCleanupQueue: ImageCleanupQueue,
  ) {}

  // ─── Phía người thuê ─────────────────────────────────────────

  public async getTenantConversations(
    tenantId: string,
    query: TenantConversationQueryDto,
  ): Promise<PaginationResult<TenantConversationDto>> {
    const result = await QueryHelper.paginate(
      this.conversationRepository.queryByTenant(tenantId),
      query.page,
      query.limit,
    );
    return {
      ...result,
      data: await this.toTenantConversationDtos(result.data, tenantId),
    };
  }

  public async getTenantConversation(
    tenantId: string,
    id: string,
  ): Promise<TenantConversationDto> {
    const conversation = await this.getTenantConversationOrFail(tenantId, id);
    return (await this.toTenantConversationDtos([conversation], tenantId))[0];
  }

  public async getTenantMessages(
    tenantId: string,
    id: string,
    query: MessageQueryDto,
  ): Promise<MessageDto[]> {
    await this.getTenantConversationOrFail(tenantId, id);
    return this.toMessageDtos(
      await this.messageRepository.findPage(id, {
        ...query,
        publicOnly: true,
        viewerId: tenantId,
      }),
    );
  }

  public async getListingChatContext(
    tenantId: string,
    userRole: string,
    listingId: string,
  ): Promise<ListingChatContext> {
    this.assertTenant(userRole);
    const listing = await this.getPublicListingOrFail(listingId);

    const conversation = await this.conversationRepository
      .queryByTenant(tenantId)
      .andWhere("conversation.workspaceId = :workspaceId", {
        workspaceId: listing.workspaceId,
      })
      .getOne();

    const [listingCard, conversationDtos, latestListingId] = await Promise.all([
      this.buildListingCard(listing),
      this.toTenantConversationDtos(
        conversation ? [conversation] : [],
        tenantId,
      ),
      conversation
        ? this.messageRepository.findLatestListingId(conversation.id)
        : null,
    ]);

    const { id, name, icon, color } = listing.workspace;
    return {
      workspace: { id, name, icon, color },
      conversation: conversationDtos[0] ?? null,
      listingCard,
      attachListing: latestListingId !== listingId,
    };
  }

  /** Nhắn từ tin đăng; tạo cuộc trò chuyện nếu người thuê chưa từng nhắn khu trọ này. */
  public async sendFromListing(
    tenantId: string,
    userRole: string,
    listingId: string,
    dto: SendMessageDto,
  ): Promise<SendMessageResult> {
    this.assertTenant(userRole);
    // Gửi lại tin đã lưu thì không cần tin đăng còn công khai.
    const sentConversationId =
      await this.messageRepository.findConversationIdByClientId(
        tenantId,
        dto.clientId,
      );
    if (sentConversationId) {
      return this.sendAsTenant(
        tenantId,
        dto,
        null,
        async () => sentConversationId,
      );
    }

    const listing = await this.getPublicListingOrFail(listingId);
    const listingCard = await this.buildListingCard(listing);

    return this.sendAsTenant(tenantId, dto, listingCard, (manager) =>
      this.conversationRepository.ensure(
        manager,
        listing.workspaceId,
        tenantId,
      ),
    );
  }

  public async sendTenantMessage(
    tenantId: string,
    id: string,
    dto: SendTenantMessageDto,
  ): Promise<SendMessageResult> {
    const conversation = await this.getTenantConversationOrFail(tenantId, id);
    if (conversation.workspace.deletedAt) {
      throw AppError.conflict(t("chat.workspaceInactive"));
    }

    let listingCard: ListingCardPayload | null = null;
    if (dto.listingId) {
      const listing = await this.getPublicListingOrFail(dto.listingId);
      if (listing.workspaceId !== conversation.workspaceId) {
        throw AppError.conflict(t("chat.listingUnavailable"));
      }
      listingCard = await this.buildListingCard(listing);
    }

    return this.sendAsTenant(tenantId, dto, listingCard, async () => id);
  }

  public async markTenantRead(
    tenantId: string,
    id: string,
    seq: string,
  ): Promise<void> {
    const conversation = await this.getTenantConversationOrFail(tenantId, id);
    await this.markRead(
      conversation,
      tenantId,
      seq,
      conversation.lastPublicMessageSeq,
    );
  }

  public async pinTenantConversation(
    tenantId: string,
    id: string,
    isPinned: boolean,
  ): Promise<void> {
    const conversation = await this.getTenantConversationOrFail(tenantId, id);
    await this.pinConversation(
      conversation,
      tenantId,
      isPinned,
      this.conversationRepository.queryByTenant(tenantId),
    );
  }

  public async recallTenantMessage(
    tenantId: string,
    id: string,
    messageId: string,
  ): Promise<MessageDto> {
    const conversation = await this.getTenantConversationOrFail(tenantId, id);
    if (conversation.workspace.deletedAt) {
      throw AppError.conflict(t("chat.workspaceInactive"));
    }
    return this.recall(tenantId, id, messageId);
  }

  public async getTenantPins(
    tenantId: string,
    id: string,
  ): Promise<MessageDto[]> {
    await this.getTenantConversationOrFail(tenantId, id);
    return this.toMessageDtos(
      await this.messageRepository.findPinned(id, {
        publicOnly: true,
        viewerId: tenantId,
      }),
    );
  }

  public async pinAsTenant(
    tenantId: string,
    id: string,
    messageId: string,
    isPinned: boolean,
  ): Promise<MessageDto[]> {
    const conversation = await this.getTenantConversationOrFail(tenantId, id);
    if (conversation.workspace.deletedAt) {
      throw AppError.conflict(t("chat.workspaceInactive"));
    }
    return this.setPinned({
      userId: tenantId,
      role: MessageSenderRole.TENANT,
      conversationId: id,
      messageId,
      isPinned,
    });
  }

  public async reactAsTenant(
    tenantId: string,
    id: string,
    messageId: string,
    dto: ReactDto,
  ): Promise<MessageDto> {
    const conversation = await this.getTenantConversationOrFail(tenantId, id);
    if (conversation.workspace.deletedAt) {
      throw AppError.conflict(t("chat.workspaceInactive"));
    }
    return this.react(tenantId, id, messageId, dto.emoji, true);
  }

  public async hideTenantMessage(
    tenantId: string,
    id: string,
    messageId: string,
  ): Promise<void> {
    const conversation = await this.getTenantConversationOrFail(tenantId, id);
    await this.hide(conversation, tenantId, messageId, true);
  }

  // ─── Phía khu trọ ────────────────────────────────────────────

  public async getWorkspaceConversations(
    workspaceId: string,
    userId: string,
    query: WorkspaceConversationQueryDto,
  ): Promise<PaginationResult<WorkspaceConversationDto>> {
    const qb = this.conversationRepository.queryByWorkspace(
      workspaceId,
      userId,
      query.filter,
    );
    QueryHelper.applySearch(qb, query.search, ["tenant.fullName"]);

    const result = await QueryHelper.paginate(qb, query.page, query.limit);
    const members = await this.findActiveMembers(
      workspaceId,
      result.data.map((conversation) => conversation.id),
    );
    return {
      ...result,
      data: await this.toWorkspaceConversationDtos(
        result.data,
        userId,
        members,
      ),
    };
  }

  public async getWorkspaceConversation(
    workspaceId: string,
    userId: string,
    id: string,
  ): Promise<WorkspaceConversationDetailDto> {
    const [workspace, conversation] = await Promise.all([
      this.getWorkspaceOrFail(workspaceId),
      this.getWorkspaceConversationOrFail(workspaceId, userId, id),
    ]);
    const members = await this.findActiveMembers(workspaceId, [id]);
    const [dto] = await this.toWorkspaceConversationDtos(
      [conversation],
      userId,
      members,
    );

    return {
      ...dto,
      workspace: toWorkspaceDto(workspace),
      members: members.map((member) => ({
        userId: member.userId,
        name: member.user.fullName,
        joinedVia: member.joinedVia,
        isOwner: member.userId === workspace.userId,
      })),
      canLeave:
        userId !== workspace.userId &&
        members.some(
          (member) =>
            member.userId === userId &&
            member.joinedVia === ConversationJoinedVia.SELF,
        ),
    };
  }

  public async getWorkspaceMessages(
    workspaceId: string,
    userId: string,
    id: string,
    query: MessageQueryDto,
  ): Promise<MessageDto[]> {
    await this.getWorkspaceConversationOrFail(workspaceId, userId, id);
    return this.toMessageDtos(
      await this.messageRepository.findPage(id, {
        ...query,
        publicOnly: false,
        viewerId: userId,
      }),
    );
  }

  public async sendWorkspaceMessage(
    workspaceId: string,
    userId: string,
    id: string,
    dto: SendWorkspaceMessageDto,
  ): Promise<SendMessageResult> {
    const workspace = await this.getWorkspaceOrFail(workspaceId);
    const { tenant } = await this.getWorkspaceConversationOrFail(
      workspaceId,
      userId,
      id,
    );

    const isOwner = workspace.userId === userId;
    await this.assertCanSend(workspace, userId, id);

    const mentionedIds = parseMentionIds(dto.content).filter(
      (mentionedId) => mentionedId !== userId,
    );
    if (mentionedIds.length > 0) {
      const allowed = await this.findMentionableIds(workspace, userId, id);
      if (mentionedIds.some((mentionedId) => !allowed.has(mentionedId))) {
        throw AppError.badRequest(t("chat.invalidMention"));
      }
    }

    const result = await this.sendMessage({
      senderId: userId,
      senderRole: isOwner
        ? MessageSenderRole.LANDLORD
        : MessageSenderRole.STAFF,
      dto,
      visibility: dto.isInternal
        ? MessageVisibility.INTERNAL
        : MessageVisibility.ALL,
      mentionedIds,
      resolveConversationId: async () => id,
      beforeSave: async (manager) => {
        // Ghi chú không làm đổi thành viên: tin "đã tham gia" sẽ hiện ra với người thuê.
        if (!isOwner || dto.isInternal) return {};
        // Chủ trọ không cần bấm Tham gia, trả lời là thành thành viên.
        await this.addSelfMember(manager, id, userId);
        return { after: await this.assignMembers(manager, id, mentionedIds) };
      },
    });

    if (mentionedIds.length > 0) {
      const message = result.messages.find((message) => message.sender);
      // Không chờ: tin đã lưu, hàng đợi lỗi chỉ làm mất thông báo.
      void this.notificationService.notify({
        eventId: message?.id,
        type: "chat.mention",
        to: { users: mentionedIds },
        workspaceId,
        entityId: id,
        params: {
          senderName: message?.sender?.name ?? workspace.name,
          tenantName: tenant?.fullName ?? t("chat.unnamedTenant"),
        },
      });
    }
    return result;
  }

  public async recallWorkspaceMessage(
    workspaceId: string,
    userId: string,
    id: string,
    messageId: string,
  ): Promise<MessageDto> {
    await this.getWorkspaceConversationOrFail(workspaceId, userId, id);
    return this.recall(userId, id, messageId);
  }

  public async getWorkspacePins(
    workspaceId: string,
    userId: string,
    id: string,
  ): Promise<MessageDto[]> {
    await this.getWorkspaceConversationOrFail(workspaceId, userId, id);
    return this.toMessageDtos(
      await this.messageRepository.findPinned(id, {
        publicOnly: false,
        viewerId: userId,
      }),
    );
  }

  public async pinAsWorkspace(
    workspaceId: string,
    userId: string,
    id: string,
    messageId: string,
    isPinned: boolean,
  ): Promise<MessageDto[]> {
    const workspace = await this.getWorkspaceOrFail(workspaceId);
    await this.getWorkspaceConversationOrFail(workspaceId, userId, id);
    await this.assertCanSend(workspace, userId, id);
    return this.setPinned({
      userId,
      role:
        workspace.userId === userId
          ? MessageSenderRole.LANDLORD
          : MessageSenderRole.STAFF,
      conversationId: id,
      messageId,
      isPinned,
    });
  }

  public async reactAsWorkspace(
    workspaceId: string,
    userId: string,
    id: string,
    messageId: string,
    dto: ReactDto,
  ): Promise<MessageDto> {
    const workspace = await this.getWorkspaceOrFail(workspaceId);
    await this.getWorkspaceConversationOrFail(workspaceId, userId, id);
    await this.assertCanSend(workspace, userId, id);
    return this.react(userId, id, messageId, dto.emoji, false);
  }

  public async hideWorkspaceMessage(
    workspaceId: string,
    userId: string,
    id: string,
    messageId: string,
  ): Promise<void> {
    const conversation = await this.getWorkspaceConversationOrFail(
      workspaceId,
      userId,
      id,
    );
    await this.hide(conversation, userId, messageId, false);
  }

  /** Những người `userId` nhắc được trong cuộc trò chuyện, chủ trọ đứng đầu. */
  public async getMentionables(
    workspaceId: string,
    userId: string,
    id: string,
  ): Promise<MentionDto[]> {
    const workspace = await this.getWorkspaceOrFail(workspaceId);
    await this.getWorkspaceConversationOrFail(workspaceId, userId, id);

    const ids = [...(await this.findMentionableIds(workspace, userId, id))];
    const names = await this.findUserNames(ids);
    return ids
      .map((mentionableId) => ({
        userId: mentionableId,
        name: names.get(mentionableId) ?? null,
        isOwner: mentionableId === workspace.userId,
      }))
      .sort(
        (a, b) =>
          Number(b.isOwner) - Number(a.isOwner) ||
          (a.name ?? "").localeCompare(b.name ?? "", "vi"),
      );
  }

  public async join(
    workspaceId: string,
    userId: string,
    id: string,
  ): Promise<WorkspaceConversationDetailDto> {
    const workspace = await this.getWorkspaceOrFail(workspaceId);
    await this.getWorkspaceConversationOrFail(workspaceId, userId, id);

    if (workspace.userId !== userId) {
      if (!(await this.canReply(workspaceId, userId))) {
        throw AppError.forbidden(t("permission.forbidden"));
      }
      await this.changeMembers(id, async (manager) =>
        (await this.addSelfMember(manager, id, userId))
          ? this.systemMessage("joined", userId, MessageVisibility.ALL)
          : null,
      );
    }

    return this.getWorkspaceConversation(workspaceId, userId, id);
  }

  public async leave(
    workspaceId: string,
    userId: string,
    id: string,
  ): Promise<void> {
    const workspace = await this.getWorkspaceOrFail(workspaceId);
    await this.getWorkspaceConversationOrFail(workspaceId, userId, id);
    if (workspace.userId === userId) {
      throw AppError.forbidden(t("chat.cannotLeave"));
    }

    await this.changeMembers(id, async (manager) => {
      const member = await this.memberRepository.findMember(
        id,
        userId,
        manager,
      );
      if (!member) return null;
      if (member.joinedVia === ConversationJoinedVia.ASSIGNED) {
        throw AppError.forbidden(t("chat.cannotLeave"));
      }
      await manager.remove(ConversationMember, member);
      return this.systemMessage("left", userId, MessageVisibility.INTERNAL);
    });
  }

  public async removeMember(
    workspaceId: string,
    userId: string,
    id: string,
    memberUserId: string,
  ): Promise<WorkspaceConversationDetailDto> {
    const workspace = await this.getWorkspaceOrFail(workspaceId);
    await this.getWorkspaceConversationOrFail(workspaceId, userId, id);
    if (workspace.userId === memberUserId) {
      throw AppError.badRequest(t("chat.cannotRemoveOwner"));
    }

    await this.changeMembers(id, async (manager) => {
      const member = await this.memberRepository.findMember(
        id,
        memberUserId,
        manager,
      );
      if (!member) throw AppError.notFound(t("chat.memberNotFound"));
      await manager.remove(ConversationMember, member);
      return this.systemMessage(
        "removed",
        memberUserId,
        MessageVisibility.INTERNAL,
      );
    });

    return this.getWorkspaceConversation(workspaceId, userId, id);
  }

  public async markWorkspaceRead(
    workspaceId: string,
    userId: string,
    id: string,
    seq: string,
  ): Promise<void> {
    const conversation = await this.getWorkspaceConversationOrFail(
      workspaceId,
      userId,
      id,
    );
    await this.markRead(conversation, userId, seq, conversation.lastMessageSeq);
  }

  public async pinWorkspaceConversation(
    workspaceId: string,
    userId: string,
    id: string,
    isPinned: boolean,
  ): Promise<void> {
    const conversation = await this.getWorkspaceConversationOrFail(
      workspaceId,
      userId,
      id,
    );
    await this.pinConversation(
      conversation,
      userId,
      isPinned,
      this.conversationRepository.queryByWorkspace(workspaceId, userId),
    );
  }

  // ─── Bộ đếm ──────────────────────────────────────────────────

  public async getWorkspaceSummaries(
    userId: string,
  ): Promise<ChatWorkspaceSummary[]> {
    const permissionMap =
      await this.permissionService.getUserPermissions(userId);
    const workspaceIds = Object.keys(permissionMap).filter((workspaceId) =>
      permissionMap[workspaceId].includes("chat.view"),
    );
    if (workspaceIds.length === 0) return [];

    const [workspaces, counters, memberIds, latestMessageIds] =
      await Promise.all([
        this.workspaceRepository
          .createQueryBuilder("workspace")
          .where("workspace.id IN (:...workspaceIds)", { workspaceIds })
          .orderBy("workspace.name", "ASC")
          .getMany(),
        this.conversationRepository.countByWorkspaces(workspaceIds, userId),
        this.memberRepository.findUserIdsByWorkspaces(workspaceIds),
        this.conversationRepository.findLatestMessageIdsByWorkspaces(
          workspaceIds,
        ),
      ]);
    const lastMessages = await this.findLastMessageMap(
      [...latestMessageIds.values()],
      userId,
      false,
    );

    const summaries = await Promise.all(
      workspaces.map(async (workspace) => {
        const activeMemberIds = await this.filterCanReply(
          workspace.id,
          memberIds.get(workspace.id) ?? [],
        );
        const lastMessageId = latestMessageIds.get(workspace.id);
        return {
          workspace: toWorkspaceDto(workspace),
          ...(counters.get(workspace.id) ?? {
            total: 0,
            awaiting: 0,
            mentioned: 0,
            unread: 0,
          }),
          lastMessage: lastMessageId
            ? (lastMessages.get(lastMessageId) ?? null)
            : null,
          attention: await this.conversationRepository.countAttention(
            workspace.id,
            userId,
            {
              canReply: permissionMap[workspace.id].includes("chat.reply"),
              coversUnassigned:
                workspace.userId !== userId ||
                !(await this.hasStaffReplier(workspace)),
              activeMemberIds: [...activeMemberIds],
            },
          ),
        };
      }),
    );

    return summaries.sort((a, b) => {
      if (a.attention !== b.attention) return b.attention - a.attention;
      const timeA = a.lastMessage?.createdAt?.getTime() ?? 0;
      const timeB = b.lastMessage?.createdAt?.getTime() ?? 0;
      if (timeA !== timeB) return timeB - timeA;
      return a.workspace.name.localeCompare(b.workspace.name);
    });
  }

  public async getBadge(userId: string, userRole: string): Promise<number> {
    if (userRole === UserRole.TENANT) {
      return this.conversationRepository.countUnreadByTenant(userId);
    }
    const summaries = await this.getWorkspaceSummaries(userId);
    return summaries.reduce((sum, summary) => sum + summary.attention, 0);
  }

  // ─── Ghi tin ─────────────────────────────────────────────────

  private async sendAsTenant(
    tenantId: string,
    dto: SendMessageDto,
    listingCard: ListingCardPayload | null,
    resolveConversationId: (manager: EntityManager) => Promise<string>,
  ): Promise<SendMessageResult> {
    return this.sendMessage({
      senderId: tenantId,
      senderRole: MessageSenderRole.TENANT,
      dto,
      resolveConversationId,
      beforeSave: async (manager, conversationId) => {
        if (!listingCard) return {};
        const latestListingId =
          await this.messageRepository.findLatestListingId(
            conversationId,
            manager,
          );
        if (latestListingId === listingCard.listingId) return {};
        return {
          before: [
            {
              type: MessageType.LISTING,
              senderRole: MessageSenderRole.TENANT,
              senderId: tenantId,
              payload: listingCard,
            },
          ],
        };
      },
    });
  }

  private async sendMessage(input: {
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
      await this.conversationRepository.markRead(
        conversation.id,
        senderId,
        messages[messages.length - 1].seq,
        manager,
      );
      return { conversation, messages, messageId };
    });

    const messages = await this.toMessageDtos(result.messages);
    // Gửi lại cũng báo, phòng khi lần trước server dừng ngay sau commit.
    // Không trùng: app gộp tin theo `id`, hàng đợi bỏ qua jobId đã có.
    this.emitWritten(result.conversation, messages);
    // Không chờ: tin đã lưu, hàng đợi lỗi chỉ làm mất push.
    this.chatQueue
      .addPushJob({ messageId: result.messageId })
      .catch((error) => {
        console.error("[ChatService] Failed to enqueue push:", error);
      });
    return { conversationId: result.conversation.id, messages };
  }

  /** Thu hồi tin của chính mình ở mọi phía; thu hồi lại tin đã thu hồi thì không làm gì. */
  private async recall(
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
  private async setPinned(input: {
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
  private async react(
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
  private async hide(
    { id, workspaceId }: Conversation,
    userId: string,
    messageId: string,
    publicOnly: boolean,
  ): Promise<void> {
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
      entity: RealtimeEntity.CONVERSATION,
      action: RealtimeAction.UPDATED,
      id,
      workspaceId,
    });
  }

  /** Đổi thành viên và ghi tin hệ thống kèm theo; `change` trả về null nghĩa là không có gì đổi. */
  private async changeMembers(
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

  /** false nếu đã là thành viên. */
  private async addSelfMember(
    manager: EntityManager,
    conversationId: string,
    userId: string,
  ): Promise<boolean> {
    const member = await this.memberRepository.findMember(
      conversationId,
      userId,
      manager,
    );
    if (member) return false;

    await manager.save(
      ConversationMember,
      manager.create(ConversationMember, {
        conversationId,
        userId,
        joinedVia: ConversationJoinedVia.SELF,
      }),
    );
    return true;
  }

  /** Thêm người được chủ trọ nhắc làm thành viên được giao, trả về các tin hệ thống cần ghi. */
  private async assignMembers(
    manager: EntityManager,
    conversationId: string,
    userIds: string[],
  ): Promise<NewMessage[]> {
    const messages: NewMessage[] = [];
    for (const userId of userIds) {
      const isNew = await this.addSelfMember(manager, conversationId, userId);
      await manager.update(
        ConversationMember,
        { conversationId, userId },
        { joinedVia: ConversationJoinedVia.ASSIGNED },
      );
      if (isNew) {
        messages.push(
          this.systemMessage("added", userId, MessageVisibility.INTERNAL),
          this.systemMessage("joined", userId, MessageVisibility.ALL),
        );
      }
    }
    return messages;
  }

  private systemMessage(
    event: SystemMessagePayload["event"],
    targetUserId: string,
    visibility: MessageVisibility,
  ): NewMessage {
    return {
      type: MessageType.SYSTEM,
      senderRole: MessageSenderRole.SYSTEM,
      visibility,
      payload: { event, targetUserId },
    };
  }

  private async markRead(
    conversation: Conversation,
    userId: string,
    seq: string,
    maxSeq: string,
  ): Promise<void> {
    // Không cho đánh dấu vượt quá tin cuối, nếu không tin đến sau sẽ bị coi là đã đọc.
    const readSeq = BigInt(seq) > BigInt(maxSeq) ? maxSeq : seq;
    await this.conversationRepository.markRead(
      conversation.id,
      userId,
      readSeq,
    );
    this.realtimeService.emit(Rooms.user(userId), {
      entity: RealtimeEntity.CONVERSATION,
      action: RealtimeAction.UPDATED,
      id: conversation.id,
      workspaceId: conversation.workspaceId,
    });
  }

  /** Ghim ở phía `userId`; `visible` là các cuộc trò chuyện tính chung giới hạn ghim. */
  private async pinConversation(
    { id, workspaceId }: Conversation,
    userId: string,
    isPinned: boolean,
    visible: SelectQueryBuilder<Conversation>,
  ): Promise<void> {
    if (isPinned) {
      const others = await visible
        .andWhere("read.pinnedAt IS NOT NULL")
        .andWhere("conversation.id != :id", { id })
        .getCount();
      if (others >= CHAT_MAX_PINNED_CONVERSATIONS) {
        throw AppError.conflict(
          t("chat.conversationPinLimit", {
            max: CHAT_MAX_PINNED_CONVERSATIONS,
          }),
        );
      }
    }

    await this.conversationRepository.setPinned(id, userId, isPinned);
    this.realtimeService.emit(Rooms.user(userId), {
      entity: RealtimeEntity.CONVERSATION,
      action: RealtimeAction.UPDATED,
      id,
      workspaceId,
    });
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
      entity: RealtimeEntity.CONVERSATION,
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

  /** Người thuê chỉ được báo khi có ít nhất một tin công khai. Tin 1-1 chỉ báo cho hai người trong cuộc. */
  private roomsFor(
    {
      type,
      workspaceId,
      tenantId,
      directUserLowId,
      directUserHighId,
    }: Conversation,
    messages: MessageDto[],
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
    return tenantId &&
      messages.some((message) => message.visibility === MessageVisibility.ALL)
      ? [workspaceRoom, Rooms.user(tenantId)]
      : [workspaceRoom];
  }

  // ─── Kiểm tra & tra cứu ──────────────────────────────────────

  /** Chủ trọ, hoặc nhân sự đã tham gia và còn quyền trả lời. */
  private async assertCanSend(
    workspace: Workspace,
    userId: string,
    conversationId: string,
  ): Promise<void> {
    if (workspace.userId === userId) return;

    const [member, canReply] = await Promise.all([
      this.memberRepository.findMember(conversationId, userId),
      this.canReply(workspace.id, userId),
    ]);
    if (!member || !canReply) {
      throw AppError.forbidden(t("chat.notMember"));
    }
  }

  private assertTenant(userRole: string): void {
    if (userRole !== UserRole.TENANT) {
      throw AppError.forbidden(t("chat.tenantOnly"));
    }
  }

  private async getTenantConversationOrFail(
    tenantId: string,
    id: string,
  ): Promise<Conversation> {
    const conversation = await this.conversationRepository
      .queryByTenant(tenantId)
      .andWhere("conversation.id = :id", { id })
      .getOne();
    if (!conversation) throw AppError.notFound(t("chat.notFound"));
    return conversation;
  }

  private async getWorkspaceConversationOrFail(
    workspaceId: string,
    userId: string,
    id: string,
  ): Promise<Conversation> {
    const conversation = await this.conversationRepository
      .queryByWorkspace(workspaceId, userId)
      .andWhere("conversation.id = :id", { id })
      .getOne();
    if (!conversation) throw AppError.notFound(t("chat.notFound"));
    return conversation;
  }

  private async getWorkspaceOrFail(id: string): Promise<Workspace> {
    const workspace = await this.workspaceRepository.findOneBy({ id });
    if (!workspace) throw AppError.notFound(t("workspace.notFound"));
    return workspace;
  }

  private async getPublicListingOrFail(id: string): Promise<Listing> {
    const listing = await this.listingRepository.findPublicById(
      id,
      todayInVietnam(),
    );
    if (!listing) throw AppError.conflict(t("chat.listingUnavailable"));
    return listing;
  }

  private async buildListingCard(
    listing: Listing,
  ): Promise<ListingCardPayload> {
    const images = await this.imageService.getImagesByEntity(
      ImageEntityType.LISTING,
      listing.id,
    );
    return {
      listingId: listing.id,
      title: listing.title,
      rentPrice: listing.rentPrice,
      coverImageUrl: images[0]?.url ?? null,
      area: listing.room.area,
    };
  }

  private async canReply(
    workspaceId: string,
    userId: string,
  ): Promise<boolean> {
    const permissions = await this.permissionService.getWorkspacePermissions(
      userId,
      workspaceId,
    );
    return permissions?.includes("chat.reply") ?? false;
  }

  private async filterCanReply(
    workspaceId: string,
    userIds: string[],
  ): Promise<Set<string>> {
    const ids = [...new Set(userIds)];
    const allowed = await Promise.all(
      ids.map((userId) => this.canReply(workspaceId, userId)),
    );
    return new Set(ids.filter((_, index) => allowed[index]));
  }

  /** Có nhân sự (không tính chủ trọ) trả lời được. */
  private async hasStaffReplier(workspace: Workspace): Promise<boolean> {
    const userIds =
      await this.roleAssignmentRepository.findActiveUserIdsByWorkspace(
        workspace.id,
      );
    const repliers = await this.filterCanReply(
      workspace.id,
      userIds.filter((userId) => userId !== workspace.userId),
    );
    return repliers.size > 0;
  }

  /** Thành viên hiện còn quyền trả lời. */
  private async findActiveMembers(
    workspaceId: string,
    conversationIds: string[],
  ): Promise<ConversationMember[]> {
    const members =
      await this.memberRepository.findByConversations(conversationIds);
    const activeIds = await this.filterCanReply(
      workspaceId,
      members.map((member) => member.userId),
    );
    return members.filter((member) => activeIds.has(member.userId));
  }

  /** Chủ trọ nhắc được mọi người có quyền trả lời, nhân sự chỉ nhắc được chủ trọ và thành viên. */
  private async findMentionableIds(
    workspace: Workspace,
    userId: string,
    conversationId: string,
  ): Promise<Set<string>> {
    let ids: Set<string>;
    if (workspace.userId === userId) {
      ids = await this.filterCanReply(
        workspace.id,
        await this.roleAssignmentRepository.findActiveUserIdsByWorkspace(
          workspace.id,
        ),
      );
    } else {
      const members = await this.findActiveMembers(workspace.id, [
        conversationId,
      ]);
      ids = new Set([
        workspace.userId,
        ...members.map((member) => member.userId),
      ]);
    }
    ids.delete(userId);
    return ids;
  }

  // ─── Dựng DTO ────────────────────────────────────────────────

  private async toMessageDtos(messages: Message[]): Promise<MessageDto[]> {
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
  private async findUserNames(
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
  private async findLastMessageMap(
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

  private async toTenantConversationDtos(
    conversations: Conversation[],
    tenantId: string,
  ): Promise<TenantConversationDto[]> {
    const ids = conversations.map((conversation) => conversation.id);
    const [lastMessages, unreadCounts, pinnedIds] = await Promise.all([
      this.findLastMessageMap(
        conversations.map((conversation) => conversation.lastPublicMessageId),
        tenantId,
        true,
      ),
      this.messageRepository.countUnread(ids, tenantId, true),
      this.conversationRepository.findPinnedIds(ids, tenantId),
    ]);

    return conversations.map((conversation) => ({
      id: conversation.id,
      workspace: {
        ...toWorkspaceDto(conversation.workspace),
        isDeleted: conversation.workspace.deletedAt != null,
      },
      lastMessage:
        lastMessages.get(conversation.lastPublicMessageId ?? "") ?? null,
      unreadCount: unreadCounts.get(conversation.id) ?? 0,
      isPinned: pinnedIds.has(conversation.id),
    }));
  }

  private async toWorkspaceConversationDtos(
    conversations: Conversation[],
    userId: string,
    activeMembers: ConversationMember[],
  ): Promise<WorkspaceConversationDto[]> {
    const ids = conversations.map((conversation) => conversation.id);
    const [lastMessages, unreadCounts, mentionedIds, pinnedIds] =
      await Promise.all([
        this.findLastMessageMap(
          conversations.map((conversation) => conversation.lastMessageId),
          userId,
          false,
        ),
        this.messageRepository.countUnread(ids, userId, false),
        this.conversationRepository.findMentionedIds(ids, userId),
        this.conversationRepository.findPinnedIds(ids, userId),
      ]);

    return conversations.map((conversation) => {
      const members = activeMembers.filter(
        (member) => member.conversationId === conversation.id,
      );
      // `queryByWorkspace` luôn kèm người thuê.
      const tenant = conversation.tenant!;
      return {
        id: conversation.id,
        workspaceId: conversation.workspaceId,
        tenant: {
          id: tenant.id,
          name: tenant.fullName,
          avatarUrl: tenant.avatarUrl,
        },
        lastMessage: lastMessages.get(conversation.lastMessageId ?? "") ?? null,
        awaitingReply: conversation.awaitingReply,
        unreadCount: unreadCounts.get(conversation.id) ?? 0,
        mentionedMe: mentionedIds.has(conversation.id),
        isPinned: pinnedIds.has(conversation.id),
        isMember: members.some((member) => member.userId === userId),
        memberCount: members.length,
      };
    });
  }
}
