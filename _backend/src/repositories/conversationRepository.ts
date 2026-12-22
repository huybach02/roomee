import { injectable } from "tsyringe";
import { EntityManager, Repository, SelectQueryBuilder } from "typeorm";
import { Conversation } from "../entities/conversation.js";
import { ConversationRead } from "../entities/conversationRead.js";
import { MessageMention } from "../entities/messageMention.js";
import { AppDataSource } from "../config/data-source.js";

export type ConversationFilter = "all" | "awaiting" | "mentioned" | "unread";

export interface ConversationCounters {
  total: number;
  awaiting: number;
  mentioned: number;
  unread: number;
}

const UNREAD_CONDITION =
  "conversation.lastMessageSeq > COALESCE(read.lastReadSeq, 0)";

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

  /** Danh sách phía khu trọ, bộ lọc tính theo người xem `userId`. */
  public queryByWorkspace(
    workspaceId: string,
    userId: string,
    filter: ConversationFilter = "all",
  ): SelectQueryBuilder<Conversation> {
    const qb = this.queryWithRead(userId)
      .innerJoin("conversation.tenant", "tenant")
      .addSelect(["tenant.id", "tenant.fullName", "tenant.avatarUrl"])
      .where("conversation.workspaceId = :workspaceId", { workspaceId })
      .orderBy("conversation.lastMessageSeq", "DESC");

    if (filter === "awaiting") qb.andWhere("conversation.awaitingReply = true");
    if (filter === "mentioned") qb.andWhere(this.mentionedCondition(qb));
    if (filter === "unread") qb.andWhere(UNREAD_CONDITION);

    return qb;
  }

  /** Danh sách phía người thuê, kèm cả workspace đã xoá mềm. */
  public queryByTenant(tenantId: string): SelectQueryBuilder<Conversation> {
    return this.createQueryBuilder("conversation")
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
      .orderBy("conversation.lastPublicMessageSeq", "DESC");
  }

  /** workspaceId → bộ đếm của `userId` (workspace chưa có cuộc trò chuyện thì không có trong map). */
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
        `(COUNT(*) FILTER (WHERE ${UNREAD_CONDITION}))::int`,
        "unread",
      )
      .where("conversation.workspaceId IN (:...workspaceIds)", { workspaceIds })
      .groupBy("conversation.workspaceId")
      .getRawMany<ConversationCounters & { workspaceId: string }>();

    return new Map(
      rows.map(({ workspaceId, ...counters }) => [workspaceId, counters]),
    );
  }

  /** Số cuộc trò chuyện người thuê chưa đọc. */
  public async countUnreadByTenant(tenantId: string): Promise<number> {
    return this.queryWithRead(tenantId)
      .where("conversation.tenantId = :userId")
      .andWhere(
        "conversation.lastPublicMessageSeq > COALESCE(read.lastReadSeq, 0)",
      )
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
}
