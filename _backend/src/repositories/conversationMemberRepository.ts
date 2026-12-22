import { injectable } from "tsyringe";
import { EntityManager, Repository } from "typeorm";
import { ConversationMember } from "../entities/conversationMember.js";
import { AppDataSource } from "../config/data-source.js";

@injectable()
export class ConversationMemberRepository extends Repository<ConversationMember> {
  constructor() {
    super(ConversationMember, AppDataSource.manager);
  }

  /** Thành viên theo thứ tự tham gia, chưa lọc theo quyền trả lời. */
  public async findByConversations(
    conversationIds: string[],
  ): Promise<ConversationMember[]> {
    if (conversationIds.length === 0) return [];

    return this.createQueryBuilder("member")
      .innerJoin("member.user", "user")
      .addSelect(["user.id", "user.fullName"])
      .where("member.conversationId IN (:...conversationIds)", {
        conversationIds,
      })
      .orderBy("member.createdAt", "ASC")
      .getMany();
  }

  /** workspaceId → những người đang có tên trong ít nhất 1 cuộc trò chuyện, chưa lọc theo quyền. */
  public async findUserIdsByWorkspaces(
    workspaceIds: string[],
  ): Promise<Map<string, string[]>> {
    if (workspaceIds.length === 0) return new Map();

    const rows = await this.createQueryBuilder("member")
      .innerJoin("member.conversation", "conversation")
      .select("conversation.workspaceId", "workspaceId")
      .addSelect("ARRAY_AGG(DISTINCT CAST(member.userId AS text))", "userIds")
      .where("conversation.workspaceId IN (:...workspaceIds)", { workspaceIds })
      .groupBy("conversation.workspaceId")
      .getRawMany<{ workspaceId: string; userIds: string[] }>();

    return new Map(rows.map((row) => [row.workspaceId, row.userIds]));
  }

  public async findMember(
    conversationId: string,
    userId: string,
    manager: EntityManager = this.manager,
  ): Promise<ConversationMember | null> {
    return manager
      .createQueryBuilder(ConversationMember, "member")
      .where("member.conversationId = :conversationId", { conversationId })
      .andWhere("member.userId = :userId", { userId })
      .getOne();
  }
}
