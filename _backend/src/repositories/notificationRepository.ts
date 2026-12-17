import { injectable } from "tsyringe";
import { Repository, SelectQueryBuilder } from "typeorm";
import { Notification, NotificationParams } from "../entities/notification.js";
import { AppDataSource } from "../config/data-source.js";

export interface NewNotificationEvent {
  eventId: string;
  type: string;
  workspaceId: string | null;
  entityId: string | null;
  params: NotificationParams;
  actorId: string | null;
}

@injectable()
export class NotificationRepository extends Repository<Notification> {
  constructor() {
    super(Notification, AppDataSource.manager);
  }

  /** Thông báo của 1 người, kèm workspace (cả workspace đã xoá mềm), mới nhất trước. */
  public queryByUser(userId: string): SelectQueryBuilder<Notification> {
    return this.createQueryBuilder("notification")
      .withDeleted()
      .leftJoin("notification.workspace", "workspace")
      .addSelect([
        "workspace.id",
        "workspace.name",
        "workspace.code",
        "workspace.icon",
        "workspace.color",
        "workspace.deletedAt",
      ])
      .where("notification.userId = :userId", { userId })
      .orderBy("notification.createdAt", "DESC")
      .addOrderBy("notification.id", "DESC");
  }

  public async findOneByUser(
    id: string,
    userId: string,
  ): Promise<Notification | null> {
    return this.queryByUser(userId)
      .andWhere("notification.id = :id", { id })
      .getOne();
  }

  /** Tạo 1 dòng cho mỗi người nhận. Trùng (eventId, userId) thì bỏ qua → job retry an toàn. */
  public async insertForUsers(
    event: NewNotificationEvent,
    userIds: string[],
  ): Promise<void> {
    if (userIds.length === 0) return;

    await this.createQueryBuilder()
      .insert()
      .into(Notification)
      .values(
        userIds.map((userId) => ({
          eventId: event.eventId,
          userId,
          type: event.type,
          workspaceId: event.workspaceId,
          entityId: event.entityId,
          params: event.params,
          createdBy: event.actorId,
          updatedBy: event.actorId,
        })),
      )
      .orIgnore()
      .execute();
  }

  public async findByEvent(
    eventId: string,
  ): Promise<{ id: string; userId: string }[]> {
    return this.createQueryBuilder("notification")
      .select("notification.id", "id")
      .addSelect("notification.userId", "userId")
      .where("notification.eventId = :eventId", { eventId })
      .getRawMany<{ id: string; userId: string }>();
  }

  /** Lấy các trường cần thiết của thông báo theo eventId để dịch và bắn push FCM. */
  public async findForPushByEvent(eventId: string): Promise<Notification[]> {
    return this.createQueryBuilder("notification")
      .select([
        "notification.id",
        "notification.userId",
        "notification.type",
        "notification.workspaceId",
        "notification.entityId",
        "notification.params",
      ])
      .where("notification.eventId = :eventId", { eventId })
      .getMany();
  }

  public async countUnread(userId: string): Promise<number> {
    return this.createQueryBuilder("notification")
      .where("notification.userId = :userId", { userId })
      .andWhere("notification.readAt IS NULL")
      .getCount();
  }

  /** userId → số chưa đọc (user không có dòng chưa đọc thì không có trong map). */
  public async countUnreadByUsers(
    userIds: string[],
  ): Promise<Map<string, number>> {
    if (userIds.length === 0) return new Map();

    const rows = await this.createQueryBuilder("notification")
      .select("notification.userId", "userId")
      .addSelect("COUNT(*)::int", "count")
      .where("notification.userId IN (:...userIds)", { userIds })
      .andWhere("notification.readAt IS NULL")
      .groupBy("notification.userId")
      .getRawMany<{ userId: string; count: number }>();

    return new Map(rows.map((row) => [row.userId, row.count]));
  }

  public async markRead(id: string, userId: string): Promise<void> {
    await this.createQueryBuilder()
      .update(Notification)
      .set({ readAt: () => "NOW()" })
      .where("id = :id", { id })
      .andWhere('"userId" = :userId', { userId })
      .andWhere('"readAt" IS NULL')
      .execute();
  }

  /** Xoá theo lô để không khoá bảng lâu. Trả về tổng số dòng đã xoá. */
  public async deleteOlderThan(
    cutoff: Date,
    batchSize: number,
  ): Promise<number> {
    const batchQuery = this.createQueryBuilder("old")
      .select("old.id")
      .where("old.createdAt < :cutoff")
      .limit(batchSize)
      .getQuery();

    let total = 0;
    for (;;) {
      const result = await this.createQueryBuilder()
        .delete()
        .from(Notification)
        .where(`id IN (${batchQuery})`, { cutoff })
        .execute();

      const affected = result.affected ?? 0;
      total += affected;
      if (affected < batchSize) return total;
    }
  }

  public async markAllRead(userId: string): Promise<void> {
    await this.createQueryBuilder()
      .update(Notification)
      .set({ readAt: () => "NOW()" })
      .where('"userId" = :userId', { userId })
      .andWhere('"readAt" IS NULL')
      .execute();
  }
}
