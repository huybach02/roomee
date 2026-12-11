import { injectable } from "tsyringe";
import { Repository } from "typeorm";
import { Workspace } from "../entities/workspace.js";
import { AppDataSource } from "../config/data-source.js";

@injectable()
export class WorkspaceRepository extends Repository<Workspace> {
  constructor() {
    super(Workspace, AppDataSource.manager);
  }

  public async findByIdWithRelations(id: string): Promise<Workspace | null> {
    return this.createQueryBuilder("workspace")
      .leftJoinAndSelect("workspace.province", "province")
      .leftJoinAndSelect("workspace.ward", "ward")
      .leftJoinAndSelect("workspace.user", "user")
      .where("workspace.id = :id", { id })
      .getOne();
  }

  public async findIdsByOwner(userId: string): Promise<string[]> {
    const workspaces = await this.createQueryBuilder("workspace")
      .select(["workspace.id"])
      .where("workspace.userId = :userId", { userId })
      .getMany();

    return workspaces.map((workspace) => workspace.id);
  }
}
