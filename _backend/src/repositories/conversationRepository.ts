import { injectable } from "tsyringe";
import {
  Brackets,
  EntityManager,
  Repository,
  SelectQueryBuilder,
} from "typeorm";
import { Conversation } from "../entities/conversation.js";
import { ConversationMember } from "../entities/conversationMember.js";
import { ConversationRead } from "../entities/conversationRead.js";
import { Message } from "../entities/message.js";
import { MessageMention } from "../entities/messageMention.js";
import { AppDataSource } from "../config/data-source.js";
import {
  ConversationType,
  MessageVisibility,
  UNREAD_MESSAGE_TYPES,
} from "../utils/constanst.js";

export type ConversationFilter = "all" | "awaiting" | "mentioned" | "unread";

export interface ConversationCounters {
  total: number;
  awaiting: number;
  mentioned: number;
  unread: number;
}

@injectable()
export class ConversationRepository extends Repository<Conversation> {
  constructor() {
    super(Conversation, AppDataSource.manager);
  }

  /** Kèm vị trí đã đọc của `userId` (alias `read`). */
  private queryWithRead(userId: string): SelectQueryBuilder<Conversation> {
    return this.createQueryBuilder("conversation").leftJoin(
      ConversationRead,
      "read",
      "read.conversationId = conversation.id AND read.userId = :userId",
      { userId },
    );
  }

  /** Điều kiện có tin văn bản hoặc tin ảnh chưa đọc, không tính tin hệ thống; dùng cùng `queryWithRead`. */
  private unreadCondition(
    qb: SelectQueryBuilder<Conversation>,
    publicOnly: boolean = false,
  ): string {
    const message = qb
      .subQuery()
      .select("1")
      .from(Message, "message")
      .where("message.conversationId = conversation.id")
      .andWhere("message.type IN (:...unreadTypes)", {
        unreadTypes: UNREAD_MESSAGE_TYPES,
      })
      .andWhere("message.recalledAt IS NULL")
      .andWhere("message.seq > COALESCE(read.lastReadSeq, 0)");

    if (publicOnly) {
      message.andWhere("message.visibility = :visibility", {
        visibility: MessageVisibility.ALL,
      });
    }
    return `EXISTS ${message.getQuery()}`;
  }

  /** Điều kiện có lượt nhắc `userId` chưa đọc; dùng cùng `queryWithRead`. */
  private mentionedCondition(qb: SelectQueryBuilder<Conversation>): string {
    const mention = qb
      .subQuery()
      .select("1")
      .from(MessageMention, "mention")
      .where("mention.conversationId = conversation.id")
      .andWhere("mention.userId = :userId")
      .andWhere("mention.seq > COALESCE(read.lastReadSeq, 0)")
      .getQuery();
    return `EXISTS ${mention}`;
  }

  /** Đưa các cuộc trò chuyện đã ghim lên đầu; cần alias `read`. Gọi trước các tiêu chí sắp xếp khác. */
  private orderByPinned(
    qb: SelectQueryBuilder<Conversation>,
  ): SelectQueryBuilder<Conversation> {
    // Phải select kèm alias thì TypeORM mới sắp xếp được khi phân trang.
    return qb
      .addSelect("read.pinnedAt IS NOT NULL", "is_pinned")
      .orderBy("is_pinned", "DESC");
  }

  /** Danh sách phía khu trọ, bộ lọc tính theo người xem `userId`. */
  public queryByWorkspace(
    workspaceId: string,
    userId: string,
    filter: ConversationFilter = "all",
  ): SelectQueryBuilder<Conversation> {
    const qb = this.orderByPinned(this.queryWithRead(userId))
      .innerJoin("conversation.tenant", "tenant")
      .addSelect(["tenant.id", "tenant.fullName", "tenant.avatarUrl"])
      .where("conversation.workspaceId = :workspaceId", { workspaceId })
      .andWhere("conversation.type = :type", { type: ConversationType.TENANT })
      .addOrderBy("conversation.lastMessageSeq", "DESC");

    if (filter === "awaiting") qb.andWhere("conversation.awaitingReply = true");
    if (filter === "mentioned") qb.andWhere(this.mentionedCondition(qb));
    if (filter === "unread") qb.andWhere(this.unreadCondition(qb));

    return qb;
  }

