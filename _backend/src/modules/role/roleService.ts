import { injectable } from "tsyringe";
import { Role } from "../../entities/role.js";
import { RoleAssignment } from "../../entities/roleAssignment.js";
import { RoleRepository } from "../../repositories/roleRepository.js";
import { RoleAssignmentRepository } from "../../repositories/roleAssignmentRepository.js";
import { WorkspaceStaffRepository } from "../../repositories/workspaceStaffRepository.js";
import { AppError } from "../../utils/appError.js";
import { t } from "../../utils/i18n.js";
import { QueryHelper } from "../../utils/queryHelper.js";
import { syncAssignmentWithRole } from "../../utils/permission.js";
import { AppDataSource } from "../../config/data-source.js";
import { Brackets, In } from "typeorm";
import { PermissionQueue } from "../../queues/permission/permissionQueue.js";
import { RealtimeService } from "../../realtime/realtimeService.js";
import { Rooms } from "../../realtime/realtimeRooms.js";
import {
  RealtimeAction,
  RealtimeEntity,
} from "../../realtime/realtimeTypes.js";
import { CreateRoleDto, RoleQueryDto, UpdateRoleDto } from "./roleSchema.js";

export type RoleItem = Role & { assignmentCount: number };

export interface RoleHolderBrief {
  userId: string;
  fullName: string | null;
  email: string;
}

export interface TemporaryRoleHolderBrief extends RoleHolderBrief {
  homeWorkspace: { id: string; name: string } | null;
  startsAt: Date;
  expiresAt: Date | null;
}

export interface DeleteRoleResult {
  revokedCount: number;
  primaryRevokedCount: number;
}

const ROLE_SEARCH_FIELDS = ["role.name", "role.description"];

const ROLE_SORT_MAP: Record<string, string> = {
  createdAt: "role.createdAt",
  updatedAt: "role.updatedAt",
  name: "role.name",
  assignmentCount: "assignment_count",
};

const ACTIVE_ASSIGNMENT_EXISTS_SQL = `EXISTS (
  SELECT 1 FROM role_assignments ra
  WHERE ra."roleId" = role.id
    AND ra."deletedAt" IS NULL
    AND (ra."expiresAt" IS NULL OR ra."expiresAt" > NOW())
)`;

const ACTIVE_ASSIGNMENT_COUNT_SQL = `(
  SELECT COUNT(*)::int FROM role_assignments ra
  WHERE ra."roleId" = role.id
    AND ra."deletedAt" IS NULL
    AND (ra."expiresAt" IS NULL OR ra."expiresAt" > NOW())
)`;

@injectable()
export class RoleService {
  constructor(
    private roleRepository: RoleRepository,
    private roleAssignmentRepository: RoleAssignmentRepository,
    private workspaceStaffRepository: WorkspaceStaffRepository,
    private realtimeService: RealtimeService,
    private permissionQueue: PermissionQueue,
  ) {}

  private async getRoleOrFail(workspaceId: string, id: string): Promise<Role> {
    const role = await this.roleRepository.findByIdAndWorkspace(
      id,
      workspaceId,
    );
    if (!role) {
      throw AppError.notFound(t("role.notFound"));
    }
    return role;
  }

  private async ensureUniqueName(
    workspaceId: string,
    name: string,
    excludeId?: string,
  ): Promise<void> {
    if (await this.roleRepository.existsByName(workspaceId, name, excludeId)) {
      throw AppError.conflict(t("role.nameExists"));
    }
  }

  private toRoleItem(role: Role, assignmentCount = 0): RoleItem {
    return { ...role, assignmentCount };
  }

  private async countAssignments(roleId: string): Promise<number> {
    const counts = await this.roleAssignmentRepository.countActiveByRoles([
      roleId,
    ]);
    return counts.get(roleId) ?? 0;
  }

