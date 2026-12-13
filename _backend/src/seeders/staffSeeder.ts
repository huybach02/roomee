import { DataSource, In, Repository } from "typeorm";
import argon2 from "argon2";
import { User } from "../entities/user.js";
import { Workspace } from "../entities/workspace.js";
import { WorkspaceStaff } from "../entities/workspaceStaff.js";
import {
  Gender,
  StaffEmploymentStatus,
  UserRole,
} from "../utils/constanst.js";
import type { ISeeder } from "./index.js";

const STAFF_PER_WORKSPACE = 10;
const ACTIVATED_STAFF_COUNT = 5;
const SEEDED_STAFF_EMAIL_PATTERN = "staff.%@roomee.local";
/** Email nhân sự mẫu hiện tại: `{mãWorkspace}.{tênKhôngDấu}@gmail.com`. */
const SEEDED_STAFF_GMAIL_REGEX = "^[a-z0-9]+\\.[a-z0-9]+@gmail\\.com$";
const SEEDED_STAFF_NOTE_PREFIX = "[SEED] Nhân sự mẫu";
const DEFAULT_STAFF_PASSWORD = "Staff@123456";

const LAST_NAMES = [
  "Nguyễn",
  "Trần",
  "Lê",
  "Phạm",
  "Hoàng",
  "Huỳnh",
  "Phan",
  "Vũ",
  "Võ",
  "Đặng",
  "Bùi",
  "Đỗ",
  "Hồ",
  "Ngô",
  "Dương",
  "Lý",
  "Đinh",
  "Trịnh",
  "Mai",
  "Tô",
  "Lâm",
  "Trương",
  "Cao",
  "Mạc",
];

const FIRST_NAMES = [
  "Văn An",
  "Thị Bình",
  "Hoàng Cường",
  "Thu Dung",
  "Minh Đức",
  "Thị Hằng",
  "Quốc Huy",
  "Thị Lan",
  "Văn Long",
  "Thị Mai",
  "Anh Nam",
  "Thị Nga",
  "Văn Phúc",
  "Thị Quỳnh",
  "Văn Sơn",
  "Thị Thanh",
  "Văn Thắng",
  "Thị Thu",
  "Văn Tú",
  "Thị Yến",
];

export class StaffSeeder implements ISeeder {
  public readonly name = "StaffSeeder";

