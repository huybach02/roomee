import { injectable } from "tsyringe";
import { BaseQueue } from "../baseQueue.js";
import {
  SendOtpEmailParams,
  SendStaffCredentialsEmailParams,
} from "../../modules/mail/mailTypes.js";

export const MAIL_QUEUE_NAME = "mail-queue";

export enum MailJobName {
  SEND_OTP = "send-otp",
  SEND_STAFF_CREDENTIALS = "send-staff-credentials",
}

export type MailJobPayload =
  | SendOtpEmailParams
  | SendStaffCredentialsEmailParams;

@injectable()
export class MailQueue extends BaseQueue<MailJobPayload> {
  constructor() {
    super(MAIL_QUEUE_NAME);
  }

  /**
   * Đẩy job gửi mã OTP vào hàng đợi xử lý nền
   */
  public async addSendOtpJob(params: SendOtpEmailParams): Promise<void> {
    await this.addJob(MailJobName.SEND_OTP, params);
  }

  /**
   * Đẩy job gửi thông tin tài khoản nhân sự vào hàng đợi xử lý nền.
   * Xóa job ngay khi hoàn tất để mật khẩu tạm không lưu lâu trong Redis.
   */
  public async addSendStaffCredentialsJob(
    params: SendStaffCredentialsEmailParams,
  ): Promise<void> {
    await this.addJob(MailJobName.SEND_STAFF_CREDENTIALS, params, {
      removeOnComplete: true,
    });
  }
}
