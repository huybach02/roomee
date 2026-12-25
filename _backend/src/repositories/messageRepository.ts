import { injectable } from "tsyringe";
import { EntityManager, Repository } from "typeorm";
import { ConversationRead } from "../entities/conversationRead.js";
import { MessageHide } from "../entities/messageHide.js";
import { MessageMention } from "../entities/messageMention.js";
import { MessageReaction } from "../entities/messageReaction.js";
import { ListingCardPayload, Message } from "../entities/message.js";
import { AppDataSource } from "../config/data-source.js";
import {
  CHAT_RECALL_WINDOW_MINUTES,
  MessageType,
  MessageVisibility,
  UNREAD_MESSAGE_TYPES,
} from "../utils/constanst.js";

@injectable()
export class MessageRepository extends Repository<Message> {
  constructor() {
    super(Message, AppDataSource.manager);
  }

  /** Tin mới nhất trước, bỏ các tin `viewerId` đã xoá; `before` là `seq` nhỏ nhất đang có ở trang trước. */
  public async findPage(
    conversationId: string,
    options: {
      before?: string;
      limit: number;
      publicOnly: boolean;
      viewerId: string;
    },
  ): Promise<Message[]> {
    const qb = this.createQueryBuilder("message")
      .leftJoin(
        MessageHide,
        "hide",
        "hide.messageId = message.id AND hide.userId = :viewerId",
        { viewerId: options.viewerId },
      )
      .where("message.conversationId = :conversationId", { conversationId })
      .andWhere("hide.messageId IS NULL")
      .orderBy("message.seq", "DESC")
      .limit(options.limit);

    if (options.before) {
      qb.andWhere("message.seq < :before", { before: options.before });
    }
    if (options.publicOnly) {
      qb.andWhere("message.visibility = :visibility", {
        visibility: MessageVisibility.ALL,
      });
    }

    return qb.getMany();
  }

  public async findByClientId(
    manager: EntityManager,
    conversationId: string,
    clientId: string,
  ): Promise<Message | null> {
    return manager
      .createQueryBuilder(Message, "message")
      .where("message.conversationId = :conversationId", { conversationId })
      .andWhere("message.clientId = :clientId", { clientId })
      .getOne();
  }

  /** Tin `id` có trả lời, thả reaction hoặc ghim được không. Tin công khai phải truyền `publicOnly`, nếu không nội dung nội bộ sẽ lộ qua phần trích. */
  public async isReplyable(
    manager: EntityManager,
    conversationId: string,
    id: string,
    publicOnly: boolean,
  ): Promise<boolean> {
    const qb = manager
      .createQueryBuilder(Message, "message")
      .where("message.id = :id", { id })
      .andWhere("message.conversationId = :conversationId", { conversationId })
      .andWhere("message.type != :system", { system: MessageType.SYSTEM })
      .andWhere("message.recalledAt IS NULL");

    if (publicOnly) {
      qb.andWhere("message.visibility = :visibility", {
        visibility: MessageVisibility.ALL,
      });
    }

    return qb.getExists();
  }

  /**
   * Xoá hẳn nội dung và đánh dấu đã thu hồi; false nếu đã quá hạn.
   * So giờ ở DB vì `createdAt` cũng do DB ghi.
   */
  public async recall(manager: EntityManager, id: string): Promise<boolean> {
    const result = await manager
      .createQueryBuilder()
      .update(Message)
      .set({
        recalledAt: () => "NOW()",
        content: null,
        replyToId: null,
        pinnedAt: null,
      })
      .where("id = :id", { id })
      .andWhere(
        `"createdAt" > NOW() - INTERVAL '${CHAT_RECALL_WINDOW_MINUTES} minutes'`,
      )
      .execute();
    if (result.affected !== 1) return false;

    await manager.delete(MessageMention, { messageId: id });
    await manager.delete(MessageReaction, { messageId: id });
    return true;
  }

  /** Tin ghim sau đứng trước, bỏ các tin `viewerId` đã xoá. */
  public async findPinned(
    conversationId: string,
    options: { publicOnly: boolean; viewerId: string },
  ): Promise<Message[]> {
    const qb = this.createQueryBuilder("message")
      .leftJoin(
        MessageHide,
        "hide",
        "hide.messageId = message.id AND hide.userId = :viewerId",
        { viewerId: options.viewerId },
      )
      .where("message.conversationId = :conversationId", { conversationId })
      .andWhere("message.pinnedAt IS NOT NULL")
      .andWhere("hide.messageId IS NULL")
      .orderBy("message.pinnedAt", "DESC");

    if (options.publicOnly) {
      qb.andWhere("message.visibility = :visibility", {
        visibility: MessageVisibility.ALL,
      });
    }

    return qb.getMany();
  }

  public async countPinned(
    manager: EntityManager,
    conversationId: string,
    visibility: MessageVisibility,
  ): Promise<number> {
    return manager
      .createQueryBuilder(Message, "message")
      .where("message.conversationId = :conversationId", { conversationId })
      .andWhere("message.pinnedAt IS NOT NULL")
      .andWhere("message.visibility = :visibility", { visibility })
      .getCount();
  }

