import { singleton } from "tsyringe";
import { Job } from "bullmq";
import { BaseWorker } from "../baseWorker.js";
import { NotificationRepository } from "../../repositories/notificationRepository.js";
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
  ) {
    super(NOTIFICATION_QUEUE_NAME, 5);
  }

  protected async handleJob(
    job: Job<CreateNotificationJobPayload>,
  ): Promise<void> {
    const payload = job.data;
    const userIds = this.resolveRecipients(payload);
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

  private resolveRecipients(payload: CreateNotificationJobPayload): string[] {
    const userIds = new Set(payload.to.users);
    if (!payload.includeActor && payload.actorId) {
      userIds.delete(payload.actorId);
    }
    return [...userIds];
  }
}
