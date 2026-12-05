import { injectable } from "tsyringe";
import { Repository } from "typeorm";
import { Room } from "../entities/room.js";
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
}