  public async run(dataSource: DataSource): Promise<void> {
    const userRepository = dataSource.getRepository(User);
    const workspaceRepository = dataSource.getRepository(Workspace);
    const staffRepository = dataSource.getRepository(WorkspaceStaff);

    const workspaces = await workspaceRepository
      .createQueryBuilder("workspace")
      .orderBy("workspace.userId", "ASC")
      .addOrderBy("workspace.code", "ASC")
      .getMany();

    if (workspaces.length === 0) {
      console.error(
        `[StaffSeeder] ❌ Không tìm thấy khu trọ nào. Vui lòng chạy WorkspaceSeeder trước!`,
      );
      return;
    }

    console.log(
      `[StaffSeeder] 🗑️ Đang dọn dẹp ${workspaces.length} khu trọ và các tài khoản nhân sự mẫu cũ...`,
    );
    const legacyDeleteResult = await userRepository
      .createQueryBuilder()
      .delete()
      .from(User)
      .where("email LIKE :pattern", { pattern: SEEDED_STAFF_EMAIL_PATTERN })
      .execute();

    const seededMemberships = await staffRepository
      .createQueryBuilder("staff")
      .withDeleted()
      .select(["staff.userId"])
      .where("staff.notes LIKE :notePattern", {
        notePattern: "%Nhân sự mẫu%",
      })
      .getMany();
    const seededUserIds = [
      ...new Set(seededMemberships.map((staff) => staff.userId)),
    ];
    const noteDeleteResult =
      seededUserIds.length > 0
        ? await userRepository.delete({ id: In(seededUserIds) })
        : { affected: 0 };

    // WorkspaceSeeder xoá cascade `workspace_staffs` trước, nên bước trên không còn dấu vết
    // để nhận diện user cũ → dọn thêm theo đúng định dạng email mà seeder này sinh ra.
    const currentFormatDeleteResult = await userRepository
      .createQueryBuilder()
      .delete()
      .from(User)
      .where("role = :role", { role: UserRole.STAFF })
      .andWhere("email ~ :pattern", { pattern: SEEDED_STAFF_GMAIL_REGEX })
      .execute();

    console.log(
      `[StaffSeeder] ✅ Đã xóa ${(legacyDeleteResult.affected ?? 0) + (noteDeleteResult.affected ?? 0) + (currentFormatDeleteResult.affected ?? 0)} tài khoản nhân sự mẫu cũ.`,
    );

    const hashedPassword = await argon2.hash(DEFAULT_STAFF_PASSWORD);
    const fullNames = this.buildFullNames();
    let globalIndex = 0;
    let totalCreated = 0;

    for (
      let workspaceIndex = 0;
      workspaceIndex < workspaces.length;
      workspaceIndex++
    ) {
      const workspace = workspaces[workspaceIndex];
      const staffCodes = await this.buildStaffCodes(
        staffRepository,
        workspace,
        STAFF_PER_WORKSPACE,
      );

      await dataSource.transaction(async (manager) => {
        const users: User[] = [];
        const staffs: WorkspaceStaff[] = [];

        for (let index = 0; index < STAFF_PER_WORKSPACE; index++) {
          const isActivated = index < ACTIVATED_STAFF_COUNT;
          const daysAgo = ((workspaceIndex * 10 + index) % 700) + 30;
          const nameEntry =
            fullNames[(globalIndex + index) % fullNames.length];
          const email = this.buildEmail(workspace, nameEntry.fullName);

          const user = manager.create(User, {
            email,
            password: hashedPassword,
            fullName: nameEntry.fullName,
            phoneNumber: this.buildPhoneNumber(globalIndex + index),
            avatarUrl: null,
            bio: null,
            birthday: null,
            gender: nameEntry.gender,
            role: UserRole.STAFF,
            isActive: true,
            isEmailVerified: isActivated,
            lastLoginAt: isActivated
              ? new Date(Date.now() - (index % 20 + 1) * 86400000)
              : null,
          });
          users.push(user);

          const staff = manager.create(WorkspaceStaff, {
            workspaceId: workspace.id,
            staffCode: staffCodes[index],
            joinedAt: this.formatDate(
              new Date(Date.now() - daysAgo * 86400000),
            ),
            employeeStatus: isActivated
              ? StaffEmploymentStatus.ACTIVE
              : StaffEmploymentStatus.PROBATION,
            notes: isActivated
              ? `${SEEDED_STAFF_NOTE_PREFIX} đã kích hoạt tài khoản.`
              : `${SEEDED_STAFF_NOTE_PREFIX} chưa kích hoạt tài khoản.`,
          });
          staffs.push(staff);
        }

        const savedUsers = await manager.save(User, users);
        for (let index = 0; index < staffs.length; index++) {
          staffs[index].userId = savedUsers[index].id;
        }
        await manager.save(WorkspaceStaff, staffs);
      });

      globalIndex += STAFF_PER_WORKSPACE;
      totalCreated += STAFF_PER_WORKSPACE;
    }

    console.log(
      `[StaffSeeder] 🎉 Đã tạo ${totalCreated} nhân sự cho ${workspaces.length} khu trọ ` +
        `(${ACTIVATED_STAFF_COUNT} đã kích hoạt + ${STAFF_PER_WORKSPACE - ACTIVATED_STAFF_COUNT} chưa kích hoạt mỗi khu trọ).`,
    );
    console.log(
      `[StaffSeeder] 📧 Email mẫu: {mãWorkspace}.{họtênkhôngdấu}@gmail.com`,
    );
    console.log(
      `[StaffSeeder] 🔑 Mật khẩu chung: ${DEFAULT_STAFF_PASSWORD}`,
    );
    console.log(
      `[StaffSeeder]   1..${ACTIVATED_STAFF_COUNT}: isEmailVerified=true | ` +
        `${ACTIVATED_STAFF_COUNT + 1}..${STAFF_PER_WORKSPACE}: isEmailVerified=false`,
    );

    const sampleWorkspace = workspaces[0];
    const sampleActivated = fullNames[0];
    const sampleUnactivated = fullNames[ACTIVATED_STAFF_COUNT];
    console.log(
      `[StaffSeeder] 🔐 Ví dụ đăng nhập (workspace ${sampleWorkspace.code}):`,
    );
    console.log(
      `  - Đã kích hoạt: ${this.buildEmail(sampleWorkspace, sampleActivated.fullName)} / ${DEFAULT_STAFF_PASSWORD}`,
    );
    console.log(
      `  - Chưa kích hoạt: ${this.buildEmail(sampleWorkspace, sampleUnactivated.fullName)} / ${DEFAULT_STAFF_PASSWORD}`,
    );
  }

