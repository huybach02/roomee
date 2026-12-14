import { injectable } from "tsyringe";
import { Repository } from "typeorm";
import { Amenity } from "../entities/amenity.js";
import { AppDataSource } from "../config/data-source.js";

@injectable()
export class AmenityRepository extends Repository<Amenity> {
  constructor() {
    super(Amenity, AppDataSource.manager);
  }

  public async findActive(): Promise<Amenity[]> {
    return this.createQueryBuilder("amenity")
      .where("amenity.isActive = true")
      .orderBy("amenity.sortOrder", "ASC")
      .getMany();
  }

  public async findActiveIds(ids: string[]): Promise<string[]> {
    if (ids.length === 0) return [];

    const rows = await this.createQueryBuilder("amenity")
      .select("amenity.id", "id")
      .where("amenity.id IN (:...ids)", { ids })
      .andWhere("amenity.isActive = true")
      .getRawMany<{ id: string }>();

    return rows.map((row) => row.id);
  }
}
