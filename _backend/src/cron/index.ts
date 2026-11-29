import {
  initCleanExpiredRedisCron,
  stopCleanExpiredRedisCron,
} from "./cleanExpiredRedisCron.js";
import {
  initCleanTempImagesCron,
  stopCleanTempImagesCron,
} from "./cleanTempImagesCron.js";

/**
 * Khởi động toàn bộ các cronjob của hệ thống
 */
export function startCronJobs(): void {
  initCleanExpiredRedisCron();
  initCleanTempImagesCron();
}

/**
 * Dừng toàn bộ các cronjob khi server tắt
 */
export function stopCronJobs(): void {
  stopCleanExpiredRedisCron();
  stopCleanTempImagesCron();
}
