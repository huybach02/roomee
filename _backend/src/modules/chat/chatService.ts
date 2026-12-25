import { injectable } from "tsyringe";
import { EntityManager, SelectQueryBuilder } from "typeorm";
import { Conversation } from "../../entities/conversation.js";
import { ConversationMember } from "../../entities/conversationMember.js";
import { Listing } from "../../entities/listing.js";
import {
  ListingCardPayload,
  SystemMessagePayload,
} from "../../entities/message.js";
import { Workspace } from "../../entities/workspace.js";
import { Rooms } from "../../realtime/realtimeRooms.js";
import { RealtimeService } from "../../realtime/realtimeService.js";
import {
  RealtimeAction,
  RealtimeEntity,
} from "../../realtime/realtimeTypes.js";
import { ConversationMemberRepository } from "../../repositories/conversationMemberRepository.js";
import {
  ConversationCounters,
  ConversationRepository,
} from "../../repositories/conversationRepository.js";
import { ListingRepository } from "../../repositories/listingRepository.js";
import { MessageRepository } from "../../repositories/messageRepository.js";
import { RoleAssignmentRepository } from "../../repositories/roleAssignmentRepository.js";
import { WorkspaceRepository } from "../../repositories/workspaceRepository.js";
import { ImageService } from "../../services/imageService.js";
import { PermissionService } from "../../services/permissionService.js";
import { AppError } from "../../utils/appError.js";
import {
  CHAT_MAX_PINNED_CONVERSATIONS,
  ConversationJoinedVia,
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
  ChatMessageService,
  MentionDto,
  MessageDto,
  type NewMessage,
  ReadReceiptDto,
  SendMessageResult,
} from "./chatMessageService.js";
import {
  MessageQueryDto,
  ReactDto,
  SendMessageDto,
  SendTenantMessageDto,
  SendWorkspaceMessageDto,
  TenantConversationQueryDto,
  WorkspaceConversationQueryDto,
} from "./chatSchema.js";

