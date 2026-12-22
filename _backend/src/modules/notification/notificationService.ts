import { randomUUID } from "node:crypto";
import { injectable } from "tsyringe";
import type { NotificationType } from "../../config/notificationCatalog.js";
import type {
  Notification,
  NotificationParams,
} from "../../entities/notification.js";
import {
  NotificationQueue,
  NotificationRecipients,
} from "../../queues/notification/notificationQueue.js";
import { NotificationRepository } from "../../repositories/notificationRepository.js";
import { RefreshTokenRepository } from "../../repositories/refreshTokenRepository.js";
import { RealtimeService } from "../../realtime/realtimeService.js";
import { Rooms } from "../../realtime/realtimeRooms.js";
import {
  RealtimeAction,
  RealtimeEntity,
  RealtimeActionType,
} from "../../realtime/realtimeTypes.js";
import { AppError } from "../../utils/appError.js";
import { SupportedLocale, t } from "../../utils/i18n.js";
import { PaginationResult, QueryHelper } from "../../utils/queryHelper.js";
import { RequestContext } from "../../utils/requestContext.js";
import { NotificationQueryDto } from "./notificationSchema.js";

export interface NotifyInput {
  type: NotificationType;
  to: NotificationRecipients;
  workspaceId?: string;
  entityId?: string;
  params?: NotificationParams;
  /** Mặc định false: không gửi cho chính người thao tác. */
  includeActor?: boolean;
  /** uuid cố định của sự kiện, gọi lại cùng mã thì không tạo thông báo trùng. */
  eventId?: string;
}

export interface NotificationItem {
  id: string;
  type: string;
  title: string;
  body: string;
  entityId: string | null;
  workspace: {
    id: string;
    name: string;
    code: string;
    icon: string | null;
    color: string | null;
    isDeleted: boolean;
  } | null;
  isRead: boolean;
  createdAt: Date;
}

@injectable()
export class NotificationService {
  constructor(
    private notificationQueue: NotificationQueue,
    private notificationRepository: NotificationRepository,
    private refreshTokenRepository: RefreshTokenRepository,
    private realtimeService: RealtimeService,
  ) {}

  public async notify(input: NotifyInput): Promise<void> {
    try {
      await this.notificationQueue.addCreateJob({
        eventId: input.eventId ?? randomUUID(),
        type: input.type,
        to: input.to,
        workspaceId: input.workspaceId ?? null,
        entityId: input.entityId ?? null,
        params: input.params ?? {},
        actorId: RequestContext.getUserId(),
        includeActor: input.includeActor ?? false,
      });
    } catch (error) {
      console.error(
        `[NotificationService] Failed to enqueue "${input.type}":`,
        error,
      );
    }
  }

  public async getNotifications(
    userId: string,
    query: NotificationQueryDto,
  ): Promise<PaginationResult<NotificationItem>> {
    const result = await QueryHelper.paginate(
      this.notificationRepository.queryByUser(userId),
      query.page,
      query.limit,
    );
    return { ...result, data: result.data.map((item) => this.toItem(item)) };
  }

  public async getNotificationById(
    userId: string,
    id: string,
  ): Promise<NotificationItem> {
    return this.toItem(await this.getOwnedOrFail(userId, id));
  }

  public async getUnreadCount(userId: string): Promise<number> {
    return this.notificationRepository.countUnread(userId);
  }

  public async markRead(userId: string, id: string): Promise<number> {
    const notification = await this.getOwnedOrFail(userId, id);
    if (notification.readAt) {
      return this.notificationRepository.countUnread(userId);
    }

    await this.notificationRepository.markRead(id, userId);
    const unreadCount = await this.notificationRepository.countUnread(userId);
    this.emitUnread(userId, RealtimeAction.UPDATED, unreadCount, id);
    return unreadCount;
  }

  public async markAllRead(userId: string): Promise<number> {
    await this.notificationRepository.markAllRead(userId);
    this.emitUnread(userId, RealtimeAction.BULK_CHANGED, 0);
    return 0;
  }

  public async registerDeviceToken(
    sessionId: string | undefined,
    fcmToken: string,
    locale: SupportedLocale,
  ): Promise<void> {
    if (!sessionId) {
      throw AppError.unauthorized(t("common.unauthorized"));
    }
    await this.refreshTokenRepository.setFcmToken(sessionId, fcmToken, locale);
  }

  private async getOwnedOrFail(
    userId: string,
    id: string,
  ): Promise<Notification> {
    const notification = await this.notificationRepository.findOneByUser(
      id,
      userId,
    );
    if (!notification) {
      throw AppError.notFound(t("notification.notFound"));
    }
    return notification;
  }

  private emitUnread(
    userId: string,
    action: RealtimeActionType,
    unreadCount: number,
    id?: string,
  ): void {
    this.realtimeService.emit(Rooms.user(userId), {
      entity: RealtimeEntity.NOTIFICATION,
      action,
      ...(id ? { id } : {}),
      data: { unreadCount },
    });
  }

  private toItem(notification: Notification): NotificationItem {
    const { workspace } = notification;
    const key = `notificationTypes.${notification.type}`;

    return {
      id: notification.id,
      type: notification.type,
      title: t(`${key}.title`, notification.params),
      body: t(`${key}.body`, notification.params),
      entityId: notification.entityId,
      workspace: workspace
        ? {
            id: workspace.id,
            name: workspace.name,
            code: workspace.code,
            icon: workspace.icon,
            color: workspace.color,
            isDeleted: workspace.deletedAt !== null,
          }
        : null,
      isRead: notification.readAt !== null,
      createdAt: notification.createdAt,
    };
  }
}
