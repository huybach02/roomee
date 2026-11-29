import { injectable } from "tsyringe";
import { Repository } from "typeorm";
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

  public async findExpiredTempImages(cutoffDate: Date): Promise<Image[]> {
    return this.createQueryBuilder("image")
      .where("image.status = :status", { status: ImageStatus.TEMP })
      .andWhere("image.createdAt < :cutoffDate", { cutoffDate })
      .getMany();
  }
}
