import { injectable } from "tsyringe";
import crypto from "node:crypto";
import argon2 from "argon2";
import {
  Gender,
  StaffEmploymentStatus,
  UserRole,
} from "../../utils/constanst.js";
import { AppError } from "../../utils/appError.js";
import { t } from "../../utils/i18n.js";
import { FilterSchema, QueryHelper } from "../../utils/queryHelper.js";
import { AppDataSource } from "../../config/data-source.js";
import { EntityManager } from "typeorm";
import { User } from "../../entities/user.js";
import { Workspace } from "../../entities/workspace.js";
import { WorkspaceStaff } from "../../entities/workspaceStaff.js";
import { Role } from "../../entities/role.js";
import { RoleAssignment } from "../../entities/roleAssignment.js";
import { UserRepository } from "../../repositories/userRepository.js";
import { WorkspaceRepository } from "../../repositories/workspaceRepository.js";
import { WorkspaceStaffRepository } from "../../repositories/workspaceStaffRepository.js";
import { RoleRepository } from "../../repositories/roleRepository.js";
import { RoleAssignmentRepository } from "../../repositories/roleAssignmentRepository.js";
import { buildAssignmentPermissions } from "../../utils/permission.js";
import { PermissionQueue } from "../../queues/permission/permissionQueue.js";
import { MailQueue } from "../../queues/mail/mailQueue.js";
import { AuthService } from "../auth/authService.js";
import { RealtimeService } from "../../realtime/realtimeService.js";
import { NotificationService } from "../notification/notificationService.js";
import { Rooms } from "../../realtime/realtimeRooms.js";
import {
  RealtimeAction,
  RealtimeEntity,
} from "../../realtime/realtimeTypes.js";
import {
  CreateStaffDto,
  StaffQueryDto,
  UpdateStaffDto,
} from "./staffSchema.js";

export interface StaffItem {
  id: string;
  workspaceId: string;
  userId: string;
  email: string;
  fullName: string | null;
  phoneNumber: string | null;
  avatarUrl: string | null;
  gender: Gender;
  birthday: string | null;
  isActive: boolean;
  isEmailVerified: boolean;
  role: UserRole;
  staffCode: string;
  joinedAt: string;
  employeeStatus: StaffEmploymentStatus;
  notes: string | null;
  lastLoginAt: Date | null;
  primaryRole: PrimaryRoleBrief | null;
  createdAt: Date;
  updatedAt: Date;
}

type PrimaryRoleBrief = { id: string; name: string; isActive: boolean };

const STAFF_SEARCH_FIELDS = [
  "staff.staffCode",
  "user.fullName",
  "user.email",
  "user.phoneNumber",
];

const STAFF_FILTER_SCHEMA: FilterSchema<StaffQueryDto> = {
  isActive: { operator: "eq", field: "user.isActive" },
  isEmailVerified: { operator: "eq", field: "user.isEmailVerified" },
  gender: { operator: "eq", field: "user.gender" },
  employeeStatus: { operator: "eq", field: "staff.employeeStatus" },
};

const STAFF_SORT_MAP: Record<string, string> = {
  createdAt: "staff.createdAt",
  updatedAt: "staff.updatedAt",
  staffCode: "staff.staffCode",
  joinedAt: "staff.joinedAt",
  fullName: "user.fullName",
  email: "user.email",
};

@injectable()
export class StaffService {
  constructor(
    private staffRepository: WorkspaceStaffRepository,
    private workspaceRepository: WorkspaceRepository,
    private userRepository: UserRepository,
    private mailQueue: MailQueue,
    private authService: AuthService,
    private realtimeService: RealtimeService,
    private roleRepository: RoleRepository,
    private roleAssignmentRepository: RoleAssignmentRepository,
    private permissionQueue: PermissionQueue,
    private notificationService: NotificationService,
  ) {}

  private async getRoleOrFail(
    workspaceId: string,
    roleId: string,
  ): Promise<Role> {
    const role = await this.roleRepository.findByIdAndWorkspace(
      roleId,
      workspaceId,
    );
    if (!role) {
      throw AppError.notFound(t("role.notFound"));
    }
    if (!role.isActive) {
      throw AppError.badRequest(t("role.inactiveCannotAssign"));
    }
    return role;
  }

