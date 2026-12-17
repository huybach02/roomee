import { singleton } from "tsyringe";
import { Job } from "bullmq";
import { BaseWorker } from "../baseWorker.js";
import {
  NOTIFICATION_CATALOG,
  NotificationType,
} from "../../config/notificationCatalog.js";
import { NotificationRepository } from "../../repositories/notificationRepository.js";
import { RefreshTokenRepository } from "../../repositories/refreshTokenRepository.js";
import { WorkspaceRepository } from "../../repositories/workspaceRepository.js";
import { WorkspaceStaffRepository } from "../../repositories/workspaceStaffRepository.js";
import { PermissionService } from "../../services/permissionService.js";
import { PushService } from "../../services/pushService.js";
import { RealtimeService } from "../../realtime/realtimeService.js";
import { Rooms } from "../../realtime/realtimeRooms.js";
import {
  RealtimeAction,
  RealtimeEntity,
} from "../../realtime/realtimeTypes.js";
import { normalizeLocale, SupportedLocale, t } from "../../utils/i18n.js";
import {
  CreateNotificationJobPayload,
  NOTIFICATION_QUEUE_NAME,
  NotificationJobName,
  NotificationJobPayload,
  NotificationQueue,
  PushNotificationJobPayload,
} from "./notificationQueue.js";

// singleton: stopQueueWorkers() resolve lại phải ra đúng instance đã start.
@singleton()
export class NotificationWorker extends BaseWorker<
  NotificationJobPayload,
  void
> {
  constructor(
    private notificationRepository: NotificationRepository,
    private refreshTokenRepository: RefreshTokenRepository,
    private notificationQueue: NotificationQueue,
    private pushService: PushService,
    private realtimeService: RealtimeService,
    private workspaceRepository: WorkspaceRepository,
    private workspaceStaffRepository: WorkspaceStaffRepository,
    private permissionService: PermissionService,
  ) {
    super(NOTIFICATION_QUEUE_NAME, 5);
  }

  protected async handleJob(job: Job<NotificationJobPayload>): Promise<void> {
    if (job.name === NotificationJobName.PUSH) {
      await this.handlePushJob(job.data as PushNotificationJobPayload);
      return;
    }
    await this.handleCreateJob(job.data as CreateNotificationJobPayload);
  }

  private async handleCreateJob(
    payload: CreateNotificationJobPayload,
  ): Promise<void> {
    const userIds = await this.resolveRecipients(payload);
    if (userIds.length === 0) return;

    await this.notificationRepository.insertForUsers(payload, userIds);

    const [rows, unreadCounts] = await Promise.all([
      this.notificationRepository.findByEvent(payload.eventId),
      this.notificationRepository.countUnreadByUsers(userIds),
    ]);

    for (const row of rows) {
      this.realtimeService.emit(Rooms.user(row.userId), {
        entity: RealtimeEntity.NOTIFICATION,
        action: RealtimeAction.CREATED,
        id: row.id,
        ...(payload.workspaceId ? { workspaceId: payload.workspaceId } : {}),
        actorId: payload.actorId,
        data: { unreadCount: unreadCounts.get(row.userId) ?? 0 },
      });
    }

    if (rows.length > 0) {
      await this.notificationQueue.addPushJob({ eventId: payload.eventId });
    }
  }

  private async handlePushJob(
    payload: PushNotificationJobPayload,
  ): Promise<void> {
    if (!this.pushService.isEnabled()) return;

    const rows = await this.notificationRepository.findForPushByEvent(
      payload.eventId,
    );
    if (rows.length === 0) return;

    const userIds = [...new Set(rows.map((row) => row.userId))];
    const [targets, unreadCounts] = await Promise.all([
      this.refreshTokenRepository.findActiveFcmTargetsByUsers(userIds),
      this.notificationRepository.countUnreadByUsers(userIds),
    ]);
    if (targets.length === 0) return;

    const tokensByUser = new Map<string, Map<SupportedLocale, Set<string>>>();
    for (const target of targets) {
      const locale = normalizeLocale(target.locale);
      let byLocale = tokensByUser.get(target.userId);
      if (!byLocale) {
        byLocale = new Map();
        tokensByUser.set(target.userId, byLocale);
      }
      let tokens = byLocale.get(locale);
      if (!tokens) {
        tokens = new Set();
        byLocale.set(locale, tokens);
      }
      tokens.add(target.fcmToken);
    }

    for (const row of rows) {
      const byLocale = tokensByUser.get(row.userId);
      if (!byLocale) continue;

      const unreadCount = unreadCounts.get(row.userId) ?? 0;
      const key = `notificationTypes.${row.type}`;
      const data: Record<string, string> = {
        notificationId: row.id,
        type: row.type,
        workspaceId: row.workspaceId ?? "",
        entityId: row.entityId ?? "",
      };

      for (const [locale, tokenSet] of byLocale) {
        const title = t(`${key}.title`, row.params, locale);
        const body = t(`${key}.body`, row.params, locale);
        const { invalidTokens } = await this.pushService.sendMulticast({
          tokens: [...tokenSet],
          title,
          body,
          data,
          unreadCount,
        });
        if (invalidTokens.length > 0) {
          await this.refreshTokenRepository.clearFcmTokens(invalidTokens);
        }
      }
    }
  }

  private async resolveRecipients(
    payload: CreateNotificationJobPayload,
  ): Promise<string[]> {
    const { to } = payload;
    const userIds = new Set(
      "users" in to
        ? to.users
        : await this.resolveWorkspaceUsers(to.workspace, payload.type),
    );
    if ("workspace" in to) {
      for (const id of to.except ?? []) userIds.delete(id);
    }
    if (!payload.includeActor && payload.actorId) {
      userIds.delete(payload.actorId);
    }
    return [...userIds];
  }

  /** Chủ trọ + nhân sự còn truy cập được workspace và có quyền theo catalog. */
  private async resolveWorkspaceUsers(
    workspaceId: string,
    type: string,
  ): Promise<string[]> {
    const workspace = await this.workspaceRepository.findOneBy({
      id: workspaceId,
    });
    if (!workspace) return [];

    const candidates = new Set([
      workspace.userId,
      ...(await this.workspaceStaffRepository.findUserIdsByWorkspace(
        workspaceId,
      )),
    ]);
    const permission =
      NOTIFICATION_CATALOG[type as NotificationType]?.permission ?? null;

    const allowed = await Promise.all(
      [...candidates].map(async (userId) => {
        const permissions =
          await this.permissionService.getWorkspacePermissions(
            userId,
            workspaceId,
          );
        if (!permissions) return null;
        if (permission && !permissions.includes(permission)) return null;
        return userId;
      }),
    );
    return allowed.filter((userId): userId is string => userId !== null);
  }
}
