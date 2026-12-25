import { injectable } from "tsyringe";
import { Repository } from "typeorm";
import { WorkspaceStaff } from "../entities/workspaceStaff.js";
import { AppDataSource } from "../config/data-source.js";
import { StaffEmploymentStatus } from "../utils/constanst.js";

const ACTIVE_STAFF_STATUSES = [
  StaffEmploymentStatus.PROBATION,
  StaffEmploymentStatus.ACTIVE,
];

@injectable()
export class WorkspaceStaffRepository extends Repository<WorkspaceStaff> {
  constructor() {
    super(WorkspaceStaff, AppDataSource.manager);
  }

  public async findByIdAndWorkspace(
    id: string,
    workspaceId: string,
  ): Promise<WorkspaceStaff | null> {
    return this.createQueryBuilder("staff")
      .innerJoinAndSelect("staff.user", "user")
      .where("staff.id = :id", { id })
      .andWhere("staff.workspaceId = :workspaceId", { workspaceId })
      .getOne();
  }

  public async findWorkspaceIdsByUser(userId: string): Promise<string[]> {
    const staffs = await this.createQueryBuilder("staff")
      .innerJoin("staff.workspace", "workspace")
      .select(["staff.workspaceId"])
      .where("staff.userId = :userId", { userId })
      .andWhere("staff.employeeStatus IN (:...statuses)", {
        statuses: ACTIVE_STAFF_STATUSES,
      })
      .getMany();

    return staffs.map((staff) => staff.workspaceId);
  }

  public async findOnLeaveWorkspaceIdsByUser(
    userId: string,
  ): Promise<string[]> {
    const staffs = await this.createQueryBuilder("staff")
      .select(["staff.workspaceId"])
      .where("staff.userId = :userId", { userId })
      .andWhere("staff.employeeStatus = :status", {
        status: StaffEmploymentStatus.ON_LEAVE,
      })
      .getMany();

    return staffs.map((staff) => staff.workspaceId);
  }

  public async findUserIdsByWorkspace(workspaceId: string): Promise<string[]> {
    const staffs = await this.createQueryBuilder("staff")
      .select(["staff.userId"])
      .where("staff.workspaceId = :workspaceId", { workspaceId })
      .getMany();

    return staffs.map((staff) => staff.userId);
  }

  /** Mọi nhân sự chưa xoá, kể cả đang tạm nghỉ. */
  public async findByWorkspaces(
    workspaceIds: string[],
  ): Promise<Pick<WorkspaceStaff, "workspaceId" | "userId">[]> {
    if (workspaceIds.length === 0) return [];

    return this.createQueryBuilder("staff")
      .select(["staff.id", "staff.workspaceId", "staff.userId"])
      .where("staff.workspaceId IN (:...workspaceIds)", { workspaceIds })
      .getMany();
  }

  public async findByUserIds(userIds: string[]): Promise<WorkspaceStaff[]> {
    if (userIds.length === 0) return [];

    return this.createQueryBuilder("staff")
      .innerJoinAndSelect("staff.workspace", "workspace")
      .where("staff.userId IN (:...userIds)", { userIds })
      .getMany();
  }

  public async generateStaffCode(
    workspaceId: string,
    workspaceCode: string,
  ): Promise<string> {
    const prefix = `${workspaceCode}-NV`;
    const existing = await this.createQueryBuilder("staff")
      .withDeleted()
      .select(["staff.staffCode"])
      .where("staff.workspaceId = :workspaceId", { workspaceId })
      .andWhere("staff.staffCode LIKE :pattern", { pattern: `${prefix}%` })
      .getMany();

    const usedCodes = new Set(existing.map((staff) => staff.staffCode));
    let sequence = 1;
    let candidate = "";

    do {
      candidate = `${prefix}${String(sequence).padStart(2, "0")}`;
      sequence++;
    } while (usedCodes.has(candidate));

    return candidate;
  }
}
