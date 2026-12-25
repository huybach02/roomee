import { injectable } from "tsyringe";
import { EntityManager, Repository } from "typeorm";
import { Conversation } from "../entities/conversation.js";
import { Message } from "../entities/message.js";
import { MessageReaction } from "../entities/messageReaction.js";
import { Workspace } from "../entities/workspace.js";
import { AppDataSource } from "../config/data-source.js";

export interface MessageReactionRow {
  messageId: string;
  emoji: string;
  userId: string;
  name: string | null;
  isOwner: boolean;
  isTenant: boolean;
}

@injectable()
export class MessageReactionRepository extends Repository<MessageReaction> {
  constructor() {
    super(MessageReaction, AppDataSource.manager);
  }

  /** Đặt reaction của `userId`, thay cái đang có; `emoji` null là bỏ. */
  public async setReaction(
    manager: EntityManager,
    messageId: string,
    userId: string,
    emoji: string | null,
  ): Promise<void> {
    if (emoji === null) {
      await manager.delete(MessageReaction, { messageId, userId });
      return;
    }
    await manager
      .createQueryBuilder()
      .insert()
      .into(MessageReaction)
      .values({
        messageId,
        userId,
        emoji,
        createdBy: userId,
        updatedBy: userId,
      })
      .orUpdate(["emoji", "updatedBy"], ["messageId", "userId"])
      .execute();
  }

  /** Người thả trước đứng trước. Kèm cả workspace và tài khoản đã xoá mềm để vẫn hiện đúng tên. */
  public async findByMessages(
    messageIds: string[],
  ): Promise<MessageReactionRow[]> {
    if (messageIds.length === 0) return [];

    return this.createQueryBuilder("reaction")
      .withDeleted()
      .innerJoin(Message, "message", "message.id = reaction.messageId")
      .innerJoin(
        Conversation,
        "conversation",
        "conversation.id = message.conversationId",
      )
      .innerJoin(
        Workspace,
        "workspace",
        "workspace.id = conversation.workspaceId",
      )
      .innerJoin("reaction.user", "user")
      .select("reaction.messageId", "messageId")
      .addSelect("reaction.emoji", "emoji")
      .addSelect("reaction.userId", "userId")
      .addSelect("user.fullName", "name")
      .addSelect("workspace.userId = reaction.userId", "isOwner")
      .addSelect(
        "COALESCE(conversation.tenantId = reaction.userId, false)",
        "isTenant",
      )
      .where("reaction.messageId IN (:...messageIds)", { messageIds })
      .orderBy("reaction.createdAt", "ASC")
      .getRawMany<MessageReactionRow>();
  }
}
