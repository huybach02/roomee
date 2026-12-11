import { container } from "tsyringe";
import { MailWorker } from "./mail/mailWorker.js";
import { MailQueue } from "./mail/mailQueue.js";
import { PermissionWorker } from "./permission/permissionWorker.js";
import { PermissionQueue } from "./permission/permissionQueue.js";

/**
 * Khởi động toàn bộ Worker xử lý hàng đợi trong hệ thống
 */
export function startQueueWorkers(): void {
  const mailWorker = container.resolve(MailWorker);
  mailWorker.start();
  const permissionWorker = container.resolve(PermissionWorker);
  permissionWorker.start();
  console.log("🚀 All Queue Workers started.");
}

/**
 * Dừng toàn bộ Worker xử lý hàng đợi một cách an toàn
 */
export async function stopQueueWorkers(): Promise<void> {
  const mailWorker = container.resolve(MailWorker);
  await mailWorker.stop();
  const permissionWorker = container.resolve(PermissionWorker);
  await permissionWorker.stop();
  console.log("🛑 All Queue Workers stopped gracefully.");
}

/**
 * Đóng kết nối toàn bộ các Queue
 */
export async function closeAllQueues(): Promise<void> {
  try {
    const mailQueue = container.resolve(MailQueue);
    await mailQueue.close();
    console.log("🛑 All Queues closed.");
  } catch (err) {
    console.warn("[Queue] Error closing MailQueue:", err);
  }
  try {
    const permissionQueue = container.resolve(PermissionQueue);
    await permissionQueue.close();
  } catch (err) {
    console.warn("[Queue] Error closing PermissionQueue:", err);
  }
}
