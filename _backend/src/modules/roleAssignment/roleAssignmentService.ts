import { injectable } from "tsyringe";
import { AppDataSource } from "../../config/data-source.js";
import { RoleAssignment } from "../../entities/roleAssignment.js";
import { Workspace } from "../../entities/workspace.js";
import { RoleAssignmentRepository } from "../../repositories/roleAssignmentRepository.js";
import { RoleRepository } from "../../repositories/roleRepository.js";
import { WorkspaceRepository } from "../../repositories/workspaceRepository.js";
import { WorkspaceStaffRepository } from "../../repositories/workspaceStaffRepository.js";
import { PermissionService } from "../../services/permissionService.js";
import { PermissionQueue } from "../../queues/permission/permissionQueue.js";
import { NotificationService } from "../notification/notificationService.js";
import { Rooms } from "../../realtime/realtimeRooms.js";
import { RealtimeService } from "../../realtime/realtimeService.js";
import {
  RealtimeAction,
  RealtimeEntity,
} from "../../realtime/realtimeTypes.js";
import { UserRole } from "../../utils/constanst.js";
import { AppError } from "../../utils/appError.js";
import { t } from "../../utils/i18n.js";
import {
  buildAssignmentPermissions,
  type AssignmentPermissions,
  type PermissionKey,
  type RolePermissions,
} from "../../utils/permission.js";
import {
  CreateRoleAssignmentDto,
  RoleAssignmentQueryDto,
  UpdateRoleAssignmentDto,
} from "./roleAssignmentSchema.js";

interface WorkspaceBrief {
  id: string;
  name: string;
  code: string;
}

export interface RoleAssignmentItem {
  id: string;
  isPrimary: boolean;
  status: "upcoming" | "active";
  startsAt: Date;
  expiresAt: Date | null;
  note: string | null;
  role: {
    id: string;
    name: string;
    isActive: boolean;
    permissions: RolePermissions;
  };
  workspace: WorkspaceBrief;
  permissions: AssignmentPermissions;
}

export interface RoleHolderItem extends RoleAssignmentItem {
  user: {
    id: string;
    fullName: string | null;
    email: string;
    staffId: string | null;
    homeWorkspace: WorkspaceBrief | null;
  };
}

export interface StaffRoleAssignments {
  effective: { workspace: WorkspaceBrief; permissions: PermissionKey[] }[];
  assignments: RoleAssignmentItem[];
}

@injectable()
export class RoleAssignmentService {
  constructor(
    private roleAssignmentRepository: RoleAssignmentRepository,
    private workspaceRepository: WorkspaceRepository,
    private workspaceStaffRepository: WorkspaceStaffRepository,
    private permissionService: PermissionService,
    private roleRepository: RoleRepository,
    private realtimeService: RealtimeService,
    private permissionQueue: PermissionQueue,
    private notificationService: NotificationService,
  ) {}

  /** Báo cho người được gán, và cho mọi người ở khu trọ vì danh sách người vừa đổi. */
  private async notifyAssignmentChanged(
    { userId, roleId }: RoleAssignment,
    workspaceId: string,
  ): Promise<void> {
    await this.realtimeService.notifyPermissionChanged([userId], workspaceId);
    this.realtimeService.emit(Rooms.workspace(workspaceId), {
      entity: RealtimeEntity.ROLE,
      action: RealtimeAction.UPDATED,
      id: roleId,
      workspaceId,
    });
  }

  /** R4: vai trò tạm phải kết thúc sau khi bắt đầu và sau thời điểm hiện tại. */
  private assertValidPeriod(startsAt: Date, expiresAt: Date): void {
    if (
      expiresAt.getTime() <= startsAt.getTime() ||
      expiresAt.getTime() <= Date.now()
    ) {
      throw AppError.badRequest(t("roleAssignment.invalidPeriod"));
    }
  }

  private async assertWorkspaceOwner(
    workspaceId: string,
    userId: string,
    userRole: string,
  ): Promise<Workspace> {
    const workspace = await this.workspaceRepository.findOneBy({
      id: workspaceId,
    });

    if (!workspace) {
      throw AppError.notFound(t("workspace.notFound"));
    }

    if (userRole !== UserRole.ADMIN && workspace.userId !== userId) {
      throw AppError.forbidden(t("workspace.forbidden"));
    }

    return workspace;
  }

  private toWorkspaceBrief(workspace: Workspace): WorkspaceBrief {
    return { id: workspace.id, name: workspace.name, code: workspace.code };
  }

  private toItem(assignment: RoleAssignment): RoleAssignmentItem {
    const { role } = assignment;
    return {
      id: assignment.id,
      isPrimary: assignment.isPrimary,
      status:
        assignment.startsAt.getTime() > Date.now() ? "upcoming" : "active",
      startsAt: assignment.startsAt,
      expiresAt: assignment.expiresAt,
      note: assignment.note,
      role: {
        id: role.id,
        name: role.name,
        isActive: role.isActive,
        permissions: role.permissions,
      },
      workspace: this.toWorkspaceBrief(role.workspace),
      permissions: assignment.permissions,
    };
  }