  /** Tin gần nhất do người dùng gửi mà người thuê thấy được, không tính tin đã thu hồi. */
  public async findLastPublicByUser(
    manager: EntityManager,
    conversationId: string,
  ): Promise<Message | null> {
    return manager
      .createQueryBuilder(Message, "message")
      .where("message.conversationId = :conversationId", { conversationId })
      .andWhere("message.type != :system", { system: MessageType.SYSTEM })
      .andWhere("message.visibility = :visibility", {
        visibility: MessageVisibility.ALL,
      })
      .andWhere("message.recalledAt IS NULL")
      .orderBy("message.seq", "DESC")
      .limit(1)
      .getOne();
  }

  /** Xoá tin ở phía `userId`; gọi lại nhiều lần cũng không lỗi. */
  public async hide(id: string, userId: string): Promise<void> {
    await this.manager
      .createQueryBuilder()
      .insert()
      .into(MessageHide)
      .values({ messageId: id, userId, createdBy: userId, updatedBy: userId })
      .orIgnore()
      .execute();
  }

  /** Các tin (trong `ids`) mà `userId` đã xoá ở phía mình. */
  public async findHiddenIds(
    ids: string[],
    userId: string,
  ): Promise<Set<string>> {
    if (ids.length === 0) return new Set();

    const hides = await this.manager
      .createQueryBuilder(MessageHide, "hide")
      .where("hide.messageId IN (:...ids)", { ids })
      .andWhere("hide.userId = :userId", { userId })
      .getMany();
    return new Set(hides.map((hide) => hide.messageId));
  }

  /** Cuộc trò chuyện chứa tin người thuê đã gửi với `clientId`. */
  public async findConversationIdByClientId(
    tenantId: string,
    clientId: string,
  ): Promise<string | null> {
    const message = await this.createQueryBuilder("message")
      .innerJoin("message.conversation", "conversation")
      .where("conversation.tenantId = :tenantId", { tenantId })
      .andWhere("message.clientId = :clientId", { clientId })
      .getOne();
    return message?.conversationId ?? null;
  }

  /**
   * Mọi tin được tạo trong cùng lần gửi với tin `id`, theo thứ tự gửi.
   * Các tin trong một transaction có `createdAt` trùng nhau; so ở DB để không mất phần micro giây.
   */
  public async findSentTogether(
    manager: EntityManager,
    conversationId: string,
    id: string,
    publicOnly: boolean,
  ): Promise<Message[]> {
    const qb = manager
      .createQueryBuilder(Message, "message")
      .innerJoin(
        Message,
        "origin",
        "origin.id = :id AND origin.createdAt = message.createdAt",
        { id },
      )
      .where("message.conversationId = :conversationId", { conversationId })
      .orderBy("message.seq", "ASC");

    if (publicOnly) {
      qb.andWhere("message.visibility = :visibility", {
        visibility: MessageVisibility.ALL,
      });
    }

    return qb.getMany();
  }

  public async findByIds(ids: string[]): Promise<Message[]> {
    if (ids.length === 0) return [];

    return this.createQueryBuilder("message")
      .where("message.id IN (:...ids)", { ids })
      .getMany();
  }

  /** Kèm người gửi, người thuê (nếu có) và khu trọ, kể cả khi đã xoá mềm. */
  public async findForPush(id: string): Promise<Message | null> {
    return this.createQueryBuilder("message")
      .withDeleted()
      .innerJoinAndSelect("message.conversation", "conversation")
      .innerJoinAndSelect("conversation.workspace", "workspace")
      .leftJoinAndSelect("conversation.tenant", "tenant")
      .leftJoinAndSelect("message.sender", "sender")
      .where("message.id = :id", { id })
      .getOne();
  }

  /** Tin đăng của thẻ gần nhất trong cuộc trò chuyện. */
  public async findLatestListingId(
    conversationId: string,
    manager: EntityManager = this.manager,
  ): Promise<string | null> {
    const message = await manager
      .createQueryBuilder(Message, "message")
      .where("message.conversationId = :conversationId", { conversationId })
      .andWhere("message.type = :type", { type: MessageType.LISTING })
      .orderBy("message.seq", "DESC")
      .limit(1)
      .getOne();

    return (message?.payload as ListingCardPayload | undefined)?.listingId ?? null;
  }

  /**
   * conversationId → số tin văn bản và tin ảnh `userId` chưa đọc (đã đọc hết thì không có trong map).
   * Có `since` thì bỏ qua các tin cũ hơn.
   */
  public async countUnread(
    conversationIds: string[],
    userId: string,
    publicOnly: boolean,
    since?: Date,
  ): Promise<Map<string, number>> {
    if (conversationIds.length === 0) return new Map();

    const qb = this.createQueryBuilder("message")
      .leftJoin(
        ConversationRead,
        "read",
        "read.conversationId = message.conversationId AND read.userId = :userId",
        { userId },
      )
      .select("message.conversationId", "conversationId")
      .addSelect("COUNT(*)::int", "count")
      .where("message.conversationId IN (:...conversationIds)", {
        conversationIds,
      })
      .andWhere("message.type IN (:...types)", { types: UNREAD_MESSAGE_TYPES })
      .andWhere("message.recalledAt IS NULL")
      .andWhere("message.seq > COALESCE(read.lastReadSeq, 0)")
      .groupBy("message.conversationId");

    if (publicOnly) {
      qb.andWhere("message.visibility = :visibility", {
        visibility: MessageVisibility.ALL,
      });
    }

    if (since) qb.andWhere("message.createdAt >= :since", { since });

    const rows = await qb.getRawMany<{
      conversationId: string;
      count: number;
    }>();
    return new Map(rows.map((row) => [row.conversationId, row.count]));
  }
}
