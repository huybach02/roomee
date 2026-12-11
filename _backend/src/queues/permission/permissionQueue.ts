import { singleton } from "tsyringe";
import { BaseQueue } from "../baseQueue.js";
import type { RoleAssignment } from "../../entities/roleAssignment.js";

export const PERMISSION_QUEUE_NAME = "permission-queue";

export enum PermissionJobKind {
  START = "start",
  EXPIRE = "expire",
}

export interface PermissionJobPayload {
  assignmentId: string;
  userId: string;
  roleId: string;
  workspaceId: string;
  kind: PermissionJobKind;
}

// Chạy trễ hơn mốc một chút để lúc tính lại quyền, assignment chắc chắn đã đổi trạng thái.
const DELAY_BUFFER_MS = 1000;

// BullMQ không cho dấu ":" trong custom id → dùng "-".
const jobId = (assignmentId: string, kind: PermissionJobKind): string =>
  `assignment-${assignmentId}-${kind}`;

/**
 * Job bắt đầu / hết hạn của vai trò tạm (mục 8.7). Job chỉ để xoá cache + báo realtime;
 * mất job thì quyền vẫn đúng nhờ điều kiện thời gian + TTL cache.
 */
@singleton()
export class PermissionQueue extends BaseQueue<PermissionJobPayload> {
  constructor() {
    super(PERMISSION_QUEUE_NAME, { removeOnComplete: true });
  }

  /** Đặt (lại) job theo `startsAt` / `expiresAt` hiện tại của assignment. Gọi sau khi commit. */
  public async schedule(
    assignment: RoleAssignment,
    workspaceId: string,
  ): Promise<void> {
    try {
      await this.removeJobs([assignment.id]);

      const now = Date.now();
      const marks: [PermissionJobKind, Date | null][] = [
        [PermissionJobKind.START, assignment.startsAt],
        [PermissionJobKind.EXPIRE, assignment.expiresAt],
      ];
      for (const [kind, at] of marks) {
        if (!at || at.getTime() <= now) continue;
        await this.addJob(
          kind,
          {
            assignmentId: assignment.id,
            userId: assignment.userId,
            roleId: assignment.roleId,
            workspaceId,
            kind,
          },
          {
            jobId: jobId(assignment.id, kind),
            delay: at.getTime() - now + DELAY_BUFFER_MS,
          },
        );
      }
    } catch (error) {
      console.error("[PermissionQueue] Failed to schedule jobs:", error);
    }
  }

  /** Xoá job của các assignment bị thu hồi / xoá. */
  public async cancel(assignmentIds: string[]): Promise<void> {
    try {
      await this.removeJobs(assignmentIds);
    } catch (error) {
      console.error("[PermissionQueue] Failed to cancel jobs:", error);
    }
  }

  private async removeJobs(assignmentIds: string[]): Promise<void> {
    await Promise.all(
      assignmentIds.flatMap((id) =>
        Object.values(PermissionJobKind).map((kind) =>
          this.queue.remove(jobId(id, kind)),
        ),
      ),
    );
  }
}
