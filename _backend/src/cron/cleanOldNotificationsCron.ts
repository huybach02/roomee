import cron, { type ScheduledTask } from "node-cron";
import { container } from "tsyringe";
import { NotificationRepository } from "../repositories/notificationRepository.js";
import { NOTIFICATION_RETENTION_DAYS } from "../utils/constanst.js";

/**
 * Lịch chạy cronjob xoá thông báo cũ hơn NOTIFICATION_RETENTION_DAYS ngày.
 * Mặc định: mỗi ngày lúc 00:30 ("30 0 * * *"), tuỳ chỉnh qua CLEAN_NOTIFICATIONS_CRON.
 */
const CRON_SCHEDULE = process.env.CLEAN_NOTIFICATIONS_CRON || "30 0 * * *";
const BATCH_SIZE = 5000;

let task: ScheduledTask | null = null;

export function initCleanOldNotificationsCron(): ScheduledTask {
  if (task) return task;

  task = cron.schedule(
    CRON_SCHEDULE,
    async () => {
      const startTime = Date.now();
      console.log("⏰ [Cron:CleanOldNotifications] Bắt đầu xoá thông báo cũ...");

      try {
        const repository = container.resolve(NotificationRepository);
        const cutoff = new Date(
          Date.now() - NOTIFICATION_RETENTION_DAYS * 24 * 60 * 60 * 1000,
        );
        const deletedCount = await repository.deleteOlderThan(
          cutoff,
          BATCH_SIZE,
        );
        const duration = ((Date.now() - startTime) / 1000).toFixed(2);

        console.log(
          `✅ [Cron:CleanOldNotifications] Đã xoá ${deletedCount} thông báo (${duration}s).`,
        );
      } catch (error) {
        console.error("❌ [Cron:CleanOldNotifications] Lỗi khi thực thi:", error);
      }
    },
    {
      name: "clean-old-notifications",
      noOverlap: true,
    },
  );

  console.log(
    `🕒 [Cron] Đã đăng ký cronjob CleanOldNotifications với lịch trình: "${CRON_SCHEDULE}"`,
  );

  return task;
}

export function stopCleanOldNotificationsCron(): void {
  if (task) {
    task.stop();
    task = null;
    console.log("🛑 [Cron] Đã dừng cronjob CleanOldNotifications.");
  }
}
