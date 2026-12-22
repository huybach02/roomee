import { singleton } from "tsyringe";
import { BaseQueue } from "../baseQueue.js";

export const CHAT_QUEUE_NAME = "chat-queue";

export enum ChatJobName {
  PUSH = "push",
}

export interface ChatPushJobPayload {
  messageId: string;
}

@singleton()
export class ChatQueue extends BaseQueue<ChatPushJobPayload> {
  constructor() {
    super(CHAT_QUEUE_NAME);
  }

  public async addPushJob(payload: ChatPushJobPayload): Promise<void> {
    await this.addJob(ChatJobName.PUSH, payload, {
      jobId: `chat-push-${payload.messageId}`,
    });
  }
}