  /** userId → vai trò chính. */
  private async findPrimaryRoles(
    userIds: string[],
  ): Promise<Map<string, PrimaryRoleBrief>> {
    const assignments =
      await this.roleAssignmentRepository.findPrimaryByUsers(userIds);
    return new Map(
      assignments.map((assignment) => [
        assignment.userId,
        {
          id: assignment.role.id,
          name: assignment.role.name,
          isActive: assignment.role.isActive,
        },
      ]),
    );
  }

  private createPrimaryAssignment(
    manager: EntityManager,
    userId: string,
    role: Role,
  ): Promise<RoleAssignment> {
    return manager.save(
      RoleAssignment,
      manager.create(RoleAssignment, {
        userId,
        roleId: role.id,
        isPrimary: true,
        permissions: buildAssignmentPermissions(role.permissions),
      }),
    );
  }

  private async getWorkspaceOrFail(workspaceId: string): Promise<Workspace> {
    const workspace = await this.workspaceRepository.findOneBy({
      id: workspaceId,
    });

    if (!workspace) {
      throw AppError.notFound(t("workspace.notFound"));
    }

    return workspace;
  }

  private assertCanAssignRole(
    workspace: Workspace,
    userId: string,
    userRole: string,
  ): void {
    if (userRole !== UserRole.ADMIN && workspace.userId !== userId) {
      throw AppError.forbidden(t("permission.forbidden"));
    }
  }

  private assertNotSelf(staff: WorkspaceStaff, userId: string): void {
    if (staff.userId === userId) {
      throw AppError.forbidden(t("staff.cannotModifySelf"));
    }
  }

  private toStaffItem(
    staff: WorkspaceStaff,
    primaryRole: PrimaryRoleBrief | null = null,
  ): StaffItem {
    const user = staff.user;
    return {
      id: staff.id,
      workspaceId: staff.workspaceId,
      userId: staff.userId,
      email: user.email,
      fullName: user.fullName,
      phoneNumber: user.phoneNumber,
      avatarUrl: user.avatarUrl,
      gender: user.gender,
      birthday: user.birthday,
      isActive: user.isActive,
      isEmailVerified: user.isEmailVerified,
      role: user.role,
      staffCode: staff.staffCode,
      joinedAt: staff.joinedAt,
      employeeStatus: staff.employeeStatus,
      notes: staff.notes,
      lastLoginAt: user.lastLoginAt,
      primaryRole,
      createdAt: staff.createdAt,
      updatedAt:
        user.updatedAt > staff.updatedAt ? user.updatedAt : staff.updatedAt,
    };
  }

  private generateTemporaryPassword(): string {
    // 12 bytes -> 16 ký tự base64url, đủ mạnh cho mật khẩu tạm.
    return crypto.randomBytes(12).toString("base64url");
  }

  private todayDateString(): string {
    return new Intl.DateTimeFormat("en-CA", {
      timeZone: "Asia/Ho_Chi_Minh",
    }).format(new Date());
  }

  public async getStaffs(
    workspaceId: string,
    userId: string,
    userRole: string,
    query: StaffQueryDto,
  ): Promise<{
    data: StaffItem[];
    total: number;
    page: number;
    limit: number;
    totalPages: number;
  }> {
    const qb = this.staffRepository
      .createQueryBuilder("staff")
      .innerJoinAndSelect("staff.user", "user")
      .where("staff.workspaceId = :workspaceId", { workspaceId });

    QueryHelper.applySearch(qb, query.search, STAFF_SEARCH_FIELDS);
    QueryHelper.applyFilters(qb, query, STAFF_FILTER_SCHEMA);

    if (query.hasLoggedIn === true) {
      qb.andWhere("user.lastLoginAt IS NOT NULL");
    } else if (query.hasLoggedIn === false) {
      qb.andWhere("user.lastLoginAt IS NULL");
    }

    QueryHelper.applySorting(
      qb,
      QueryHelper.parseSort(
        query.sort,
        query.sortBy
          ? [{ field: query.sortBy, order: query.sortOrder }]
          : undefined,
      ),
      STAFF_SORT_MAP,
      {},
      { field: "staff.createdAt", order: "DESC" },
    );

    const paginated = await QueryHelper.paginate(
      qb,
      query.page,
      query.limit,
      query.all,
    );

    const primaryRoles = await this.findPrimaryRoles(
      paginated.data.map((staff) => staff.userId),
    );

    return {
      ...paginated,
      data: paginated.data.map((staff) =>
        this.toStaffItem(staff, primaryRoles.get(staff.userId) ?? null),
      ),
    };
  }

