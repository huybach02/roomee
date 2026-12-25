import { injectable } from "tsyringe";
import { Brackets, Repository, SelectQueryBuilder } from "typeorm";
import { RoleAssignment } from "../entities/roleAssignment.js";
import { AppDataSource } from "../config/data-source.js";

@injectable()
export class RoleAssignmentRepository extends Repository<RoleAssignment> {
  constructor() {
    super(RoleAssignment, AppDataSource.manager);
  }

  /** Assignment chưa xoá + chưa hết hạn (gồm cả sắp hiệu lực), vai trò & workspace chưa xoá. */
  private holdingQuery(): SelectQueryBuilder<RoleAssignment> {
    return this.createQueryBuilder("assignment")
      .innerJoinAndSelect("assignment.role", "role")
      .innerJoinAndSelect("role.workspace", "workspace")
      .where(
        new Brackets((qb) => {
          qb.where("assignment.expiresAt IS NULL").orWhere(
            "assignment.expiresAt > NOW()",
          );
        }),
      );
  }

  /** Dùng để tính quyền thực tế của user (PermissionService). Chỉ tính vai trò đang hoạt động. */
  public async findEffectiveByUser(userId: string): Promise<RoleAssignment[]> {
    return this.holdingQuery()
      .andWhere("assignment.userId = :userId", { userId })
      .andWhere("role.isActive = true")
      .getMany();
  }

  public async findByIdAndWorkspace(
    id: string,
    workspaceId: string,
  ): Promise<RoleAssignment | null> {
    return this.holdingQuery()
      .andWhere("assignment.id = :id", { id })
      .andWhere("role.workspaceId = :workspaceId", { workspaceId })
      .getOne();
  }

  /** Số người đang giữ (chưa xoá, chưa hết hạn) theo từng vai trò. */
  public async countActiveByRoles(
    roleIds: string[],
  ): Promise<Map<string, number>> {
    if (roleIds.length === 0) return new Map();

    const rows = await this.holdingQuery()
      .select("assignment.roleId", "roleId")
      .addSelect("COUNT(assignment.id)", "count")
      .andWhere("assignment.roleId IN (:...roleIds)", { roleIds })
      .groupBy("assignment.roleId")
      .getRawMany<{ roleId: string; count: string }>();

    return new Map(rows.map((row) => [row.roleId, Number(row.count)]));
  }

  /** Vai trò chính (còn vai trò, chưa xoá) của danh sách user. */
  public async findPrimaryByUsers(
    userIds: string[],
  ): Promise<RoleAssignment[]> {
    if (userIds.length === 0) return [];

    return this.createQueryBuilder("assignment")
      .innerJoinAndSelect("assignment.role", "role")
      .where("assignment.userId IN (:...userIds)", { userIds })
      .andWhere("assignment.isPrimary = true")
      .getMany();
  }

  /** Người đang giữ vai trò của 1 workspace (kể cả nhân sự từ workspace khác). */
  public async listByWorkspace(
    workspaceId: string,
    filters: { roleId?: string; userId?: string } = {},
  ): Promise<RoleAssignment[]> {
    const qb = this.holdingQuery()
      .innerJoinAndSelect("assignment.user", "user")
      .andWhere("role.workspaceId = :workspaceId", { workspaceId });

    if (filters.roleId) {
      qb.andWhere("assignment.roleId = :roleId", { roleId: filters.roleId });
    }
    if (filters.userId) {
      qb.andWhere("assignment.userId = :userId", { userId: filters.userId });
    }

    return qb
      .orderBy("assignment.isPrimary", "DESC")
      .addOrderBy("user.fullName", "ASC")
      .getMany();
  }

  /** User đang có vai trò còn hiệu lực tại workspace (kể cả nhân sự từ workspace khác). */
  public async findActiveUserIdsByWorkspace(
    workspaceId: string,
  ): Promise<string[]> {
    const rows = await this.holdingQuery()
      .select("DISTINCT assignment.userId", "userId")
      .andWhere("role.workspaceId = :workspaceId", { workspaceId })
      .andWhere("role.isActive = true")
      .andWhere("assignment.startsAt <= NOW()")
      .getRawMany<{ userId: string }>();

    return rows.map((row) => row.userId);
  }

  /** Vai trò đang có hiệu lực trong những khu trọ này, vai trò chính đứng trước. */
  public async findActiveByWorkspaces(
    workspaceIds: string[],
  ): Promise<RoleAssignment[]> {
    if (workspaceIds.length === 0) return [];

    return this.holdingQuery()
      .andWhere("role.workspaceId IN (:...workspaceIds)", { workspaceIds })
      .andWhere("role.isActive = true")
      .andWhere("assignment.startsAt <= NOW()")
      .orderBy("assignment.isPrimary", "DESC")
      .addOrderBy("assignment.startsAt", "ASC")
      .getMany();
  }

  /** Assignment của user trong các workspace thuộc chủ trọ `ownerId`. */
  public async listByUserForOwner(
    userId: string,
    ownerId: string,
  ): Promise<RoleAssignment[]> {
    return this.holdingQuery()
      .andWhere("assignment.userId = :userId", { userId })
      .andWhere("workspace.userId = :ownerId", { ownerId })
      .orderBy("assignment.isPrimary", "DESC")
      .addOrderBy("assignment.startsAt", "ASC")
      .getMany();
  }
}
