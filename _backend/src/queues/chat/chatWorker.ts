import { singleton } from "tsyringe";
import { Job } from "bullmq";
import { BaseWorker } from "../baseWorker.js";
import { Message } from "../../entities/message.js";
import { User } from "../../entities/user.js";
import { ConversationMemberRepository } from "../../repositories/conversationMemberRepository.js";
import { ImageRepository } from "../../repositories/imageRepository.js";
import {
  MessageMentionRepository,
  type MessageMentionRow,
} from "../../repositories/messageMentionRepository.js";
import { MessageRepository } from "../../repositories/messageRepository.js";
import { RefreshTokenRepository } from "../../repositories/refreshTokenRepository.js";
import { RoleAssignmentRepository } from "../../repositories/roleAssignmentRepository.js";
import { WorkspaceStaffRepository } from "../../repositories/workspaceStaffRepository.js";
import { PermissionService } from "../../services/permissionService.js";
import { PushService } from "../../services/pushService.js";
import { renderMentions } from "../../utils/chatMention.js";
import {
  CHAT_PUSH_PREVIEW_LENGTH,
  ConversationType,
  ImageEntityType,
  MessageSenderRole,
  MessageVisibility,
} from "../../utils/constanst.js";
import { normalizeLocale, SupportedLocale, t } from "../../utils/i18n.js";
import { CHAT_QUEUE_NAME, ChatPushJobPayload } from "./chatQueue.js";

interface ChatPush {
  type: "chat.message" | "chat.internal";
  userIds: string[];
  /** Trống khi gửi cho người thuê. */
  workspaceId: string;
  buildContent: (locale: SupportedLocale) => { title: string; body: string };
}

// singleton: stopQueueWorkers() resolve lại phải ra đúng instance đã start.
@singleton()
export class ChatWorker extends BaseWorker<ChatPushJobPayload, void> {
  constructor(
    private messageRepository: MessageRepository,
    private mentionRepository: MessageMentionRepository,
    private imageRepository: ImageRepository,
    private memberRepository: ConversationMemberRepository,
    private roleAssignmentRepository: RoleAssignmentRepository,
    private staffRepository: WorkspaceStaffRepository,
    private refreshTokenRepository: RefreshTokenRepository,
    private permissionService: PermissionService,
    private pushService: PushService,
  ) {
    super(CHAT_QUEUE_NAME, 5);
  }

  protected async handleJob(job: Job<ChatPushJobPayload>): Promise<void> {
    if (!this.pushService.isEnabled()) return;

    const message = await this.messageRepository.findForPush(
      job.data.messageId,
    );
    // Ghi chú nội bộ không có push: nội dung sẽ tới máy người thuê.
    if (!message || message.visibility === MessageVisibility.INTERNAL) return;
    if (message.recalledAt) return;

    await this.send(message.conversationId, await this.buildPush(message));
  }

  private async buildPush(message: Message): Promise<ChatPush> {
    // Cuộc trò chuyện nội bộ không có người thuê.
    const { tenant } = message.conversation;
    if (!tenant) return this.buildInternalPush(message);
    return message.senderRole === MessageSenderRole.TENANT
      ? this.buildWorkspacePush(message, tenant)
      : this.buildTenantPush(message, tenant);
  }

  /**
   * Nhóm chung gửi cho mọi người còn vào được khu trọ, 1-1 chỉ gửi cho người kia.
   * Người được nhắc đã có thông báo riêng nên không gửi thêm.
   */
  private async buildInternalPush(message: Message): Promise<ChatPush> {
    const { type, workspace, directUserLowId, directUserHighId } =
      message.conversation;
    const isGroup = type === ConversationType.INTERNAL_GROUP;
    const candidateIds = isGroup
      ? [
          workspace.userId,
          ...(await this.staffRepository.findUserIdsByWorkspace(workspace.id)),
          ...(await this.roleAssignmentRepository.findActiveUserIdsByWorkspace(
            workspace.id,
          )),
        ]
      : [directUserLowId, directUserHighId].filter((id) => id !== null);
    const mentions = await this.mentionRepository.findByMessages([message.id]);
    const renderContent = await this.contentRenderer(message, mentions);
    const excludedIds = new Set([
      message.senderId,
      ...mentions.map((mention) => mention.userId),
    ]);

    return {
      type: "chat.internal",
      userIds: await this.filterAccess(
        workspace.id,
        [...new Set(candidateIds)].filter((id) => !excludedIds.has(id)),
      ),
      workspaceId: workspace.id,
      buildContent: (locale) => {
        const senderName =
          message.sender?.fullName ??
          t(
            message.senderRole === MessageSenderRole.LANDLORD
              ? "chatPush.owner"
              : "chatPush.staff",
            {},
            locale,
          );
        const content = renderContent(locale);
        return isGroup
          ? {
              title: t(
                "chatPush.internalGroup",
                { workspaceName: workspace.name },
                locale,
              ),
              body: `${senderName}: ${content}`,
            }
          : { title: `${senderName} · ${workspace.name}`, body: content };
      },
    };
  }