export interface ChatWorkspaceDto {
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

export function toWorkspaceDto(workspace: Workspace): ChatWorkspaceDto {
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
    private chatMessageService: ChatMessageService,
    private messageRepository: MessageRepository,
    private memberRepository: ConversationMemberRepository,
    private roleAssignmentRepository: RoleAssignmentRepository,
    private listingRepository: ListingRepository,
    private workspaceRepository: WorkspaceRepository,
    private imageService: ImageService,
    private permissionService: PermissionService,
    private realtimeService: RealtimeService,
    private notificationService: NotificationService,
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
    return this.chatMessageService.toMessageDtos(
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
    await this.chatMessageService.markRead(
      conversation,
      tenantId,
      seq,
      conversation.lastPublicMessageSeq,
    );
  }

  /** Khu trọ đã xem tới đâu, tính cả chủ trọ và nhân sự trả lời được. */
  public async getTenantReads(
    tenantId: string,
    id: string,
  ): Promise<ReadReceiptDto[]> {
    const conversation = await this.getTenantConversationOrFail(tenantId, id);
    const reads = (await this.conversationRepository.findReads(id)).filter(
      (read) => read.userId !== tenantId,
    );
    const replierIds = await this.filterCanReply(
      conversation.workspaceId,
      reads.map((read) => read.userId),
    );
    const latest = reads
      .filter((read) => replierIds.has(read.userId))
      .reduce((max, read) => {
        const seq = BigInt(read.seq);
        return seq > max ? seq : max;
      }, 0n);
    if (latest === 0n) return [];

    // Không trả số của ghi chú nội bộ cho người thuê.
    const publicSeq = BigInt(conversation.lastPublicMessageSeq);
    const seq = latest < publicSeq ? latest : publicSeq;
    return [{ userId: null, name: null, seq: seq.toString() }];
  }

  public async notifyTenantTyping(tenantId: string, id: string): Promise<void> {
    const conversation = await this.getTenantConversationOrFail(tenantId, id);
    if (conversation.workspace.deletedAt) {
      throw AppError.conflict(t("chat.workspaceInactive"));
    }
    await this.chatMessageService.notifyTyping(
      conversation,
      tenantId,
      MessageSenderRole.TENANT,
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
    return this.chatMessageService.recall(tenantId, id, messageId);
  }

  public async getTenantPins(
    tenantId: string,
    id: string,
  ): Promise<MessageDto[]> {
    await this.getTenantConversationOrFail(tenantId, id);
    return this.chatMessageService.toMessageDtos(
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
    return this.chatMessageService.setPinned({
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
    return this.chatMessageService.react(
      tenantId,
      id,
      messageId,
      dto.emoji,
      true,
    );
  }

  public async hideTenantMessage(
    tenantId: string,
    id: string,
    messageId: string,
  ): Promise<void> {
    const conversation = await this.getTenantConversationOrFail(tenantId, id);
    await this.chatMessageService.hide(
      conversation,
      tenantId,
      messageId,
      true,
    );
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
    return this.chatMessageService.toMessageDtos(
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

    const result = await this.chatMessageService.sendMessage({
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
    return this.chatMessageService.recall(userId, id, messageId);
  }

  public async getWorkspacePins(
    workspaceId: string,
    userId: string,
    id: string,
  ): Promise<MessageDto[]> {
    await this.getWorkspaceConversationOrFail(workspaceId, userId, id);
    return this.chatMessageService.toMessageDtos(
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
    return this.chatMessageService.setPinned({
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
    return this.chatMessageService.react(
      userId,
      id,
      messageId,
      dto.emoji,
      false,
    );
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
    await this.chatMessageService.hide(
      conversation,
      userId,
      messageId,
      false,
    );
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
    const names = await this.chatMessageService.findUserNames(ids);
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
      await this.chatMessageService.changeMembers(id, async (manager) =>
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

    await this.chatMessageService.changeMembers(id, async (manager) => {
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

    await this.chatMessageService.changeMembers(id, async (manager) => {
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
    await this.chatMessageService.markRead(
      conversation,
      userId,
      seq,
      conversation.lastMessageSeq,
      // Người chỉ có quyền xem thì không tính là khu trọ đã xem.
      await this.canReply(workspaceId, userId),
    );
  }

  /** Người thuê đã xem tới đâu. */
  public async getWorkspaceReads(
    workspaceId: string,
    userId: string,
    id: string,
  ): Promise<ReadReceiptDto[]> {
    const { tenant } = await this.getWorkspaceConversationOrFail(
      workspaceId,
      userId,
      id,
    );
    return (await this.conversationRepository.findReads(id))
      .filter((read) => read.userId === tenant?.id)
      .map((read) => ({ ...read, name: tenant?.fullName ?? null }));
  }

  public async notifyWorkspaceTyping(
    workspaceId: string,
    userId: string,
    id: string,
  ): Promise<void> {
    const workspace = await this.getWorkspaceOrFail(workspaceId);
    const conversation = await this.getWorkspaceConversationOrFail(
      workspaceId,
      userId,
      id,
    );
    await this.assertCanSend(workspace, userId, id);
    await this.chatMessageService.notifyTyping(
      conversation,
      userId,
      workspace.userId === userId
        ? MessageSenderRole.LANDLORD
        : MessageSenderRole.STAFF,
    );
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
    const lastMessages = await this.chatMessageService.findLastMessageMap(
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
    return this.chatMessageService.sendMessage({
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

  private async toTenantConversationDtos(
    conversations: Conversation[],
    tenantId: string,
  ): Promise<TenantConversationDto[]> {
    const ids = conversations.map((conversation) => conversation.id);
    const [lastMessages, unreadCounts, pinnedIds] = await Promise.all([
      this.chatMessageService.findLastMessageMap(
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
        this.chatMessageService.findLastMessageMap(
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
