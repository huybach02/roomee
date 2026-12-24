import { singleton } from "tsyringe";
import { BaseQueue } from "../baseQueue.js";

export const IMAGE_CLEANUP_QUEUE_NAME = "image-cleanup-queue";

export interface ImageCleanupJobPayload {
  imageIds: string[];
}

/** Xoá file của các ảnh tạm không còn dùng; lỗi thì tự thử lại, hết lượt thì cron dọn ảnh tạm xoá tiếp. */
@singleton()
export class ImageCleanupQueue extends BaseQueue<ImageCleanupJobPayload> {
  constructor() {
    super(IMAGE_CLEANUP_QUEUE_NAME);
  }

  public async addCleanupJob(imageIds: string[]): Promise<void> {
    await this.addJob("cleanup", { imageIds });
  }
}