  /** Danh sách phía người thuê, kèm cả workspace đã xoá mềm. */
  public queryByTenant(tenantId: string): SelectQueryBuilder<Conversation> {
    return this.orderByPinned(this.queryWithRead(tenantId))
      .withDeleted()
      .innerJoin("conversation.workspace", "workspace")
      .addSelect([
        "workspace.id",
        "workspace.name",
        "workspace.code",
        "workspace.icon",
        "workspace.color",
        "workspace.deletedAt",
      ])
      .where("conversation.tenantId = :tenantId", { tenantId })
      .addOrderBy("conversation.lastPublicMessageSeq", "DESC");
  }

  /** Chỉ tính cuộc trò chuyện của người thuê. workspaceId → bộ đếm của `userId` (workspace chưa có cuộc trò chuyện thì không có trong map). */
  public async countByWorkspaces(
    workspaceIds: string[],
    userId: string,
  ): Promise<Map<string, ConversationCounters>> {
    if (workspaceIds.length === 0) return new Map();

    const qb = this.queryWithRead(userId);
    const rows = await qb
      .select("conversation.workspaceId", "workspaceId")
      .addSelect("COUNT(*)::int", "total")
      .addSelect(
        "(COUNT(*) FILTER (WHERE conversation.awaitingReply))::int",
        "awaiting",
      )
      .addSelect(
        `(COUNT(*) FILTER (WHERE ${this.mentionedCondition(qb)}))::int`,
        "mentioned",
      )
      .addSelect(
        `(COUNT(*) FILTER (WHERE ${this.unreadCondition(qb)}))::int`,
        "unread",
      )
      .where("conversation.workspaceId IN (:...workspaceIds)", { workspaceIds })
      .andWhere("conversation.type = :type", { type: ConversationType.TENANT })
      .groupBy("conversation.workspaceId")
      .getRawMany<ConversationCounters & { workspaceId: string }>();

    return new Map(
      rows.map(({ workspaceId, ...counters }) => [workspaceId, counters]),
    );
  }

  /** workspaceId → id tin cuối (phía khu trọ) của cuộc trò chuyện với người thuê mới nhất trong khu trọ. */
  public async findLatestMessageIdsByWorkspaces(
    workspaceIds: string[],
  ): Promise<Map<string, string>> {
    if (workspaceIds.length === 0) return new Map();

    const rows = await this.createQueryBuilder("conversation")
      .select("conversation.workspaceId", "workspaceId")
      .addSelect("conversation.lastMessageId", "lastMessageId")
      .distinctOn(["conversation.workspaceId"])
      .where("conversation.workspaceId IN (:...workspaceIds)", { workspaceIds })
      .andWhere("conversation.type = :type", { type: ConversationType.TENANT })
      .andWhere("conversation.lastMessageId IS NOT NULL")
      .orderBy("conversation.workspaceId")
      .addOrderBy("conversation.lastMessageSeq", "DESC")
      .getRawMany<{ workspaceId: string; lastMessageId: string }>();

    return new Map(rows.map((row) => [row.workspaceId, row.lastMessageId]));
  }

  /**
   * Số cuộc trò chuyện chưa đọc mà `userId` cần xử lý: đang tham gia, được nhắc,
   * hoặc khách đang chờ mà chưa ai tham gia.
   */
  public async countAttention(
    workspaceId: string,
    userId: string,
    options: {
      canReply: boolean;
      /** Được báo khi khách chờ mà chưa ai tham gia. */
      coversUnassigned: boolean;
      /** Người từng tham gia và hiện còn quyền trả lời. */
      activeMemberIds: string[];
    },
  ): Promise<number> {
    const qb = this.queryWithRead(userId);
    const memberExists = (condition: string): string =>
      `EXISTS ${qb
        .subQuery()
        .select("1")
        .from(ConversationMember, "member")
        .where("member.conversationId = conversation.id")
        .andWhere(condition)
        .getQuery()}`;

    const reasons = [this.mentionedCondition(qb)];
    if (options.canReply) reasons.push(memberExists("member.userId = :userId"));
    if (options.canReply && options.coversUnassigned) {
      reasons.push(
        `(conversation.awaitingReply = true AND NOT ${memberExists("member.userId = ANY(:activeMemberIds)")})`,
      );
      qb.setParameter("activeMemberIds", options.activeMemberIds);
    }

    return qb
      .where("conversation.workspaceId = :workspaceId", { workspaceId })
      .andWhere("conversation.type = :type", { type: ConversationType.TENANT })
      .andWhere(this.unreadCondition(qb))
      .andWhere(`(${reasons.join(" OR ")})`)
      .getCount();
  }

