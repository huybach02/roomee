import { injectable } from "tsyringe";
import { EntityManager, Repository } from "typeorm";
import { Image } from "../entities/image.js";
import { AppDataSource } from "../config/data-source.js";
import { ImageStatus } from "../utils/constanst.js";

@injectable()
export class ImageRepository extends Repository<Image> {
  constructor() {
    super(Image, AppDataSource.manager);
  }

  public async findByEntity(
    entityType: string,
    entityId: string,
  ): Promise<Image[]> {
    return this.createQueryBuilder("image")
      .where("image.entityType = :entityType", { entityType })
      .andWhere("image.entityId = :entityId", { entityId })
      .andWhere("image.status = :status", { status: ImageStatus.ACTIVE })
      .orderBy("image.sortOrder", "ASC")
      .addOrderBy("image.createdAt", "ASC")
      .getMany();
  }

  public async findByEntities(
    entityType: string,
    entityIds: string[],
  ): Promise<Image[]> {
    if (entityIds.length === 0) return [];

    return this.createQueryBuilder("image")
      .where("image.entityType = :entityType", { entityType })
      .andWhere("image.entityId IN (:...entityIds)", { entityIds })
      .andWhere("image.status = :status", { status: ImageStatus.ACTIVE })
      .orderBy("image.sortOrder", "ASC")
      .addOrderBy("image.createdAt", "ASC")
      .getMany();
  }

  public async findAvailableByPaths(paths: string[]): Promise<Image[]> {
    if (paths.length === 0) return [];

    return this.createQueryBuilder("image")
      .where("image.path IN (:...paths)", { paths })
      .getMany();
  }

  /** Gắn ảnh tạm do `userId` upload vào bản ghi; false nếu ảnh không còn dùng được. */
  public async attachTemp(
    manager: EntityManager,
    path: string,
    userId: string,
    values: Pick<Image, "entityType" | "entityId" | "sortOrder">,
  ): Promise<boolean> {
    const result = await manager
      .createQueryBuilder()
      .update(Image)
      .set({ ...values, status: ImageStatus.ACTIVE, updatedBy: userId })
      .where("path = :path", { path })
      .andWhere("status = :temp", { temp: ImageStatus.TEMP })
      .andWhere("createdBy = :userId", { userId })
      .andWhere("deletedAt IS NULL")
      .execute();
    return result.affected === 1;
  }

  /** Gỡ ảnh khỏi bản ghi, trở lại là ảnh tạm để cron dọn nếu chưa xoá được ngay. */
  public async detachToTemp(
    manager: EntityManager,
    entityType: string,
    entityId: string,
  ): Promise<void> {
    await manager
      .createQueryBuilder()
      .update(Image)
      .set({ entityType: null, entityId: null, status: ImageStatus.TEMP })
      .where("entityType = :entityType", { entityType })
      .andWhere("entityId = :entityId", { entityId })
      .execute();
  }

  public async findTempByIds(ids: string[]): Promise<Image[]> {
    if (ids.length === 0) return [];

    return this.createQueryBuilder("image")
      .where("image.id IN (:...ids)", { ids })
      .andWhere("image.status = :status", { status: ImageStatus.TEMP })
      .getMany();
  }

  public async findExpiredTempImages(cutoffDate: Date): Promise<Image[]> {
    return this.createQueryBuilder("image")
      .where("image.status = :status", { status: ImageStatus.TEMP })
      .andWhere("image.createdAt < :cutoffDate", { cutoffDate })
      .getMany();
  }
}
