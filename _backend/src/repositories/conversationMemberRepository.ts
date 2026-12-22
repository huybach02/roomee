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