  /** Các cuộc trò chuyện (trong `ids`) có lượt nhắc `userId` chưa đọc. */
  public async findMentionedIds(
    ids: string[],
    userId: string,
  ): Promise<Set<string>> {
    if (ids.length === 0) return new Set();

    const qb = this.queryWithRead(userId);
    const conversations = await qb
      .select("conversation.id")
      .where("conversation.id IN (:...ids)", { ids })
      .andWhere(this.mentionedCondition(qb))
      .getMany();
    return new Set(conversations.map((conversation) => conversation.id));
  }

  /** Các cuộc trò chuyện (trong `ids`) mà `userId` đã ghim. */
  public async findPinnedIds(
    ids: string[],
    userId: string,
  ): Promise<Set<string>> {
    if (ids.length === 0) return new Set();

    const conversations = await this.queryWithRead(userId)
      .select("conversation.id")
      .where("conversation.id IN (:...ids)", { ids })
      .andWhere("read.pinnedAt IS NOT NULL")
      .getMany();
    return new Set(conversations.map((conversation) => conversation.id));
  }

  /** Số cuộc trò chuyện người thuê chưa đọc. */
  public async countUnreadByTenant(tenantId: string): Promise<number> {
    const qb = this.queryWithRead(tenantId);
    return qb
      .where("conversation.tenantId = :userId")
      .andWhere(this.unreadCondition(qb, true))
      .getCount();
  }

  /** Tạo nếu chưa có, trả về id. Hai lần gọi cùng lúc vẫn chỉ ra 1 dòng. */
  public async ensure(
    manager: EntityManager,
    workspaceId: string,
    tenantId: string,
  ): Promise<string> {
    await manager
      .createQueryBuilder()
      .insert()
      .into(Conversation)
      .values({
        workspaceId,
        tenantId,
        createdBy: tenantId,
        updatedBy: tenantId,
      })
      .orIgnore()
      .execute();

    const { id } = await manager
      .createQueryBuilder(Conversation, "conversation")
      .select("conversation.id")
      .where("conversation.workspaceId = :workspaceId", { workspaceId })
      .andWhere("conversation.tenantId = :tenantId", { tenantId })
      .getOneOrFail();
    return id;
  }

  /** Các nhóm chung và cuộc 1-1 của `userId` trong những khu trọ này. */
  public async findInternalByUser(
    workspaceIds: string[],
    userId: string,
  ): Promise<Conversation[]> {
    if (workspaceIds.length === 0) return [];

    return this.createQueryBuilder("conversation")
      .where("conversation.workspaceId IN (:...workspaceIds)", { workspaceIds })
      .andWhere(
        new Brackets((qb) => {
          qb.where("conversation.type = :group", {
            group: ConversationType.INTERNAL_GROUP,
          }).orWhere(
            "(conversation.type = :direct AND :userId IN (conversation.directUserLowId, conversation.directUserHighId))",
            { direct: ConversationType.INTERNAL_DIRECT, userId },
          );
        }),
      )
      .getMany();
  }

  /** Nhóm chung của khu trọ, hoặc cuộc 1-1 của `pair` (id nhỏ đứng trước). */
  public async findInternal(
    workspaceId: string,
    pair: [string, string] | null,
  ): Promise<Conversation | null> {
    const qb = this.createQueryBuilder("conversation")
      .where("conversation.workspaceId = :workspaceId", { workspaceId })
      .andWhere("conversation.type = :type", {
        type: pair
          ? ConversationType.INTERNAL_DIRECT
          : ConversationType.INTERNAL_GROUP,
      });
    if (pair) {
      qb.andWhere("conversation.directUserLowId = :low", {
        low: pair[0],
      }).andWhere("conversation.directUserHighId = :high", { high: pair[1] });
    }
    return qb.getOne();
  }

