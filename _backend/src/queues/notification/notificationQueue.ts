import { singleton } from "tsyringe";
import { BaseQueue } from "../baseQueue.js";
import type { NotificationParams } from "../../entities/notification.js";

export const NOTIFICATION_QUEUE_NAME = "notification-queue";

export enum NotificationJobName {
  CREATE = "create",
  PUSH = "push",
}

export type NotificationRecipients =
  | { users: string[] }
  /** Chủ trọ + nhân sự của workspace, lọc theo `permission` của loại thông báo trong catalog. */
  | { workspace: string; except?: string[] };

export interface CreateNotificationJobPayload {
  eventId: string;
  type: string;
  to: NotificationRecipients;
  workspaceId: string | null;
  entityId: string | null;
  params: NotificationParams;
  actorId: string | null;
  includeActor: boolean;
}

export interface PushNotificationJobPayload {
  eventId: string;
}

export type NotificationJobPayload =
  | CreateNotificationJobPayload
  | PushNotificationJobPayload;

@singleton()
export class NotificationQueue extends BaseQueue<NotificationJobPayload> {
  constructor() {
    super(NOTIFICATION_QUEUE_NAME);
  }

  /** BullMQ không cho dấu ":" trong custom id → dùng "-". Trùng jobId thì BullMQ bỏ qua. */
  public async addCreateJob(
    payload: CreateNotificationJobPayload,
  ): Promise<void> {
    await this.addJob(NotificationJobName.CREATE, payload, {
      jobId: `create-${payload.eventId}`,
    });
  }

  public async addPushJob(payload: PushNotificationJobPayload): Promise<void> {
    await this.addJob(NotificationJobName.PUSH, payload, {
      jobId: `push-${payload.eventId}`,
    });
  }
}
