import { DataSource, EntityManager, In } from "typeorm";
import argon2 from "argon2";
import { User } from "../entities/user.js";
import { Workspace } from "../entities/workspace.js";
import { WorkspaceStaff } from "../entities/workspaceStaff.js";
import { Room } from "../entities/room.js";
import { ServiceFee } from "../entities/serviceFee.js";
import { Role } from "../entities/role.js";
import { RoleAssignment } from "../entities/roleAssignment.js";
import { Ward } from "../entities/ward.js";
import { closeRedis, connectRedis } from "../config/redis.js";
import { CacheService } from "../services/cacheService.js";
import { PersistRedisRepository } from "../repositories/persistRedisRepository.js";
import {
  buildAssignmentPermissions,
  type RolePermissions,
} from "../utils/permission.js";
import {
  DEFAULT_SERVICE_FEES,
  Gender,
  RoomStatus,
  StaffEmploymentStatus,
  UserRole,
  WorkspaceType,
} from "../utils/constanst.js";
import type { ISeeder } from "./index.js";

const LANDLORD_EMAIL = "huybach2002ct@gmail.com";
const STAFF_PASSWORD = "password";
const PRIMARY_STARTS_AT = new Date("2026-11-01T00:00:00+07:00");

// Dữ liệu mẫu mục 5 của docs/role-permission-plan.md.
const WORKSPACES = {
  X: { code: "HOASEN", name: "Nhà trọ Hoa Sen", type: WorkspaceType.RENTED_ROOM },
  Y: { code: "BMINH", name: "KTX Bình Minh", type: WorkspaceType.DORMITORY },
} as const;

const STAFFS = {
  An: {
    email: "an@roomee.vn",
    fullName: "Nguyễn Văn An",
    phoneNumber: "0904444444",
    gender: Gender.MALE,
  },
  Binh: {
    email: "binh@roomee.vn",
    fullName: "Trần Thị Bình",
    phoneNumber: "0905555555",
    gender: Gender.FEMALE,
  },
} as const;

const ROLE_QL: RolePermissions = {
  room: { view: true, create: true, edit: true, delete: true },
  staff: { view: true, create: true, edit: true, delete: false },
  serviceFee: { view: true, edit: true },
  listing: { view: true, create: true, edit: true, delete: true },
};
const ROLE_TN: RolePermissions = {
  room: { view: true, create: false, edit: true, delete: false },
  staff: { view: false, create: false, edit: false, delete: false },
  serviceFee: { view: true, edit: false },
  listing: { view: true, create: false, edit: false, delete: false },
};
const ROLE_NS: RolePermissions = {
  room: { view: true, create: false, edit: false, delete: false },
  staff: { view: true, create: true, edit: true, delete: true },
  serviceFee: { view: true, edit: false },
  listing: { view: false, create: false, edit: false, delete: false },
};

/** Mốc ngày theo giờ Việt Nam, lệch `offsetDays` so với hôm nay. */
function vnDate(offsetDays: number, time: string): Date {
  const today = new Intl.DateTimeFormat("en-CA", {
    timeZone: "Asia/Ho_Chi_Minh",
  }).format(new Date());
  const date = new Date(`${today}T${time}+07:00`);
  date.setUTCDate(date.getUTCDate() + offsetDays);
  return date;
}

/**
 * Seed kịch bản phân quyền (mục 5 + 12 của plan): chủ trọ Lan (huybach2002ct@gmail.com) có
 * X / Y, nhân sự An (gốc X) / Bình (gốc Y), vai trò Quản lý / Phụ trách nhân sự (X), Thu ngân (Y),
 * as-1 (An — Quản lý, thu hồi riêng room.delete), as-2 (Bình — Thu ngân), as-3 (An — Thu ngân tạm).
 * Chạy lại = xoá cứng X / Y / An / Bình rồi tạo mới (đưa kịch bản về trạng thái ban đầu).
 */
export class RolePermissionSeeder implements ISeeder {
  public readonly name = "RolePermissionSeeder";

