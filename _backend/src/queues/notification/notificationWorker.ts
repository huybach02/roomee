import { singleton } from "tsyringe";
import { Job } from "bullmq";
import { BaseWorker } from "../baseWorker.js";
import {
  NOTIFICATION_CATALOG,
  NotificationType,
} from "../../config/notificationCatalog.js";
import { NotificationRepository } from "../../repositories/notificationRepository.js";
import { WorkspaceRepository } from "../../repositories/workspaceRepository.js";
import { WorkspaceStaffRepository } from "../../repositories/workspaceStaffRepository.js";
import { PermissionService } from "../../services/permissionService.js";
import { RealtimeService } from "../../realtime/realtimeService.js";
import { Rooms } from "../../realtime/realtimeRooms.js";
import {
  RealtimeAction,
  RealtimeEntity,
} from "../../realtime/realtimeTypes.js";
import {
  CreateNotificationJobPayload,
  NOTIFICATION_QUEUE_NAME,
} from "./notificationQueue.js";

// singleton: stopQueueWorkers() resolve lại phải ra đúng instance đã start.
@singleton()
export class NotificationWorker extends BaseWorker<
  CreateNotificationJobPayload,
  void
> {
  constructor(
    private notificationRepository: NotificationRepository,
    private realtimeService: RealtimeService,
    private workspaceRepository: WorkspaceRepository,
    private workspaceStaffRepository: WorkspaceStaffRepository,
    private permissionService: PermissionService,
  ) {
    super(NOTIFICATION_QUEUE_NAME, 5);
  }

  protected async handleJob(
    job: Job<CreateNotificationJobPayload>,
  ): Promise<void> {
    const payload = job.data;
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
