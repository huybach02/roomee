import { injectable } from "tsyringe";
import { Job } from "bullmq";
import { BaseWorker } from "../baseWorker.js";
import { MAIL_QUEUE_NAME, MailJobName, MailJobPayload } from "./mailQueue.js";
import { MailService } from "../../modules/mail/mailService.js";
import {
  SendOtpEmailParams,
  SendStaffCredentialsEmailParams,
} from "../../modules/mail/mailTypes.js";

@injectable()
export class MailWorker extends BaseWorker<
  MailJobPayload,
  { success: boolean }
> {
  constructor(private mailService: MailService) {
    super(MAIL_QUEUE_NAME, 5);
  }

  /**
   * Xử lý từng job gửi email trong hàng đợi
   */
  protected async handleJob(
    job: Job<MailJobPayload>,
  ): Promise<{ success: boolean }> {
    if (job.name === MailJobName.SEND_OTP) {
      const data = job.data as SendOtpEmailParams;
      const success = await this.mailService.sendOtpEmail(data);
      if (!success) {
        throw new Error(`Failed to send OTP email to ${data.to}`);
      }
      return { success: true };
    }

    if (job.name === MailJobName.SEND_STAFF_CREDENTIALS) {
      const data = job.data as SendStaffCredentialsEmailParams;
      const success = await this.mailService.sendStaffCredentialsEmail(data);
      if (!success) {
        throw new Error(`Failed to send staff credentials to ${data.to}`);
      }
      return { success: true };
    }

    return { success: false };
  }
}