  public async getStaffById(
    workspaceId: string,
    id: string,
    userId: string,
    userRole: string,
  ): Promise<StaffItem> {
    const staff = await this.staffRepository.findByIdAndWorkspace(
      id,
      workspaceId,
    );
    if (!staff) {
      throw AppError.notFound(t("staff.notFound"));
    }

    const primaryRoles = await this.findPrimaryRoles([staff.userId]);
    return this.toStaffItem(staff, primaryRoles.get(staff.userId) ?? null);
  }

  public async createStaff(
    workspaceId: string,
    userId: string,
    userRole: string,
    dto: CreateStaffDto,
  ): Promise<StaffItem> {
    const workspace = await this.getWorkspaceOrFail(workspaceId);
    if (dto.roleId) {
      this.assertCanAssignRole(workspace, userId, userRole);
    }

    const normalizedEmail = dto.email.trim().toLowerCase();
    const existingUser = await this.userRepository.findOneBy({
      email: normalizedEmail,
    });
    if (existingUser) {
      throw AppError.conflict(t("staff.emailAlreadyExists"));
    }

    const role = dto.roleId
      ? await this.getRoleOrFail(workspaceId, dto.roleId)
      : null;

    const temporaryPassword = this.generateTemporaryPassword();
    const hashedPassword = await argon2.hash(temporaryPassword);
    const staffCode = await this.staffRepository.generateStaffCode(
      workspaceId,
      workspace.code,
    );

    const savedStaff = await AppDataSource.transaction(async (manager) => {
      const user = manager.create(User, {
        email: normalizedEmail,
        password: hashedPassword,
        fullName: dto.fullName,
        phoneNumber: dto.phoneNumber ?? null,
        avatarUrl: dto.avatarUrl ?? null,
        gender: dto.gender ?? Gender.MALE,
        birthday: dto.birthday ?? null,
        role: UserRole.STAFF,
        isActive: true,
        isEmailVerified: false,
      });
      const savedUser = await manager.save(User, user);

      const staff = manager.create(WorkspaceStaff, {
        workspaceId,
        userId: savedUser.id,
        staffCode,
        joinedAt: dto.joinedAt ?? this.todayDateString(),
        employeeStatus: dto.employeeStatus ?? StaffEmploymentStatus.ACTIVE,
        notes: dto.notes ?? null,
      });
      const created = await manager.save(WorkspaceStaff, staff);
      created.user = savedUser;

      if (role) {
        await this.createPrimaryAssignment(manager, savedUser.id, role);
      }

      return created;
    });

    try {
      await this.mailQueue.addSendStaffCredentialsJob({
        to: savedStaff.user.email,
        password: temporaryPassword,
        fullName: savedStaff.user.fullName,
        workspaceName: workspace.name,
      });
    } catch (error) {
      console.error(
        "[StaffService] Failed to enqueue staff credentials email:",
        error,
      );
    }

    this.realtimeService.emit(Rooms.workspace(workspaceId), {
      entity: RealtimeEntity.STAFF,
      action: RealtimeAction.CREATED,
      id: savedStaff.id,
      workspaceId,
      version: savedStaff.updatedAt,
    });
    await this.notificationService.notify({
      type: "staff.created",
      to: { workspace: workspaceId, except: [savedStaff.userId] },
      workspaceId,
      entityId: savedStaff.id,
      params: {
        staffName: dto.fullName,
        workspaceName: workspace.name,
      },
    });

    return this.toStaffItem(
      savedStaff,
      role ? { id: role.id, name: role.name, isActive: role.isActive } : null,
    );
  }

