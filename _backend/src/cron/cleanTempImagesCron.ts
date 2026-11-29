import cron, { type ScheduledTask } from "node-cron";
import { container } from "tsyringe";
import { ImageService } from "../services/imageService.js";
import { TEMP_IMAGE_TTL_HOURS } from "../utils/constanst.js";

/**
 * Lịch chạy cronjob dọn dẹp các ảnh tạm chưa gắn vào module nào.
 * Mặc định: Mỗi ngày 1 lần vào lúc 02:00 ("0 2 * * *").
 * Có thể tùy chỉnh qua biến môi trường CLEAN_TEMP_IMAGES_CRON.
 */
const CRON_SCHEDULE = process.env.CLEAN_TEMP_IMAGES_CRON || "0 2 * * *";

let task: ScheduledTask | null = null;

export function initCleanTempImagesCron(): ScheduledTask {
  if (task) return task;

  task = cron.schedule(
    CRON_SCHEDULE,
    async () => {
      const startTime = Date.now();
      console.log("⏰ [Cron:CleanTempImages] Bắt đầu quét và xóa ảnh tạm hết hạn...");

      try {
        const imageService = container.resolve(ImageService);
        const deletedCount = await imageService.cleanExpiredTempImages(
          TEMP_IMAGE_TTL_HOURS,
        );
        const duration = ((Date.now() - startTime) / 1000).toFixed(2);

        console.log(
          `✅ [Cron:CleanTempImages] Đã xóa ${deletedCount} ảnh tạm hết hạn (${duration}s).`,
        );
      } catch (error) {
        console.error("❌ [Cron:CleanTempImages] Lỗi khi thực thi:", error);
      }
    },
    {
      name: "clean-temp-images",
      noOverlap: true,
    },
  );

  console.log(
    `🕒 [Cron] Đã đăng ký cronjob CleanTempImages với lịch trình: "${CRON_SCHEDULE}"`,
  );

  return task;
}

export function stopCleanTempImagesCron(): void {
  if (task) {
    task.stop();
    task = null;
    console.log("🛑 [Cron] Đã dừng cronjob CleanTempImages.");
  }
}