  /** Tab "Vai trò & quyền" của 1 nhân sự (`:workspaceId` = workspace gốc của nhân sự). */
  public async getStaffRoleAssignments(
    workspaceId: string,
    staffId: string,
    userId: string,
    userRole: string,
  ): Promise<StaffRoleAssignments> {
    const workspace = await this.assertWorkspaceOwner(
      workspaceId,
      userId,
      userRole,
    );

    const staff = await this.workspaceStaffRepository.findByIdAndWorkspace(
      staffId,
      workspaceId,
    );
    if (!staff) {
      throw AppError.notFound(t("staff.notFound"));
    }

    const [assignments, permissionMap] = await Promise.all([
      this.roleAssignmentRepository.listByUserForOwner(
        staff.userId,
        workspace.userId,
      ),
      this.permissionService.getUserPermissions(staff.userId),
    ]);

    // Chính → tạm cùng workspace gốc → tạm workspace khác (SQL đã sắp isPrimary, startsAt).
    const items = assignments
      .map((assignment) => this.toItem(assignment))
      .sort(
        (a, b) =>
          Number(b.isPrimary) - Number(a.isPrimary) ||
          Number(a.workspace.id !== workspaceId) -
            Number(b.workspace.id !== workspaceId),
      );

    // Chỉ giữ workspace của chủ trọ hiện tại (đều có trong assignments) và có ít nhất 1 quyền.
    const workspaces = new Map(
      items.map((item) => [item.workspace.id, item.workspace]),
    );
    const effective = [...workspaces.values()]
      .map((ws) => ({ workspace: ws, permissions: permissionMap[ws.id] ?? [] }))
      .filter((entry) => entry.permissions.length > 0);

    return { effective, assignments: items };
  }

  private async getAssignmentOrFail(
    workspaceId: string,
    id: string,
  ): Promise<RoleAssignment> {
    const assignment = await this.roleAssignmentRepository.findByIdAndWorkspace(
      id,
      workspaceId,
    );
    if (!assignment) {
      throw AppError.notFound(t("roleAssignment.notFound"));
    }
    return assignment;
  }

  public async getRoleAssignmentById(
    workspaceId: string,
    id: string,
    userId: string,
    userRole: string,
  ): Promise<RoleAssignmentItem> {
    await this.assertWorkspaceOwner(workspaceId, userId, userRole);
    return this.toItem(await this.getAssignmentOrFail(workspaceId, id));
  }

  public async updateRoleAssignment(
    workspaceId: string,
    id: string,
    userId: string,
    userRole: string,
    dto: UpdateRoleAssignmentDto,
  ): Promise<RoleAssignmentItem> {
    await this.assertWorkspaceOwner(workspaceId, userId, userRole);
    const assignment = await this.getAssignmentOrFail(workspaceId, id);

    // Đổi thời hạn: chỉ vai trò tạm (R5).
    const isPeriodChanged =
      dto.startsAt !== undefined || dto.expiresAt !== undefined;
    if (isPeriodChanged) {
      if (assignment.isPrimary) {
        throw AppError.badRequest(t("roleAssignment.primaryNotAllowed"));
      }
      const startsAt = dto.startsAt
        ? new Date(dto.startsAt)
        : assignment.startsAt;
      const expiresAt = dto.expiresAt
        ? new Date(dto.expiresAt)
        : (assignment.expiresAt as Date);
      this.assertValidPeriod(startsAt, expiresAt);
      assignment.startsAt = startsAt;
      assignment.expiresAt = expiresAt;
    }

    if (dto.permissions) {
      assignment.permissions = buildAssignmentPermissions(
        assignment.role.permissions,
        dto.permissions,
      );
    }
    if (dto.note !== undefined) assignment.note = dto.note ?? null;

    await this.roleAssignmentRepository.save(assignment);
    if (isPeriodChanged) {
      await this.permissionQueue.schedule(assignment, workspaceId);
    }
    await this.notifyAssignmentChanged(assignment, workspaceId);

    return this.toItem(assignment);
  }

