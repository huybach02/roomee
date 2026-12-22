import { injectable } from "tsyringe";
import { Repository } from "typeorm";
import { Conversation } from "../entities/conversation.js";
import { MessageMention } from "../entities/messageMention.js";
import { Workspace } from "../entities/workspace.js";
import { AppDataSource } from "../config/data-source.js";

export interface MessageMentionRow {
  messageId: string;
  userId: string;
  name: string | null;
  isOwner: boolean;
}

@injectable()
export class MessageMentionRepository extends Repository<MessageMention> {
  constructor() {
    super(MessageMention, AppDataSource.manager);
  }

  /** Kèm cả workspace đã xoá mềm để tin cũ vẫn hiện đúng người được nhắc. */
  public async findByMessages(
    messageIds: string[],
  ): Promise<MessageMentionRow[]> {
    if (messageIds.length === 0) return [];

    return this.createQueryBuilder("mention")
      .withDeleted()
      .innerJoin(
        Conversation,
        "conversation",
        "conversation.id = mention.conversationId",
      )
      .innerJoin(
        Workspace,
        "workspace",
        "workspace.id = conversation.workspaceId",
      )
      .innerJoin("mention.user", "user")
      .select("mention.messageId", "messageId")
      .addSelect("mention.userId", "userId")
      .addSelect("user.fullName", "name")
      .addSelect("workspace.userId = mention.userId", "isOwner")
      .where("mention.messageId IN (:...messageIds)", { messageIds })
      .getRawMany<MessageMentionRow>();
  }
}
