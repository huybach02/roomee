import { singleton } from "tsyringe";
import { Job } from "bullmq";
import { BaseWorker } from "../baseWorker.js";
import { ImageService } from "../../services/imageService.js";
import {
  IMAGE_CLEANUP_QUEUE_NAME,
  ImageCleanupJobPayload,
} from "./imageCleanupQueue.js";

// singleton: stopQueueWorkers() resolve lại phải ra đúng instance đã start.
@singleton()
export class ImageCleanupWorker extends BaseWorker<
  ImageCleanupJobPayload,
  void
> {
  constructor(private imageService: ImageService) {
    super(IMAGE_CLEANUP_QUEUE_NAME, 5);
  }

  protected async handleJob(job: Job<ImageCleanupJobPayload>): Promise<void> {
    await this.imageService.deleteTempImages(job.data.imageIds);
  }
}
