import { injectable } from "tsyringe";
import { Repository } from "typeorm";
import { RoomAmenity } from "../entities/roomAmenity.js";
import { AppDataSource } from "../config/data-source.js";

export interface RoomAmenityInput {
  amenityId: string | null;
  customName: string | null;
  sortOrder: number;
}

@injectable()
export class RoomAmenityRepository extends Repository<RoomAmenity> {
  constructor() {
    super(RoomAmenity, AppDataSource.manager);
  }

  public async findByRoomIds(roomIds: string[]): Promise<RoomAmenity[]> {
    if (roomIds.length === 0) return [];

    return this.createQueryBuilder("roomAmenity")
      .leftJoinAndSelect("roomAmenity.amenity", "amenity")
      .where("roomAmenity.roomId IN (:...roomIds)", { roomIds })
      .orderBy("roomAmenity.sortOrder", "ASC")
      .addOrderBy("roomAmenity.createdAt", "ASC")
      .getMany();
  }

  public async countByRoomIds(roomIds: string[]): Promise<Map<string, number>> {
    if (roomIds.length === 0) return new Map();

    const rows = await this.createQueryBuilder("roomAmenity")
      .select("roomAmenity.roomId", "roomId")
      .addSelect("COUNT(*)", "count")
      .where("roomAmenity.roomId IN (:...roomIds)", { roomIds })
      .groupBy("roomAmenity.roomId")
      .getRawMany<{ roomId: string; count: string }>();

    return new Map(rows.map((row) => [row.roomId, Number(row.count)]));
  }

  public async replaceForRoom(
    roomId: string,
    items: RoomAmenityInput[],
  ): Promise<void> {
    await this.manager.transaction(async (manager) => {
      const repository = manager.getRepository(RoomAmenity);

      await repository
        .createQueryBuilder()
        .delete()
        .where('"roomId" = :roomId', { roomId })
        .execute();

      if (items.length === 0) return;

      await repository.save(
        items.map((item) =>
          repository.create({
            roomId,
            amenityId: item.amenityId,
            customName: item.customName,
            sortOrder: item.sortOrder,
          }),
        ),
      );
    });
  }

  public async copyByRoom(
    sourceRoomId: string,
    targetRoomId: string,
  ): Promise<void> {
    const sourceRows = await this.findByRoomIds([sourceRoomId]);
    if (sourceRows.length === 0) return;

    await this.manager.transaction(async (manager) => {
      const repository = manager.getRepository(RoomAmenity);

      await repository.save(
        sourceRows.map((row) =>
          repository.create({
            roomId: targetRoomId,
            amenityId: row.amenityId,
            customName: row.customName,
            sortOrder: row.sortOrder,
          }),
        ),
      );
    });
  }
}