  public async updateStaff(
    workspaceId: string,
    id: string,
    userId: string,
    userRole: string,
    dto: UpdateStaffDto,
  ): Promise<StaffItem> {
    const workspace = await this.getWorkspaceOrFail(workspaceId);

    const staff = await this.staffRepository.findByIdAndWorkspace(
      id,
      workspaceId,
    );
    if (!staff) {
      throw AppError.notFound(t("staff.notFound"));
    }
    this.assertNotSelf(staff, userId);

    // Đổi vai trò chính: kiểm tra trước khi ghi bất kỳ dữ liệu nào.
    const currentPrimary =
      dto.roleId !== undefined
        ? await this.roleAssignmentRepository.findOneBy({
            userId: staff.userId,
            isPrimary: true,
          })
        : null;
    const isPrimaryRoleChanged =
      dto.roleId !== undefined &&
      (currentPrimary?.roleId ?? null) !== (dto.roleId ?? null);
    if (isPrimaryRoleChanged) {
      this.assertCanAssignRole(workspace, userId, userRole);
    }
    const newPrimaryRole =
      isPrimaryRoleChanged && dto.roleId
        ? await this.getRoleOrFail(workspaceId, dto.roleId)
        : null;

    const user = staff.user;

    if (dto.fullName !== undefined) user.fullName = dto.fullName;
    if (dto.phoneNumber !== undefined) {
      user.phoneNumber = dto.phoneNumber ?? null;
    }
    if (dto.avatarUrl !== undefined) user.avatarUrl = dto.avatarUrl ?? null;
    if (dto.gender !== undefined) user.gender = dto.gender;
    if (dto.birthday !== undefined) user.birthday = dto.birthday ?? null;
    if (dto.isActive !== undefined) user.isActive = dto.isActive;

    const previousEmployeeStatus = staff.employeeStatus;
    if (dto.joinedAt !== undefined) {
      staff.joinedAt = dto.joinedAt ?? staff.joinedAt;
    }
    if (dto.employeeStatus !== undefined) {
      staff.employeeStatus = dto.employeeStatus;
    }
    if (dto.notes !== undefined) staff.notes = dto.notes ?? null;

    const savedUser = await this.userRepository.save(user);
    const savedStaff = await this.staffRepository.save(staff);

    // Quyền chỉnh riêng của vai trò cũ không mang sang vai trò mới.
    if (isPrimaryRoleChanged) {
      await AppDataSource.transaction(async (manager) => {
        if (currentPrimary) {
          await manager.softRemove(RoleAssignment, currentPrimary);
        }
        if (newPrimaryRole) {
          await this.createPrimaryAssignment(
            manager,
            savedUser.id,
            newPrimaryRole,
          );
        }
      });
    }

    const isEmployeeStatusChanged =
      dto.employeeStatus !== undefined &&
      savedStaff.employeeStatus !== previousEmployeeStatus;
    if (isPrimaryRoleChanged || isEmployeeStatusChanged) {
      await this.realtimeService.notifyPermissionChanged(
        [savedUser.id],
        workspaceId,
      );
    }

    if (dto.isActive === false) {
      await this.authService.revokeUserSessions(savedUser.id);
    }

    staff.user = savedUser;

    this.realtimeService.emit(Rooms.workspace(workspaceId), {
      entity: RealtimeEntity.STAFF,
      action: RealtimeAction.UPDATED,
      id: staff.id,
      workspaceId,
      version: savedUser.updatedAt,
    });

    const primaryRoles = await this.findPrimaryRoles([savedUser.id]);
    return this.toStaffItem(staff, primaryRoles.get(savedUser.id) ?? null);
  }

  public async deleteStaff(
    workspaceId: string,
    id: string,
    userId: string,
    userRole: string,
  ): Promise<boolean> {
    const staff = await this.staffRepository.findByIdAndWorkspace(
      id,
      workspaceId,
    );
    if (!staff) {
      throw AppError.notFound(t("staff.notFound"));
    }
    this.assertNotSelf(staff, userId);

    // Xoá mềm nhân sự + thu hồi (xoá mềm) mọi vai trò của user trong workspace cùng transaction.
    const revokedIds = await AppDataSource.transaction(async (manager) => {
      await manager.softRemove(WorkspaceStaff, staff);
      const assignments = await manager
        .createQueryBuilder(RoleAssignment, "assignment")
        .innerJoin("assignment.role", "role")
        .where("assignment.userId = :userId", { userId: staff.userId })
        .andWhere("role.workspaceId = :workspaceId", { workspaceId })
        .getMany();
      if (assignments.length > 0) {
        await manager.softRemove(RoleAssignment, assignments);
      }
      return assignments.map((assignment) => assignment.id);
    });

    await this.permissionQueue.cancel(revokedIds);
    await this.realtimeService.notifyPermissionChanged(
      [staff.userId],
      workspaceId,
    );

    const remainingMemberships = await this.staffRepository.countBy({
      userId: staff.userId,
    });

    if (remainingMemberships === 0) {
      const user = await this.userRepository.findOneBy({ id: staff.userId });
      if (user && user.role === UserRole.STAFF) {
        user.isActive = false;
        await this.userRepository.save(user);
        await this.authService.revokeUserSessions(user.id);
      }
    }

    this.realtimeService.emit(Rooms.workspace(workspaceId), {
      entity: RealtimeEntity.STAFF,
      action: RealtimeAction.DELETED,
      id: staff.id,
      workspaceId,
    });

    return true;
  }
}
