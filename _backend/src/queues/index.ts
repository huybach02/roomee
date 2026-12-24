import { container } from "tsyringe";
import { MailWorker } from "./mail/mailWorker.js";
import { MailQueue } from "./mail/mailQueue.js";
import { PermissionWorker } from "./permission/permissionWorker.js";
import { PermissionQueue } from "./permission/permissionQueue.js";
import { NotificationWorker } from "./notification/notificationWorker.js";
import { NotificationQueue } from "./notification/notificationQueue.js";
import { ChatWorker } from "./chat/chatWorker.js";
import { ChatQueue } from "./chat/chatQueue.js";
import { ImageCleanupWorker } from "./image/imageCleanupWorker.js";
import { ImageCleanupQueue } from "./image/imageCleanupQueue.js";

/**
 * Khởi động toàn bộ Worker xử lý hàng đợi trong hệ thống
 */
export function startQueueWorkers(): void {
  const mailWorker = container.resolve(MailWorker);
  mailWorker.start();
  const permissionWorker = container.resolve(PermissionWorker);
  permissionWorker.start();
  const notificationWorker = container.resolve(NotificationWorker);
  notificationWorker.start();
  const chatWorker = container.resolve(ChatWorker);
  chatWorker.start();
  const imageCleanupWorker = container.resolve(ImageCleanupWorker);
  imageCleanupWorker.start();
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
  const notificationWorker = container.resolve(NotificationWorker);
  await notificationWorker.stop();
  const chatWorker = container.resolve(ChatWorker);
  await chatWorker.stop();
  const imageCleanupWorker = container.resolve(ImageCleanupWorker);
  await imageCleanupWorker.stop();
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
  try {
    const notificationQueue = container.resolve(NotificationQueue);
    await notificationQueue.close();
  } catch (err) {
    console.warn("[Queue] Error closing NotificationQueue:", err);
  }
  try {
    const chatQueue = container.resolve(ChatQueue);
    await chatQueue.close();
  } catch (err) {
    console.warn("[Queue] Error closing ChatQueue:", err);
  }
  try {
    const imageCleanupQueue = container.resolve(ImageCleanupQueue);
    await imageCleanupQueue.close();
  } catch (err) {
    console.warn("[Queue] Error closing ImageCleanupQueue:", err);
  }
}