  private async buildTenantPush(
    message: Message,
    tenant: User,
  ): Promise<ChatPush> {
    const { workspace } = message.conversation;
    const renderContent = await this.contentRenderer(
      message,
      await this.mentionRepository.findByMessages([message.id]),
    );

    return {
      type: "chat.message",
      userIds: [tenant.id],
      workspaceId: "",
      buildContent: (locale) => ({
        title: workspace.name,
        body: `${message.sender?.fullName ?? workspace.name}: ${renderContent(locale)}`,
      }),
    };
  }

  /** Nội dung tin rút gọn theo ngôn ngữ người nhận, mã nhắc được thay bằng tên. */
  private async contentRenderer(
    message: Message,
    mentions: MessageMentionRow[],
  ): Promise<(locale: SupportedLocale) => string> {
    const imageCount = await this.countImages(message);

    return (locale) => {
      const names = new Map(
        mentions.map((mention) => [
          mention.userId,
          mention.isOwner
            ? t("chatPush.owner", {}, locale)
            : (mention.name ?? t("chatPush.staff", {}, locale)),
        ]),
      );
      return this.toPreview(
        message.content
          ? renderMentions(message.content, names)
          : t("chatPush.sentImages", { count: imageCount }, locale),
      );
    };
  }

  /** Gửi cho các thành viên; chưa ai tham gia thì gửi cho mọi nhân sự có quyền trả lời, không có ai thì gửi cho chủ trọ. */
  private async buildWorkspacePush(
    message: Message,
    tenant: User,
  ): Promise<ChatPush> {
    const { workspaceId, workspace } = message.conversation;
    const tenantNameOf = (locale: SupportedLocale): string =>
      tenant.fullName ?? t("chat.unnamedTenant", {}, locale);

    const members = await this.memberRepository.findByConversations([
      message.conversationId,
    ]);
    const memberIds = await this.filterCanReply(
      workspaceId,
      members.map((member) => member.userId),
    );
    if (memberIds.length > 0) {
      const imageCount = await this.countImages(message);
      return {
        type: "chat.message",
        userIds: memberIds,
        workspaceId,
        buildContent: (locale) => ({
          title: tenantNameOf(locale),
          body: this.toPreview(
            message.content ??
              t("chatPush.sentImages", { count: imageCount }, locale),
          ),
        }),
      };
    }

    const staffIds =
      await this.roleAssignmentRepository.findActiveUserIdsByWorkspace(
        workspaceId,
      );
    const replierIds = await this.filterCanReply(
      workspaceId,
      staffIds.filter((userId) => userId !== workspace.userId),
    );
    return {
      type: "chat.message",
      userIds: replierIds.length > 0 ? replierIds : [workspace.userId],
      workspaceId,
      buildContent: (locale) => ({
        title: workspace.name,
        body: t(
          "chatPush.newMessage",
          { tenantName: tenantNameOf(locale) },
          locale,
        ),
      }),
    };
  }

  private async countImages(message: Message): Promise<number> {
    const images = await this.imageRepository.findByEntity(
      ImageEntityType.MESSAGE,
      message.id,
    );
    return images.length;
  }

  private async send(conversationId: string, push: ChatPush): Promise<void> {
    const targets =
      await this.refreshTokenRepository.findActiveFcmTargetsByUsers(
        push.userIds,
      );

    const tokensByLocale = new Map<SupportedLocale, Set<string>>();
    for (const target of targets) {
      const locale = normalizeLocale(target.locale);
      const tokens = tokensByLocale.get(locale) ?? new Set();
      tokensByLocale.set(locale, tokens.add(target.fcmToken));
    }

    for (const [locale, tokens] of tokensByLocale) {
      const { invalidTokens } = await this.pushService.sendMulticast({
        tokens: [...tokens],
        ...push.buildContent(locale),
        data: {
          type: push.type,
          workspaceId: push.workspaceId,
          entityId: conversationId,
        },
        tag: conversationId,
      });
      await this.refreshTokenRepository.clearFcmTokens(invalidTokens);
    }
  }

  private async filterCanReply(
    workspaceId: string,
    userIds: string[],
  ): Promise<string[]> {
    const allowed = await Promise.all(
      userIds.map(async (userId) => {
        const permissions =
          await this.permissionService.getWorkspacePermissions(
            userId,
            workspaceId,
          );
        return permissions?.includes("chat.reply") ?? false;
      }),
    );
    return userIds.filter((_, index) => allowed[index]);
  }

  /** Những người còn vào được khu trọ. */
  private async filterAccess(
    workspaceId: string,
    userIds: string[],
  ): Promise<string[]> {
    const permissions = await Promise.all(
      userIds.map((userId) =>
        this.permissionService.getWorkspacePermissions(userId, workspaceId),
      ),
    );
    return userIds.filter((_, index) => permissions[index] !== null);
  }

  private toPreview(content: string): string {
    // Tách theo ký tự để không cắt đôi emoji.
    const characters = [...content];
    return characters.length <= CHAT_PUSH_PREVIEW_LENGTH
      ? content
      : `${characters.slice(0, CHAT_PUSH_PREVIEW_LENGTH).join("")}…`;
  }
}