  public async getRoles(
    workspaceId: string,
    userId: string,
    userRole: string,
    query: RoleQueryDto,
  ): Promise<{
    data: RoleItem[];
    total: number;
    page: number;
    limit: number;
    totalPages: number;
  }> {
    const qb = this.roleRepository
      .createQueryBuilder("role")
      .where("role.workspaceId = :workspaceId", { workspaceId });

    QueryHelper.applySearch(qb, query.search, ROLE_SEARCH_FIELDS);

    if (query.isActive !== undefined) {
      qb.andWhere("role.isActive = :isActive", { isActive: query.isActive });
    }

    if (query.inUse !== undefined) {
      qb.andWhere(
        query.inUse
          ? ACTIVE_ASSIGNMENT_EXISTS_SQL
          : `NOT ${ACTIVE_ASSIGNMENT_EXISTS_SQL}`,
      );
    }

    if (query.modules && query.modules.length > 0) {
      qb.andWhere(
        new Brackets((subQb) => {
          query.modules!.forEach((moduleName, index) => {
            const paramKey = `permModule_${index}`;
            const condition = `EXISTS (
              SELECT 1
              FROM jsonb_each_text(COALESCE(role.permissions -> :${paramKey}, '{}'::jsonb)) kv
              WHERE kv.value = 'true'
            )`;
            if (index === 0) {
              subQb.where(condition, { [paramKey]: moduleName });
            } else {
              subQb.orWhere(condition, { [paramKey]: moduleName });
            }
          });
        }),
      );
    }

    const parsedSorts = QueryHelper.parseSort(
      query.sort,
      query.sortBy
        ? [{ field: query.sortBy, order: query.sortOrder }]
        : undefined,
    );
    const sortsByAssignmentCount = parsedSorts.some(
      (s) => s.field === "assignmentCount",
    );
    if (sortsByAssignmentCount) {
      qb.addSelect(ACTIVE_ASSIGNMENT_COUNT_SQL, "assignment_count");
    }

    QueryHelper.applySorting(
      qb,
      parsedSorts,
      ROLE_SORT_MAP,
      {},
      { field: "role.createdAt", order: "DESC" },
    );
    if (sortsByAssignmentCount) {
      qb.addOrderBy("role.createdAt", "DESC");
    }

    const paginated = await QueryHelper.paginate(
      qb,
      query.page,
      query.limit,
      query.all,
    );

    const counts = await this.roleAssignmentRepository.countActiveByRoles(
      paginated.data.map((role) => role.id),
    );

    return {
      ...paginated,
      data: paginated.data.map((role) =>
        this.toRoleItem(role, counts.get(role.id) ?? 0),
      ),
    };
  }

  public async getRoleById(
    workspaceId: string,
    id: string,
    userId: string,
    userRole: string,
  ): Promise<RoleItem> {
    const role = await this.getRoleOrFail(workspaceId, id);
    return this.toRoleItem(role, await this.countAssignments(role.id));
  }

  public async createRole(
    workspaceId: string,
    userId: string,
    userRole: string,
    dto: CreateRoleDto,
  ): Promise<RoleItem> {
    await this.ensureUniqueName(workspaceId, dto.name);

    const role = this.roleRepository.create({
      workspaceId,
      name: dto.name,
      description: dto.description ?? null,
      permissions: dto.permissions,
      isActive: dto.isActive ?? true,
    });
    const savedRole = await this.roleRepository.save(role);

    this.realtimeService.emit(Rooms.workspace(workspaceId), {
      entity: RealtimeEntity.ROLE,
      action: RealtimeAction.CREATED,
      id: savedRole.id,
      workspaceId,
      version: savedRole.updatedAt,
    });

    return this.toRoleItem(savedRole);
  }

