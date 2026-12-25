import { Request, Response, NextFunction } from "express";
import { injectable } from "tsyringe";
import { ChatService } from "./chatService.js";
import {
  conversationMemberParamSchema,
  MarkReadDto,
  messageQuerySchema,
  parseInput,
  ReactDto,
  SendWorkspaceMessageDto,
  workspaceConversationParamSchema,
  workspaceConversationQuerySchema,
  workspaceMessageParamSchema,
  workspaceParamSchema,
} from "./chatSchema.js";
import { CustomResponse } from "../../utils/customResponse.js";
import { t } from "../../utils/i18n.js";

@injectable()
export class ConversationController {
  constructor(private chatService: ChatService) {}

  public getConversations = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId } = parseInput(workspaceParamSchema, req.params);
      const query = parseInput(workspaceConversationQuerySchema, req.query);
      const result = await this.chatService.getWorkspaceConversations(
        workspaceId,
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
      const { workspaceId, id } = parseInput(
        workspaceConversationParamSchema,
        req.params,
      );
      const result = await this.chatService.getWorkspaceConversation(
        workspaceId,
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
      const { workspaceId, id } = parseInput(
        workspaceConversationParamSchema,
        req.params,
      );
      const query = parseInput(messageQuerySchema, req.query);
      const result = await this.chatService.getWorkspaceMessages(
        workspaceId,
        req.user?.sub as string,
        id,
        query,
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
      const { workspaceId, id } = parseInput(
        workspaceConversationParamSchema,
        req.params,
      );
      const result = await this.chatService.getMentionables(
        workspaceId,
        req.user?.sub as string,
        id,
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
      const { workspaceId, id } = parseInput(
        workspaceConversationParamSchema,
        req.params,
      );
      const result = await this.chatService.sendWorkspaceMessage(
        workspaceId,
        req.user?.sub as string,
        id,
        req.body as SendWorkspaceMessageDto,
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
      const { workspaceId, id, messageId } = parseInput(
        workspaceMessageParamSchema,
        req.params,
      );
      const result = await this.chatService.recallWorkspaceMessage(
        workspaceId,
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
      const { workspaceId, id } = parseInput(
        workspaceConversationParamSchema,
        req.params,
      );
      const result = await this.chatService.getWorkspacePins(
        workspaceId,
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
      const { workspaceId, id, messageId } = parseInput(
        workspaceMessageParamSchema,
        req.params,
      );
      const result = await this.chatService.pinAsWorkspace(
        workspaceId,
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
      const { workspaceId, id, messageId } = parseInput(
        workspaceMessageParamSchema,
        req.params,
      );
      const result = await this.chatService.reactAsWorkspace(
        workspaceId,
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
      const { workspaceId, id, messageId } = parseInput(
        workspaceMessageParamSchema,
        req.params,
      );
      await this.chatService.hideWorkspaceMessage(
        workspaceId,
        req.user?.sub as string,
        id,
        messageId,
      );
      CustomResponse.success(res, null, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public join = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId, id } = parseInput(
        workspaceConversationParamSchema,
        req.params,
      );
      const result = await this.chatService.join(
        workspaceId,
        req.user?.sub as string,
        id,
      );
      CustomResponse.success(res, result, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public leave = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId, id } = parseInput(
        workspaceConversationParamSchema,
        req.params,
      );
      await this.chatService.leave(
        workspaceId,
        req.user?.sub as string,
        id,
      );
      CustomResponse.success(res, null, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public removeMember = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId, id, userId } = parseInput(
        conversationMemberParamSchema,
        req.params,
      );
      const result = await this.chatService.removeMember(
        workspaceId,
        req.user?.sub as string,
        id,
        userId,
      );
      CustomResponse.success(res, result, t("common.success"));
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
      const { workspaceId, id } = parseInput(
        workspaceConversationParamSchema,
        req.params,
      );
      await this.chatService.pinWorkspaceConversation(
        workspaceId,
        req.user?.sub as string,
        id,
        req.method === "PUT",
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
      const { workspaceId, id } = parseInput(
        workspaceConversationParamSchema,
        req.params,
      );
      const result = await this.chatService.getWorkspaceReads(
        workspaceId,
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
      const { workspaceId, id } = parseInput(
        workspaceConversationParamSchema,
        req.params,
      );
      await this.chatService.notifyWorkspaceTyping(
        workspaceId,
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
      const { workspaceId, id } = parseInput(
        workspaceConversationParamSchema,
        req.params,
      );
      const { seq } = req.body as MarkReadDto;
      await this.chatService.markWorkspaceRead(
        workspaceId,
        req.user?.sub as string,
        id,
        seq,
      );
      CustomResponse.success(res, null, t("common.success"));
    } catch (error) {
      next(error);
    }
  };
}