  public async run(dataSource: DataSource): Promise<void> {
    const landlord = await dataSource
      .getRepository(User)
      .findOneBy({ email: LANDLORD_EMAIL });
    if (!landlord) {
      console.error(
        `[RolePermissionSeeder] ❌ Không tìm thấy chủ trọ ${LANDLORD_EMAIL}. Vui lòng chạy UserSeeder trước!`,
      );
      return;
    }

    const ward = await dataSource
      .getRepository(Ward)
      .createQueryBuilder("ward")
      .orderBy("ward.id", "ASC")
      .getOne();
    if (!ward) {
      console.error(
        `[RolePermissionSeeder] ❌ Không tìm thấy dữ liệu Phường/Xã. Vui lòng chạy DataUnitsSeeder trước!`,
      );
      return;
    }

    const hashedPassword = await argon2.hash(STAFF_PASSWORD);

    await dataSource.transaction(async (manager) => {
      await this.cleanUp(manager, landlord.id);

      const [wsX, wsY] = await manager.save(
        Workspace,
        [WORKSPACES.X, WORKSPACES.Y].map((ws) =>
          manager.create(Workspace, {
            ...ws,
            userId: landlord.id,
            icon: null,
            color: null,
            area: 150,
            numberOfRooms: 3,
            provinceId: ward.provinceId,
            wardId: ward.id,
            address: `[SEED] ${ws.name}`,
            description: "[SEED] Kịch bản phân quyền",
            contactName: landlord.fullName || "Lan",
            contactPhone: landlord.phoneNumber || "0903333333",
            contactZalo: null,
            status: 1,
          }),
        ),
      );

      await manager.insert(
        ServiceFee,
        [wsX, wsY].flatMap((workspace) =>
          DEFAULT_SERVICE_FEES.map((fee) => ({
            workspaceId: workspace.id,
            code: fee.code,
            name: fee.name,
            chargeType: fee.chargeType,
            unit: fee.unit,
            price: 0,
            isSystem: true,
            isActive: true,
          })),
        ),
      );

      await manager.save(
        Room,
        [wsX, wsY].flatMap((ws) =>
          [1, 2, 3].map((index) =>
            manager.create(Room, {
              workspaceId: ws.id,
              code: `P-10${index}`,
              name: `Phòng 10${index}`,
              floor: 1,
              area: 20,
              rentPrice: 3000000,
              deposit: 3000000,
              maxOccupants: 2,
              status: RoomStatus.AVAILABLE,
              description: null,
            }),
          ),
        ),
      );

      const [an, binh] = await manager.save(
        User,
        [STAFFS.An, STAFFS.Binh].map((staff) =>
          manager.create(User, {
            ...staff,
            password: hashedPassword,
            role: UserRole.STAFF,
            isActive: true,
            isEmailVerified: true,
          }),
        ),
      );

      await manager.save(WorkspaceStaff, [
        manager.create(WorkspaceStaff, {
          workspaceId: wsX.id,
          userId: an.id,
          staffCode: `${wsX.code}-NV01`,
          joinedAt: "2026-11-01",
          employeeStatus: StaffEmploymentStatus.ACTIVE,
          notes: "[SEED] Kịch bản phân quyền",
        }),
        manager.create(WorkspaceStaff, {
          workspaceId: wsY.id,
          userId: binh.id,
          staffCode: `${wsY.code}-NV01`,
          joinedAt: "2026-11-01",
          employeeStatus: StaffEmploymentStatus.ACTIVE,
          notes: "[SEED] Kịch bản phân quyền",
        }),
      ]);

      const [roleQL, roleTN] = await manager.save(Role, [
        manager.create(Role, {
          workspaceId: wsX.id,
          name: "Quản lý",
          description: "Quản lý toàn bộ khu trọ",
          permissions: ROLE_QL,
        }),
        manager.create(Role, {
          workspaceId: wsY.id,
          name: "Thu ngân",
          description: "Thu tiền, cập nhật thông tin phòng",
          permissions: ROLE_TN,
        }),
        // Chưa gán ai — dùng cho T15 (gán tạm cùng workspace).
        manager.create(Role, {
          workspaceId: wsX.id,
          name: "Phụ trách nhân sự",
          description: "Hỗ trợ tuyển dụng",
          permissions: ROLE_NS,
        }),
      ]);

      await manager.save(RoleAssignment, [
        // as-1: Lan đã thu hồi riêng room.delete của An.
        manager.create(RoleAssignment, {
          userId: an.id,
          roleId: roleQL.id,
          isPrimary: true,
          permissions: buildAssignmentPermissions(ROLE_QL, {
            ...ROLE_QL,
            room: { ...ROLE_QL.room, delete: false },
          }),
          startsAt: PRIMARY_STARTS_AT,
          expiresAt: null,
          note: null,
        }),
        // as-2
        manager.create(RoleAssignment, {
          userId: binh.id,
          roleId: roleTN.id,
          isPrimary: true,
          permissions: buildAssignmentPermissions(ROLE_TN),
          startsAt: PRIMARY_STARTS_AT,
          expiresAt: null,
          note: null,
        }),
        // as-3: tính theo ngày chạy seed (plan: 10/12 → 15/12, hôm test 12/12) để luôn còn hiệu lực.
        manager.create(RoleAssignment, {
          userId: an.id,
          roleId: roleTN.id,
          isPrimary: false,
          permissions: buildAssignmentPermissions(ROLE_TN),
          startsAt: vnDate(-2, "00:00:00"),
          expiresAt: vnDate(3, "23:59:59"),
          note: "Thay Bình nghỉ phép",
        }),
      ]);
    });

    // An / Bình có id mới; chỉ cache quyền của chủ trọ có thể còn bản cũ (thiếu X / Y mới).
    // CLI chạy bằng tsx (không có decorator metadata) nên không resolve DI được → tạo tay.
    await connectRedis();
    try {
      await new CacheService(new PersistRedisRepository()).del(
        `perm:${landlord.id}`,
      );
    } finally {
      await closeRedis();
    }

    console.log(`[RolePermissionSeeder] 🎉 Đã seed kịch bản phân quyền:`);
    console.log(`  - Chủ trọ (Lan): ${LANDLORD_EMAIL} / password`);
    console.log(`  - X: ${WORKSPACES.X.name} (${WORKSPACES.X.code}) · Y: ${WORKSPACES.Y.name} (${WORKSPACES.Y.code})`);
    console.log(`  - An (gốc X): ${STAFFS.An.email} / ${STAFF_PASSWORD} — Quản lý (X, thu hồi riêng room.delete) + Thu ngân tạm (Y)`);
    console.log(`  - Bình (gốc Y): ${STAFFS.Binh.email} / ${STAFF_PASSWORD} — Thu ngân (Y)`);
    console.log(`  - Vai trò chưa gán: Phụ trách nhân sự (X) — dùng cho T15`);
  }

  /** Xoá cứng dữ liệu của lần seed trước (cascade: phòng, nhân sự, vai trò, assignment, phiên đăng nhập). */
  private async cleanUp(manager: EntityManager, landlordId: string): Promise<void> {
    await manager
      .createQueryBuilder()
      .delete()
      .from(Workspace)
      .where("userId = :landlordId", { landlordId })
      .andWhere("code IN (:...codes)", {
        codes: [WORKSPACES.X.code, WORKSPACES.Y.code],
      })
      .execute();

    await manager.delete(User, {
      email: In([STAFFS.An.email, STAFFS.Binh.email]),
    });
  }
}
