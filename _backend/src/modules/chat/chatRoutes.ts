import { Router } from "express";
import { injectable } from "tsyringe";
import { ChatController } from "./chatController.js";
import InternalChatRoutes from "./internalChatRoutes.js";
import { authMiddleware } from "../../middlewares/authMiddleware.js";
import {
  chatSendRateLimiter,
  chatTypingRateLimiter,
} from "../../middlewares/rateLimitMiddleware.js";
import { validate } from "../../middlewares/validateMiddleware.js";
import {
  markReadSchema,
  reactSchema,
  sendMessageSchema,
  sendTenantMessageSchema,
} from "./chatSchema.js";

@injectable()
export class ChatRoutes {
  public router: Router;

  constructor(
    private chatController: ChatController,
    private internalChatRoutes: InternalChatRoutes,
  ) {
    this.router = Router();
    this.initializeRoutes();
  }

  private initializeRoutes(): void {
    this.router.use(authMiddleware);

    this.router.use("/internal", this.internalChatRoutes.router);
    this.router.get("/badge", this.chatController.getBadge);
    this.router.get("/workspaces", this.chatController.getWorkspaceSummaries);
    this.router.get(
      "/listings/:listingId/conversation",
      this.chatController.getListingContext,
    );
    this.router.post(
      "/listings/:listingId/messages",
      chatSendRateLimiter,
      validate(sendMessageSchema),
      this.chatController.sendFromListing,
    );
    this.router.get("/conversations", this.chatController.getConversations);
    this.router.get(
      "/conversations/:id",
      this.chatController.getConversationById,
    );
    this.router.get(
      "/conversations/:id/messages",
      this.chatController.getMessages,
    );
    this.router.post(
      "/conversations/:id/messages",
      chatSendRateLimiter,
      validate(sendTenantMessageSchema),
      this.chatController.sendMessage,
    );
    this.router.post(
      "/conversations/:id/messages/:messageId/recall",
      this.chatController.recallMessage,
    );
    this.router.get(
      "/conversations/:id/pins",
      this.chatController.getPins,
    );
    this.router
      .route("/conversations/:id/messages/:messageId/pin")
      .all(chatSendRateLimiter)
      .put(this.chatController.setPinned)
      .delete(this.chatController.setPinned);
    this.router.put(
      "/conversations/:id/messages/:messageId/reaction",
      validate(reactSchema),
      this.chatController.react,
    );
    // Chỉ xoá ở phía người gọi.
    this.router.delete(
      "/conversations/:id/messages/:messageId",
      this.chatController.hideMessage,
    );
    this.router.post(
      "/conversations/:id/read",
      validate(markReadSchema),
      this.chatController.markRead,
    );
    this.router.get("/conversations/:id/reads", this.chatController.getReads);
    this.router.post(
      "/conversations/:id/typing",
      chatTypingRateLimiter,
      this.chatController.notifyTyping,
    );
    this.router
      .route("/conversations/:id/pin")
      .put(this.chatController.setConversationPinned)
      .delete(this.chatController.setConversationPinned);
  }
}

export default ChatRoutes;
