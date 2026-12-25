import { Request, Response, NextFunction } from "express";
import { injectable } from "tsyringe";
import { ChatService } from "./chatService.js";
import { InternalChatService } from "./internalChatService.js";
import {
  chatConversationParamSchema,
  chatListingParamSchema,
  chatMessageParamSchema,
  MarkReadDto,
  messageQuerySchema,
  parseInput,
  ReactDto,
  SendMessageDto,
  SendTenantMessageDto,
  tenantConversationQuerySchema,
} from "./chatSchema.js";
import { CustomResponse } from "../../utils/customResponse.js";
import { t } from "../../utils/i18n.js";

@injectable()
export class ChatController {
  constructor(
    private chatService: ChatService,
    private internalChatService: InternalChatService,
  ) {}

  /** `count` là tổng, đã gồm `internalCount`. */
  public getBadge = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const userId = req.user?.sub as string;
      const [tenantCount, internalCount] = await Promise.all([
        this.chatService.getBadge(userId, req.user?.role ?? ""),
        this.internalChatService.countUnreadConversations(userId),
      ]);
      CustomResponse.success(
        res,
        { count: tenantCount + internalCount, internalCount },
        t("common.success"),
      );
    } catch (error) {
      next(error);
    }
  };

  public getWorkspaceSummaries = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const result = await this.chatService.getWorkspaceSummaries(
        req.user?.sub as string,
      );
      CustomResponse.success(res, result, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public getConversations = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const query = parseInput(tenantConversationQuerySchema, req.query);
      const result = await this.chatService.getTenantConversations(
        req.user?.sub as string,
        query,
      );
      CustomResponse.success(res, result, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public getConversationById = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { id } = parseInput(chatConversationParamSchema, req.params);
      const result = await this.chatService.getTenantConversation(
        req.user?.sub as string,
        id,
      );
      CustomResponse.success(res, result, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public getMessages = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { id } = parseInput(chatConversationParamSchema, req.params);
      const query = parseInput(messageQuerySchema, req.query);
      const result = await this.chatService.getTenantMessages(
        req.user?.sub as string,
        id,
        query,
      );
      CustomResponse.success(res, result, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public sendMessage = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { id } = parseInput(chatConversationParamSchema, req.params);
      const result = await this.chatService.sendTenantMessage(
        req.user?.sub as string,
        id,
        req.body as SendTenantMessageDto,
      );
      CustomResponse.success(res, result, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public recallMessage = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { id, messageId } = parseInput(chatMessageParamSchema, req.params);
      const result = await this.chatService.recallTenantMessage(
        req.user?.sub as string,
        id,
        messageId,
      );
      CustomResponse.success(res, result, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public getPins = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { id } = parseInput(chatConversationParamSchema, req.params);
      const result = await this.chatService.getTenantPins(
        req.user?.sub as string,
        id,
      );
      CustomResponse.success(res, result, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  /** PUT là ghim, DELETE là bỏ ghim. */
  public setPinned = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { id, messageId } = parseInput(chatMessageParamSchema, req.params);
      const result = await this.chatService.pinAsTenant(
        req.user?.sub as string,
        id,
        messageId,
        req.method === "PUT",
      );
      CustomResponse.success(res, result, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public react = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { id, messageId } = parseInput(chatMessageParamSchema, req.params);
      const result = await this.chatService.reactAsTenant(
        req.user?.sub as string,
        id,
        messageId,
        req.body as ReactDto,
      );
      CustomResponse.success(res, result, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public hideMessage = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { id, messageId } = parseInput(chatMessageParamSchema, req.params);
      await this.chatService.hideTenantMessage(
        req.user?.sub as string,
        id,
        messageId,
      );
      CustomResponse.success(res, null, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public getReads = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { id } = parseInput(chatConversationParamSchema, req.params);
      const result = await this.chatService.getTenantReads(
        req.user?.sub as string,
        id,
      );
      CustomResponse.success(res, result, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public notifyTyping = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { id } = parseInput(chatConversationParamSchema, req.params);
      await this.chatService.notifyTenantTyping(
        req.user?.sub as string,
        id,
      );
      CustomResponse.success(res, null, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public markRead = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { id } = parseInput(chatConversationParamSchema, req.params);
      const { seq } = req.body as MarkReadDto;
      await this.chatService.markTenantRead(
        req.user?.sub as string,
        id,
        seq,
      );
      CustomResponse.success(res, null, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  /** PUT là ghim, DELETE là bỏ ghim; chỉ ở phía người gọi. */
  public setConversationPinned = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { id } = parseInput(chatConversationParamSchema, req.params);
      await this.chatService.pinTenantConversation(
        req.user?.sub as string,
        id,
        req.method === "PUT",
      );
      CustomResponse.success(res, null, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public getListingContext = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { listingId } = parseInput(chatListingParamSchema, req.params);
      const result = await this.chatService.getListingChatContext(
        req.user?.sub as string,
        req.user?.role ?? "",
        listingId,
      );
      CustomResponse.success(res, result, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public sendFromListing = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { listingId } = parseInput(chatListingParamSchema, req.params);
      const result = await this.chatService.sendFromListing(
        req.user?.sub as string,
        req.user?.role ?? "",
        listingId,
        req.body as SendMessageDto,
      );
      CustomResponse.success(res, result, t("common.success"));
    } catch (error) {
      next(error);
    }
  };
}