  /** Tạo nếu chưa có. Hai lần gọi cùng lúc vẫn chỉ ra 1 dòng. */
  public async ensureInternal(
    workspaceId: string,
    pair: [string, string] | null,
    userId: string,
  ): Promise<Conversation> {
    await this.createQueryBuilder()
      .insert()
      .into(Conversation)
      .values({
        workspaceId,
        type: pair
          ? ConversationType.INTERNAL_DIRECT
          : ConversationType.INTERNAL_GROUP,
        directUserLowId: pair?.[0] ?? null,
        directUserHighId: pair?.[1] ?? null,
        createdBy: userId,
        updatedBy: userId,
      })
      .orIgnore()
      .execute();
    return (await this.findInternal(workspaceId, pair))!;
  }

  /**
   * Khoá dòng tới hết transaction. Gọi đầu tiên trong mọi transaction ghi tin,
   * để thứ tự `seq` trùng thứ tự commit trong cùng cuộc trò chuyện.
   */
  public async lockById(
    manager: EntityManager,
    id: string,
  ): Promise<Conversation | null> {
    return manager
      .createQueryBuilder(Conversation, "conversation")
      .setLock("pessimistic_write")
      .where("conversation.id = :id", { id })
      .getOne();
  }

  public async updateLastMessage(
    manager: EntityManager,
    id: string,
    changes: Partial<
      Pick<
        Conversation,
        | "lastMessageId"
        | "lastMessageSeq"
        | "lastPublicMessageId"
        | "lastPublicMessageSeq"
        | "awaitingReply"
      >
    >,
  ): Promise<void> {
    await manager
      .createQueryBuilder()
      .update(Conversation)
      .set(changes)
      .where("id = :id", { id })
      .execute();
  }

  /** Vị trí đã đọc của từng người trong cuộc trò chuyện. */
  public async findReads(
    conversationId: string,
  ): Promise<{ userId: string; seq: string }[]> {
    return this.manager
      .createQueryBuilder(ConversationRead, "read")
      .select("read.userId", "userId")
      .addSelect("read.lastReadSeq", "seq")
      .where("read.conversationId = :conversationId", { conversationId })
      .getRawMany<{ userId: string; seq: string }>();
  }

  /** "0" nếu chưa đọc lần nào. */
  public async findReadSeq(
    conversationId: string,
    userId: string,
    manager: EntityManager = this.manager,
  ): Promise<string> {
    const read = await manager.findOneBy(ConversationRead, {
      conversationId,
      userId,
    });
    return read?.lastReadSeq ?? "0";
  }

  /** Ghi vị trí đã đọc; `seq` nhỏ hơn giá trị đang có thì giữ nguyên. */
  public async markRead(
    conversationId: string,
    userId: string,
    seq: string,
    manager: EntityManager = this.manager,
  ): Promise<void> {
    await manager.query(
      `INSERT INTO "conversation_reads" ("conversationId", "userId", "lastReadSeq", "createdBy", "updatedBy")
       VALUES ($1, $2, $3, $2, $2)
       ON CONFLICT ("conversationId", "userId") DO UPDATE
       SET "lastReadSeq" = GREATEST("conversation_reads"."lastReadSeq", EXCLUDED."lastReadSeq"),
           "updatedAt" = NOW()`,
      [conversationId, userId, seq],
    );
  }

  /** Ghim hoặc bỏ ghim ở phía `userId`; giữ nguyên vị trí đã đọc. */
  public async setPinned(
    conversationId: string,
    userId: string,
    isPinned: boolean,
  ): Promise<void> {
    await this.manager
      .createQueryBuilder()
      .insert()
      .into(ConversationRead)
      .values({
        conversationId,
        userId,
        pinnedAt: isPinned ? new Date() : null,
        createdBy: userId,
        updatedBy: userId,
      })
      .orUpdate(["pinnedAt", "updatedBy"], ["conversationId", "userId"])
      .execute();
  }
}