  /** Gán vai trò tạm cho nhân sự cùng workspace hoặc workspace khác cùng chủ trọ. */
  public async createRoleAssignment(
    workspaceId: string,
    userId: string,
    userRole: string,
    dto: CreateRoleAssignmentDto,
  ): Promise<RoleAssignmentItem> {
    const workspace = await this.assertWorkspaceOwner(
      workspaceId,
      userId,
      userRole,
    );

    // R1
    const role = await this.roleRepository.findByIdAndWorkspace(
      dto.roleId,
      workspaceId,
    );
    if (!role) {
      throw AppError.notFound(t("role.notFound"));
    }
    if (!role.isActive) {
      throw AppError.badRequest(t("role.inactiveCannotAssign"));
    }

    // R6
    if (dto.userId === workspace.userId) {
      throw AppError.badRequest(t("roleAssignment.ownerNotAllowed"));
    }

    // R2: nhân sự (chưa xoá) của 1 workspace cùng chủ trọ.
    const staffs = await this.workspaceStaffRepository.findByUserIds([
      dto.userId,
    ]);
    if (!staffs.some((staff) => staff.workspace.userId === workspace.userId)) {
      throw AppError.forbidden(t("roleAssignment.userNotInOwnerScope"));
    }

    // R4
    const startsAt = dto.startsAt ? new Date(dto.startsAt) : new Date();
    const expiresAt = new Date(dto.expiresAt);
    this.assertValidPeriod(startsAt, expiresAt);

    // R3: đang giữ (kể cả là vai trò chính) → trùng.
    const holding = await this.roleAssignmentRepository.listByWorkspace(
      workspaceId,
      { roleId: role.id, userId: dto.userId },
    );
    if (holding.length > 0) {
      throw AppError.conflict(t("roleAssignment.duplicated"));
    }

    const saved = await AppDataSource.transaction(async (manager) => {
      // Assignment cùng vai trò đã hết hạn nhưng chưa xoá mềm sẽ chặn unique
      // index (userId, roleId) → thu hồi trước khi gán lại.
      const expired = await manager.findBy(RoleAssignment, {
        userId: dto.userId,
        roleId: role.id,
      });
      if (expired.length > 0) {
        await manager.softRemove(RoleAssignment, expired);
      }

      return manager.save(
        RoleAssignment,
        manager.create(RoleAssignment, {
          userId: dto.userId,
          roleId: role.id,
          isPrimary: false,
          permissions: buildAssignmentPermissions(
            role.permissions,
            dto.permissions,
          ),
          startsAt,
          expiresAt,
          note: dto.note ?? null,
        }),
      );
    });

    await this.permissionQueue.schedule(saved, workspaceId);
    await this.notifyAssignmentChanged(saved, workspaceId);
    await this.notificationService.notify({
      type: "roleAssignment.assigned",
      to: { users: [saved.userId] },
      workspaceId,
      entityId: saved.id,
      params: { roleName: role.name, workspaceName: workspace.name },
    });

    return this.toItem(await this.getAssignmentOrFail(workspaceId, saved.id));
  }

  /** Thu hồi vai trò tạm (vai trò chính đổi / bỏ qua form nhân sự). */
  public async revokeRoleAssignment(
    workspaceId: string,
    id: string,
    userId: string,
    userRole: string,
  ): Promise<void> {
    await this.assertWorkspaceOwner(workspaceId, userId, userRole);
    const assignment = await this.getAssignmentOrFail(workspaceId, id);

    if (assignment.isPrimary) {
      throw AppError.badRequest(t("roleAssignment.primaryNotAllowed"));
    }

    await this.roleAssignmentRepository.softRemove(assignment);
    await this.permissionQueue.cancel([assignment.id]);
    await this.notifyAssignmentChanged(assignment, workspaceId);
  }

  public async resetRoleAssignment(
    workspaceId: string,
    id: string,
    userId: string,
    userRole: string,
  ): Promise<RoleAssignmentItem> {
    await this.assertWorkspaceOwner(workspaceId, userId, userRole);
    const assignment = await this.getAssignmentOrFail(workspaceId, id);

    assignment.permissions = buildAssignmentPermissions(
      assignment.role.permissions,
    );
    await this.roleAssignmentRepository.save(assignment);
    await this.realtimeService.notifyPermissionChanged(
      [assignment.userId],
      workspaceId,
    );

    return this.toItem(assignment);
  }

  /** Ai đang giữ vai trò của workspace này (dùng cho chi tiết vai trò). */
  public async getRoleAssignments(
    workspaceId: string,
    userId: string,
    userRole: string,
    query: RoleAssignmentQueryDto,
  ): Promise<RoleHolderItem[]> {
    await this.assertWorkspaceOwner(workspaceId, userId, userRole);

    const assignments = await this.roleAssignmentRepository.listByWorkspace(
      workspaceId,
      { roleId: query.roleId, userId: query.userId },
    );

    const staffs = await this.workspaceStaffRepository.findByUserIds([
      ...new Set(assignments.map((assignment) => assignment.userId)),
    ]);
    const staffByUser = new Map(staffs.map((staff) => [staff.userId, staff]));

    return assignments.map((assignment) => {
      const staff = staffByUser.get(assignment.userId);
      return {
        ...this.toItem(assignment),
        user: {
          id: assignment.user.id,
          fullName: assignment.user.fullName,
          email: assignment.user.email,
          staffId: staff?.id ?? null,
          homeWorkspace: staff ? this.toWorkspaceBrief(staff.workspace) : null,
        },
      };
    });
  }
}
