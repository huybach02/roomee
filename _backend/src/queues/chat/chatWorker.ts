import { singleton } from "tsyringe";
import { Job } from "bullmq";
import { BaseWorker } from "../baseWorker.js";
import { Message } from "../../entities/message.js";
import { User } from "../../entities/user.js";
import { ConversationMemberRepository } from "../../repositories/conversationMemberRepository.js";
import { ImageRepository } from "../../repositories/imageRepository.js";
import { MessageMentionRepository } from "../../repositories/messageMentionRepository.js";
import { MessageRepository } from "../../repositories/messageRepository.js";
import { RefreshTokenRepository } from "../../repositories/refreshTokenRepository.js";
import { RoleAssignmentRepository } from "../../repositories/roleAssignmentRepository.js";
import { PermissionService } from "../../services/permissionService.js";
import { PushService } from "../../services/pushService.js";
import { renderMentions } from "../../utils/chatMention.js";
import {
  CHAT_PUSH_PREVIEW_LENGTH,
  ImageEntityType,
  MessageSenderRole,
  MessageVisibility,
} from "../../utils/constanst.js";
import { normalizeLocale, SupportedLocale, t } from "../../utils/i18n.js";
import { CHAT_QUEUE_NAME, ChatPushJobPayload } from "./chatQueue.js";

interface ChatPush {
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

    // Cuộc trò chuyện nội bộ không có người thuê.
    const { tenant } = message.conversation;
    if (!tenant) return;

    const push =
      message.senderRole === MessageSenderRole.TENANT
        ? await this.buildWorkspacePush(message, tenant)
        : await this.buildTenantPush(message, tenant);
    await this.send(message.conversationId, push);
  }

  private async buildTenantPush(
    message: Message,
    tenant: User,
  ): Promise<ChatPush> {
    const { workspace } = message.conversation;
    const mentions = await this.mentionRepository.findByMessages([message.id]);
    const imageCount = await this.countImages(message);

    return {
      userIds: [tenant.id],
      workspaceId: "",
      buildContent: (locale) => {
        const names = new Map(
          mentions.map((mention) => [
            mention.userId,
            mention.isOwner
              ? t("chatPush.owner", {}, locale)
              : (mention.name ?? t("chatPush.staff", {}, locale)),
          ]),
        );
        const senderName = message.sender?.fullName ?? workspace.name;
        const content = message.content
          ? renderMentions(message.content, names)
          : t("chatPush.sentImages", { count: imageCount }, locale);
        return {
          title: workspace.name,
          body: `${senderName}: ${this.toPreview(content)}`,
        };
      },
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
          type: "chat.message",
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

  private toPreview(content: string): string {
    // Tách theo ký tự để không cắt đôi emoji.
    const characters = [...content];
    return characters.length <= CHAT_PUSH_PREVIEW_LENGTH
      ? content
      : `${characters.slice(0, CHAT_PUSH_PREVIEW_LENGTH).join("")}…`;
  }
}
