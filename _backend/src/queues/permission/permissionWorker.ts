import { injectable } from "tsyringe";
import { Job } from "bullmq";
import { BaseWorker } from "../baseWorker.js";
import { RealtimeService } from "../../realtime/realtimeService.js";
import { Rooms } from "../../realtime/realtimeRooms.js";
import {
  RealtimeAction,
  RealtimeEntity,
} from "../../realtime/realtimeTypes.js";
import {
  PERMISSION_QUEUE_NAME,
  PermissionJobPayload,
} from "./permissionQueue.js";

@injectable()
export class PermissionWorker extends BaseWorker<PermissionJobPayload, void> {
  constructor(private realtimeService: RealtimeService) {
    super(PERMISSION_QUEUE_NAME, 5);
  }

  /** Vai trò tạm vừa bắt đầu / hết hạn. Idempotent: chạy lại không sai. */
  protected async handleJob(job: Job<PermissionJobPayload>): Promise<void> {
    const { userId, roleId, workspaceId } = job.data;

    await this.realtimeService.notifyPermissionChanged([userId], workspaceId);

    // Màn của chủ trọ (danh sách vai trò, tab "Vai trò & quyền") tự tải lại.
    this.realtimeService.emit(Rooms.workspace(workspaceId), {
      entity: RealtimeEntity.ROLE,
      action: RealtimeAction.UPDATED,
      id: roleId,
      workspaceId,
    });
  }
}
