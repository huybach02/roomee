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
import { User } from "../../entities/user.js";
import { Workspace } from "../../entities/workspace.js";
import { WorkspaceStaff } from "../../entities/workspaceStaff.js";
import { UserRepository } from "../../repositories/userRepository.js";
import { WorkspaceRepository } from "../../repositories/workspaceRepository.js";
import { WorkspaceStaffRepository } from "../../repositories/workspaceStaffRepository.js";
import { MailQueue } from "../../queues/mail/mailQueue.js";
import { AuthService } from "../auth/authService.js";
import { RealtimeService } from "../../realtime/realtimeService.js";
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
  createdAt: Date;
  updatedAt: Date;
}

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
  ) {}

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

  private toStaffItem(staff: WorkspaceStaff): StaffItem {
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
    await this.assertWorkspaceOwner(workspaceId, userId, userRole);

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

    return {
      ...paginated,
      data: paginated.data.map((staff) => this.toStaffItem(staff)),
    };
  }

  public async getStaffById(
    workspaceId: string,
    id: string,
    userId: string,
    userRole: string,
  ): Promise<StaffItem> {
    await this.assertWorkspaceOwner(workspaceId, userId, userRole);

    const staff = await this.staffRepository.findByIdAndWorkspace(
      id,
      workspaceId,
    );
    if (!staff) {
      throw AppError.notFound(t("staff.notFound"));
    }

    return this.toStaffItem(staff);
  }

  public async createStaff(
    workspaceId: string,
    userId: string,
    userRole: string,
    dto: CreateStaffDto,
  ): Promise<StaffItem> {
    const workspace = await this.assertWorkspaceOwner(
      workspaceId,
      userId,
      userRole,
    );

    const normalizedEmail = dto.email.trim().toLowerCase();
    const existingUser = await this.userRepository.findOneBy({
      email: normalizedEmail,
    });
    if (existingUser) {
      throw AppError.conflict(t("staff.emailAlreadyExists"));
    }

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

    return this.toStaffItem(savedStaff);
  }

  public async updateStaff(
    workspaceId: string,
    id: string,
    userId: string,
    userRole: string,
    dto: UpdateStaffDto,
  ): Promise<StaffItem> {
    await this.assertWorkspaceOwner(workspaceId, userId, userRole);

    const staff = await this.staffRepository.findByIdAndWorkspace(
      id,
      workspaceId,
    );
    if (!staff) {
      throw AppError.notFound(t("staff.notFound"));
    }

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

    if (dto.isActive === false) {
      await this.authService.revokeUserSessions(savedUser.id);
    }

    if (
      dto.employeeStatus !== undefined &&
      savedStaff.employeeStatus !== previousEmployeeStatus
    ) {
      await this.realtimeService.syncRooms(savedUser.id);
    }

    staff.user = savedUser;

    this.realtimeService.emit(Rooms.workspace(workspaceId), {
      entity: RealtimeEntity.STAFF,
      action: RealtimeAction.UPDATED,
      id: staff.id,
      workspaceId,
      version: savedUser.updatedAt,
    });

    return this.toStaffItem(staff);
  }

  public async deleteStaff(
    workspaceId: string,
    id: string,
    userId: string,
    userRole: string,
  ): Promise<boolean> {
    await this.assertWorkspaceOwner(workspaceId, userId, userRole);

    const staff = await this.staffRepository.findByIdAndWorkspace(
      id,
      workspaceId,
    );
    if (!staff) {
      throw AppError.notFound(t("staff.notFound"));
    }

    await this.staffRepository.softRemove(staff);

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

    await this.realtimeService.syncRooms(staff.userId);

    this.realtimeService.emit(Rooms.workspace(workspaceId), {
      entity: RealtimeEntity.STAFF,
      action: RealtimeAction.DELETED,
      id: staff.id,
      workspaceId,
    });

    return true;
  }
}
