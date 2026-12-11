import { injectable } from "tsyringe";
import { Repository } from "typeorm";
import { Role } from "../entities/role.js";
import { AppDataSource } from "../config/data-source.js";

@injectable()
export class RoleRepository extends Repository<Role> {
  constructor() {
    super(Role, AppDataSource.manager);
  }

  public async findByIdAndWorkspace(
    id: string,
    workspaceId: string,
  ): Promise<Role | null> {
    return this.createQueryBuilder("role")
      .where("role.id = :id", { id })
      .andWhere("role.workspaceId = :workspaceId", { workspaceId })
      .getOne();
  }

  public async existsByName(
    workspaceId: string,
    name: string,
    excludeId?: string,
  ): Promise<boolean> {
    const qb = this.createQueryBuilder("role")
      .where("role.workspaceId = :workspaceId", { workspaceId })
      .andWhere("role.name = :name", { name });

    if (excludeId) {
      qb.andWhere("role.id != :excludeId", { excludeId });
    }

    return qb.getExists();
  }
}
