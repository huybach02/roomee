import { Router } from "express";
import { injectable } from "tsyringe";
import { InternalChatController } from "./internalChatController.js";
import {
  chatSendRateLimiter,
  chatTypingRateLimiter,
} from "../../middlewares/rateLimitMiddleware.js";
import { validate } from "../../middlewares/validateMiddleware.js";
import { markReadSchema, reactSchema, sendMessageSchema } from "./chatSchema.js";

/** Chat giữa chủ trọ và nhân sự. Quyền vào từng cuộc trò chuyện do service kiểm tra. */
@injectable()
export class InternalChatRoutes {
  public router: Router;

  constructor(private internalChatController: InternalChatController) {
    this.router = Router();
    this.initializeRoutes();
  }

  private initializeRoutes(): void {
    this.router.get("/", this.internalChatController.getWorkspaces);
    this.router.put(
      "/workspaces/:workspaceId/group",
      this.internalChatController.openGroup,
    );
    this.router.put(
      "/workspaces/:workspaceId/direct/:userId",
      this.internalChatController.openDirect,
    );
    this.router.get(
      "/conversations/:id",
      this.internalChatController.getConversationById,
    );
    this.router.get(
      "/conversations/:id/messages",
      this.internalChatController.getMessages,
    );
    this.router.post(
      "/conversations/:id/messages",
      chatSendRateLimiter,
      validate(sendMessageSchema),
      this.internalChatController.sendMessage,
    );
    this.router.post(
      "/conversations/:id/read",
      validate(markReadSchema),
      this.internalChatController.markRead,
    );
    this.router.get(
      "/conversations/:id/reads",
      this.internalChatController.getReads,
    );
    this.router.post(
      "/conversations/:id/typing",
      chatTypingRateLimiter,
      this.internalChatController.notifyTyping,
    );
    this.router.get(
      "/conversations/:id/pins",
      this.internalChatController.getPins,
    );
    this.router.get(
      "/conversations/:id/mentionables",
      this.internalChatController.getMentionables,
    );
    this.router.post(
      "/conversations/:id/messages/:messageId/recall",
      this.internalChatController.recallMessage,
    );
    this.router
      .route("/conversations/:id/messages/:messageId/pin")
      .all(chatSendRateLimiter)
      .put(this.internalChatController.setPinned)
      .delete(this.internalChatController.setPinned);
    this.router.put(
      "/conversations/:id/messages/:messageId/reaction",
      validate(reactSchema),
      this.internalChatController.react,
    );
    // Chỉ xoá ở phía người gọi.
    this.router.delete(
      "/conversations/:id/messages/:messageId",
      this.internalChatController.hideMessage,
    );
  }
}

export default InternalChatRoutes;