  public async updateRole(
    workspaceId: string,
    id: string,
    userId: string,
    userRole: string,
    dto: UpdateRoleDto,
  ): Promise<RoleItem> {
    const role = await this.getRoleOrFail(workspaceId, id);

    const isActiveChanged =
      dto.isActive !== undefined && dto.isActive !== role.isActive;
    const isDeactivating = isActiveChanged && dto.isActive === false;

    if (isDeactivating && !dto.force) {
      const holders = await this.roleAssignmentRepository.listByWorkspace(
        workspaceId,
        { roleId: role.id },
      );
      if (holders.length > 0) {
        throw AppError.conflict(t("role.inUse", { count: holders.length }), {
          code: "ROLE_IN_USE",
          holders: await this.groupHolders(holders),
        });
      }
    }

    if (dto.name !== undefined && dto.name !== role.name) {
      await this.ensureUniqueName(workspaceId, dto.name, role.id);
      role.name = dto.name;
    }
    if (dto.description !== undefined) {
      role.description = dto.description ?? null;
    }
    if (dto.permissions !== undefined) {
      role.permissions = dto.permissions;
    }
    if (dto.isActive !== undefined) {
      role.isActive = dto.isActive;
    }

    const affectedUserIds: string[] = [];
    const savedRole = await AppDataSource.transaction(async (manager) => {
      const saved = await manager.save(Role, role);
      if (dto.permissions !== undefined || isActiveChanged) {
        const assignments = await manager.findBy(RoleAssignment, {
          roleId: saved.id,
        });
        for (const assignment of assignments) {
          if (dto.permissions !== undefined) {
            assignment.permissions = syncAssignmentWithRole(
              assignment.permissions,
              saved.permissions,
            );
          }
          affectedUserIds.push(assignment.userId);
        }
        if (dto.permissions !== undefined && assignments.length > 0) {
          await manager.save(RoleAssignment, assignments);
        }
      }
      return saved;
    });

    await this.realtimeService.notifyPermissionChanged(
      affectedUserIds,
      workspaceId,
    );

    this.realtimeService.emit(Rooms.workspace(workspaceId), {
      entity: RealtimeEntity.ROLE,
      action: RealtimeAction.UPDATED,
      id: savedRole.id,
      workspaceId,
      version: savedRole.updatedAt,
    });

    return this.toRoleItem(
      savedRole,
      await this.countAssignments(savedRole.id),
    );
  }

  public async deleteRole(
    workspaceId: string,
    id: string,
    userId: string,
    userRole: string,
    force = false,
  ): Promise<DeleteRoleResult> {
    const role = await this.getRoleOrFail(workspaceId, id);

    const holders = await this.roleAssignmentRepository.listByWorkspace(
      workspaceId,
      { roleId: role.id },
    );

    if (holders.length > 0 && !force) {
      throw AppError.conflict(t("role.inUse", { count: holders.length }), {
        code: "ROLE_IN_USE",
        holders: await this.groupHolders(holders),
      });
    }

    await AppDataSource.transaction(async (manager) => {
      await manager.softRemove(Role, role);
      if (holders.length > 0) {
        const assignments = await manager.findBy(RoleAssignment, {
          id: In(holders.map((holder) => holder.id)),
        });
        await manager.softRemove(RoleAssignment, assignments);
      }
    });

    await this.permissionQueue.cancel(
      holders.filter((holder) => !holder.isPrimary).map((holder) => holder.id),
    );
    await this.realtimeService.notifyPermissionChanged(
      holders.map((holder) => holder.userId),
      workspaceId,
    );

    this.realtimeService.emit(Rooms.workspace(workspaceId), {
      entity: RealtimeEntity.ROLE,
      action: RealtimeAction.DELETED,
      id: role.id,
      workspaceId,
    });

    return {
      revokedCount: holders.length,
      primaryRevokedCount: holders.filter((holder) => holder.isPrimary).length,
    };
  }

  private async groupHolders(holders: RoleAssignment[]): Promise<{
    primary: RoleHolderBrief[];
    temporary: TemporaryRoleHolderBrief[];
  }> {
    const toBrief = (holder: RoleAssignment): RoleHolderBrief => ({
      userId: holder.userId,
      fullName: holder.user.fullName,
      email: holder.user.email,
    });

    const temporaryHolders = holders.filter((holder) => !holder.isPrimary);
    const staffs = await this.workspaceStaffRepository.findByUserIds(
      temporaryHolders.map((holder) => holder.userId),
    );
    const homeByUser = new Map(
      staffs.map((staff) => [
        staff.userId,
        { id: staff.workspace.id, name: staff.workspace.name },
      ]),
    );

    return {
      primary: holders.filter((holder) => holder.isPrimary).map(toBrief),
      temporary: temporaryHolders.map((holder) => ({
        ...toBrief(holder),
        homeWorkspace: homeByUser.get(holder.userId) ?? null,
        startsAt: holder.startsAt,
        expiresAt: holder.expiresAt,
      })),
    };
  }
}
