import { Router } from "express";
import { injectable } from "tsyringe";
import { ConversationController } from "./conversationController.js";
import {
  requirePermission,
  requireWorkspaceOwner,
} from "../../middlewares/permissionMiddleware.js";
import {
  chatSendRateLimiter,
  chatTypingRateLimiter,
} from "../../middlewares/rateLimitMiddleware.js";
import { validate } from "../../middlewares/validateMiddleware.js";
import {
  markReadSchema,
  reactSchema,
  sendWorkspaceMessageSchema,
} from "./chatSchema.js";

@injectable()
export class ConversationRoutes {
  public router: Router;

  constructor(private conversationController: ConversationController) {
    this.router = Router({ mergeParams: true });
    this.initializeRoutes();
  }

  private initializeRoutes(): void {
    this.router.get(
      "/",
      requirePermission("chat.view"),
      this.conversationController.getConversations,
    );
    this.router.get(
      "/:id",
      requirePermission("chat.view"),
      this.conversationController.getConversationById,
    );
    this.router.get(
      "/:id/messages",
      requirePermission("chat.view"),
      this.conversationController.getMessages,
    );
    this.router.get(
      "/:id/mentionables",
      requirePermission("chat.reply"),
      this.conversationController.getMentionables,
    );
    this.router.post(
      "/:id/messages",
      requirePermission("chat.reply"),
      chatSendRateLimiter,
      validate(sendWorkspaceMessageSchema),
      this.conversationController.sendMessage,
    );
    this.router.post(
      "/:id/messages/:messageId/recall",
      requirePermission("chat.reply"),
      this.conversationController.recallMessage,
    );
    this.router.get(
      "/:id/pins",
      requirePermission("chat.view"),
      this.conversationController.getPins,
    );
    this.router
      .route("/:id/messages/:messageId/pin")
      .all(requirePermission("chat.reply"), chatSendRateLimiter)
      .put(this.conversationController.setPinned)
      .delete(this.conversationController.setPinned);
    this.router.put(
      "/:id/messages/:messageId/reaction",
      requirePermission("chat.reply"),
      validate(reactSchema),
      this.conversationController.react,
    );
    // Chỉ xoá ở phía người gọi.
    this.router.delete(
      "/:id/messages/:messageId",
      requirePermission("chat.view"),
      this.conversationController.hideMessage,
    );
    this.router.post(
      "/:id/join",
      requirePermission("chat.reply"),
      this.conversationController.join,
    );
    this.router.post(
      "/:id/leave",
      requirePermission("chat.view"),
      this.conversationController.leave,
    );
    this.router.post(
      "/:id/read",
      requirePermission("chat.view"),
      validate(markReadSchema),
      this.conversationController.markRead,
    );
    this.router.get(
      "/:id/reads",
      requirePermission("chat.view"),
      this.conversationController.getReads,
    );
    this.router.post(
      "/:id/typing",
      requirePermission("chat.reply"),
      chatTypingRateLimiter,
      this.conversationController.notifyTyping,
    );
    this.router
      .route("/:id/pin")
      .all(requirePermission("chat.view"))
      .put(this.conversationController.setConversationPinned)
      .delete(this.conversationController.setConversationPinned);
    this.router.delete(
      "/:id/members/:userId",
      requireWorkspaceOwner(),
      this.conversationController.removeMember,
    );
  }
}

export default ConversationRoutes;
