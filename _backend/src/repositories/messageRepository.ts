import { injectable } from "tsyringe";
import { EntityManager, Repository } from "typeorm";
import { ConversationRead } from "../entities/conversationRead.js";
import { ListingCardPayload, Message } from "../entities/message.js";
import { AppDataSource } from "../config/data-source.js";
import {
  MessageType,
  MessageVisibility,
  UNREAD_MESSAGE_TYPES,
} from "../utils/constanst.js";

@injectable()
export class MessageRepository extends Repository<Message> {
  constructor() {
    super(Message, AppDataSource.manager);
  }

  /** Tin mới nhất trước; `before` là `seq` nhỏ nhất đang có ở trang trước. */
  public async findPage(
    conversationId: string,
    options: { before?: string; limit: number; publicOnly: boolean },
  ): Promise<Message[]> {
    const qb = this.createQueryBuilder("message")
      .where("message.conversationId = :conversationId", { conversationId })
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

  /** Tin `id` có trả lời được không. Tin công khai phải truyền `publicOnly`, nếu không nội dung nội bộ sẽ lộ qua phần trích. */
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
      .andWhere("message.type != :system", { system: MessageType.SYSTEM });

    if (publicOnly) {
      qb.andWhere("message.visibility = :visibility", {
        visibility: MessageVisibility.ALL,
      });
    }

    return qb.getExists();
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

  /** Kèm người gửi, người thuê và khu trọ, kể cả khi đã xoá mềm. */
  public async findForPush(id: string): Promise<Message | null> {
    return this.createQueryBuilder("message")
      .withDeleted()
      .innerJoinAndSelect("message.conversation", "conversation")
      .innerJoinAndSelect("conversation.workspace", "workspace")
      .innerJoinAndSelect("conversation.tenant", "tenant")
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

  /** conversationId → số tin văn bản và tin ảnh `userId` chưa đọc (đã đọc hết thì không có trong map). */
  public async countUnread(
    conversationIds: string[],
    userId: string,
    publicOnly: boolean,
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
      .andWhere("message.seq > COALESCE(read.lastReadSeq, 0)")
      .groupBy("message.conversationId");

    if (publicOnly) {
      qb.andWhere("message.visibility = :visibility", {
        visibility: MessageVisibility.ALL,
      });
    }

    const rows = await qb.getRawMany<{
      conversationId: string;
      count: number;
    }>();
    return new Map(rows.map((row) => [row.conversationId, row.count]));
  }
}
