import { Request, Response, NextFunction } from "express";
import { injectable } from "tsyringe";
import { InternalChatService } from "./internalChatService.js";
import {
  chatConversationParamSchema,
  chatMessageParamSchema,
  internalDirectParamSchema,
  MarkReadDto,
  messageQuerySchema,
  parseInput,
  ReactDto,
  SendMessageDto,
  workspaceParamSchema,
} from "./chatSchema.js";
import { CustomResponse } from "../../utils/customResponse.js";
import { t } from "../../utils/i18n.js";

@injectable()
export class InternalChatController {
  constructor(private internalChatService: InternalChatService) {}

  public getWorkspaces = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const result = await this.internalChatService.getWorkspaces(
        req.user?.sub as string,
      );
      CustomResponse.success(res, result, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public openGroup = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId } = parseInput(workspaceParamSchema, req.params);
      const result = await this.internalChatService.openGroup(
        req.user?.sub as string,
        workspaceId,
      );
      CustomResponse.success(res, result, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public openDirect = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId, userId } = parseInput(internalDirectParamSchema, req.params);
      const result = await this.internalChatService.openDirect(
        req.user?.sub as string,
        workspaceId,
        userId,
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
      const result = await this.internalChatService.getConversation(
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
      const result = await this.internalChatService.getMessages(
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
      const result = await this.internalChatService.sendMessage(
        req.user?.sub as string,
        id,
        req.body as SendMessageDto,
      );
      CustomResponse.success(res, result, t("common.success"));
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
      const result = await this.internalChatService.getReads(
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
      await this.internalChatService.notifyTyping(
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
      await this.internalChatService.markRead(
        req.user?.sub as string,
        id,
        seq,
      );
      CustomResponse.success(res, null, t("common.success"));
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
      const result = await this.internalChatService.getPins(
        req.user?.sub as string,
        id,
      );
      CustomResponse.success(res, result, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public getMentionables = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { id } = parseInput(chatConversationParamSchema, req.params);
      const result = await this.internalChatService.getMentionables(
        req.user?.sub as string,
        id,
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
      const result = await this.internalChatService.recallMessage(
        req.user?.sub as string,
        id,
        messageId,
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
      const result = await this.internalChatService.setPinned(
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
      const result = await this.internalChatService.react(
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
      await this.internalChatService.hideMessage(
        req.user?.sub as string,
        id,
        messageId,
      );
      CustomResponse.success(res, null, t("common.success"));
    } catch (error) {
      next(error);
    }
  };
}
