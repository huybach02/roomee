import { injectable } from "tsyringe";
import { Repository } from "typeorm";
import { Room } from "../entities/room.js";
import { RoomAmenity } from "../entities/roomAmenity.js";
import { AppDataSource } from "../config/data-source.js";

@injectable()
export class RoomRepository extends Repository<Room> {
  constructor() {
    super(Room, AppDataSource.manager);
  }

  public async findByIdAndWorkspace(
    id: string,
    workspaceId: string,
  ): Promise<Room | null> {
    return this.createQueryBuilder("room")
      .where("room.id = :id", { id })
      .andWhere("room.workspaceId = :workspaceId", { workspaceId })
      .getOne();
  }

  /**
   * Phòng đã có ít nhất 1 tiện nghi — nguồn cho chức năng "Sao chép tiện nghi".
   */
  public async findByWorkspaceWithAmenities(
    workspaceId: string,
  ): Promise<Room[]> {
    return this.createQueryBuilder("room")
      .where("room.workspaceId = :workspaceId", { workspaceId })
      .andWhere("room.deletedAt IS NULL")
      .andWhere((qb) => {
        const subQuery = qb
          .subQuery()
          .select("1")
          .from(RoomAmenity, "roomAmenity")
          .where("roomAmenity.roomId = room.id")
          .getQuery();

        return `EXISTS ${subQuery}`;
      })
      .orderBy("room.code", "ASC")
      .getMany();
  }
}