  /**
   * Trộn họ và tên thành danh sách tên đầy đủ duy nhất.
   * Dùng Fisher-Yates với seed cố định để mỗi lần seed cho kết quả ổn định.
   */
  private buildFullNames(): Array<{ fullName: string; gender: Gender }> {
    const combinations: Array<{ fullName: string; gender: Gender }> = [];
    for (const lastName of LAST_NAMES) {
      for (const firstName of FIRST_NAMES) {
        combinations.push({
          fullName: `${lastName} ${firstName}`,
          gender: this.inferGender(firstName),
        });
      }
    }

    let seed = 20261206;
    const random = (): number => {
      seed |= 0;
      seed = (seed + 0x6d2b79f5) | 0;
      let value = Math.imul(seed ^ (seed >>> 15), 1 | seed);
      value = (value + Math.imul(value ^ (value >>> 7), 61 | value)) ^ value;
      return ((value ^ (value >>> 14)) >>> 0) / 4294967296;
    };

    for (let index = combinations.length - 1; index > 0; index--) {
      const randomIndex = Math.floor(random() * (index + 1));
      [combinations[index], combinations[randomIndex]] = [
        combinations[randomIndex],
        combinations[index],
      ];
    }

    return combinations;
  }

  private inferGender(givenName: string): Gender {
    const femalePrefixes = [
      "Thị",
      "Thu",
      "Ngọc",
      "Mai",
      "Lan",
      "Hằng",
      "Dung",
      "Quỳnh",
      "Yến",
      "Nga",
    ];

    return femalePrefixes.some((prefix) => givenName.startsWith(prefix))
      ? Gender.FEMALE
      : Gender.MALE;
  }

  private buildEmail(workspace: Workspace, fullName: string): string {
    return `${workspace.code.toLowerCase()}.${this.toEmailName(fullName)}@gmail.com`;
  }

  private toEmailName(fullName: string): string {
    return fullName
      .normalize("NFD")
      .replace(/[\u0300-\u036f]/g, "")
      .replace(/đ/g, "d")
      .replace(/Đ/g, "D")
      .replace(/[^a-zA-Z0-9]/g, "")
      .toLowerCase();
  }

  private buildPhoneNumber(index: number): string {
    return `09${String(10000000 + index).slice(-8)}`;
  }

  private formatDate(date: Date): string {
    return new Intl.DateTimeFormat("en-CA", {
      timeZone: "Asia/Ho_Chi_Minh",
    }).format(date);
  }

  private async buildStaffCodes(
    staffRepository: Repository<WorkspaceStaff>,
    workspace: Workspace,
    count: number,
  ): Promise<string[]> {
    const existing = await staffRepository
      .createQueryBuilder("staff")
      .withDeleted()
      .select(["staff.staffCode"])
      .where("staff.workspaceId = :workspaceId", {
        workspaceId: workspace.id,
      })
      .getMany();

    const usedCodes = new Set(
      existing.map((staff) => staff.staffCode),
    );
    const codes: string[] = [];
    let sequence = 1;

    while (codes.length < count) {
      const candidate = `${workspace.code}-NV${String(sequence).padStart(2, "0")}`;
      sequence++;
      if (!usedCodes.has(candidate)) {
        codes.push(candidate);
      }
    }

    return codes;
  }
}
