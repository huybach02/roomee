import { z } from "zod";
import { PERMISSION_CATALOG } from "../config/permissionCatalog.js";

// ─── 1. Catalog (khai báo tại src/config/permissionCatalog.ts) ──
type Catalog = typeof PERMISSION_CATALOG;

/** "room.view" | "room.create" | ... — dùng cho requirePermission() */
export type PermissionKey = {
  [M in keyof Catalog]: `${M & string}.${Catalog[M][number]}`;
}[keyof Catalog];

export const ALL_PERMISSION_KEYS = Object.entries(PERMISSION_CATALOG).flatMap(
  ([module, actions]) =>
    actions.map((action) => `${module}.${action}` as PermissionKey),
);

// ─── 2. Kiểu dữ liệu lưu DB ──────────────────────────────────
/** roles.permissions:            { room: { view: true, edit: false, ... } } */
export type RolePermissions = Record<string, Record<string, boolean>>;
/** role_assignments.permissions: { room: { view: { allowed, custom }, ... } } */
export type PermissionState = { allowed: boolean; custom: boolean };
export type AssignmentPermissions = Record<
  string,
  Record<string, PermissionState>
>;

/** Duyệt mọi (module, action) theo catalog — luôn duyệt theo catalog, không theo dữ liệu. */
function eachAction(fn: (module: string, action: string) => void): void {
  for (const [module, actions] of Object.entries(PERMISSION_CATALOG)) {
    for (const action of actions) fn(module, action);
  }
}

// ─── 3. Validate + chuẩn hoá input ───────────────────────────
/** Đủ mọi key, thiếu = false; module có action nào bật thì bật luôn view. */
function normalize(input: RolePermissions): RolePermissions {
  const result: RolePermissions = {};
  eachAction((m, a) => {
    result[m] ??= {};
    result[m][a] = input[m]?.[a] === true;
  });
  for (const m of Object.keys(result)) {
    if (Object.values(result[m]).some(Boolean)) result[m].view = true;
  }
  return result;
}

/** Dùng cho body tạo/sửa vai trò và chỉnh quyền riêng. Module/action lạ → 400. */
export const rolePermissionsSchema = z
  .object(
    Object.fromEntries(
      Object.entries(PERMISSION_CATALOG).map(([m, actions]) => [
        m,
        z
          .object(
            Object.fromEntries(actions.map((a) => [a, z.boolean().optional()])),
          )
          .strict()
          .optional(),
      ]),
    ),
  )
  .strict()
  .transform((value) => normalize(value as RolePermissions));

// ─── 4. Tạo snapshot khi gán / chỉnh quyền riêng ─────────────
/** selected bỏ trống = copy nguyên vai trò (dùng cho gán mới và "Khôi phục theo vai trò"). */
export function buildAssignmentPermissions(
  role: RolePermissions,
  selected: RolePermissions = role,
): AssignmentPermissions {
  const chosen = normalize(selected);
  const result: AssignmentPermissions = {};
  eachAction((m, a) => {
    const allowed = chosen[m][a];
    result[m] ??= {};
    result[m][a] = { allowed, custom: allowed !== (role[m]?.[a] === true) };
  });
  return result;
}

// ─── 5. Đồng bộ khi sửa vai trò ──────────────────────────────
/** Action đã chỉnh riêng giữ nguyên; còn lại đi theo vai trò mới. */
export function syncAssignmentWithRole(
  current: AssignmentPermissions,
  role: RolePermissions,
): AssignmentPermissions {
  const result: AssignmentPermissions = {};
  eachAction((m, a) => {
    const old = current[m]?.[a];
    result[m] ??= {};
    result[m][a] = old?.custom
      ? old
      : { allowed: role[m]?.[a] === true, custom: false };
  });
  return result;
}

// ─── 6. Dạng lưu → danh sách quyền (dùng cho cache, middleware, mobile) ──
/** Thiếu key = không có quyền; module không có view thì không có gì. */
export function toGrantedKeys(
  perms: RolePermissions | AssignmentPermissions,
): PermissionKey[] {
  const isOn = (m: string, a: string): boolean => {
    const v = perms[m]?.[a];
    return typeof v === "boolean" ? v : v?.allowed === true;
  };
  return ALL_PERMISSION_KEYS.filter((key) => {
    const [m, a] = key.split(".");
    return isOn(m, "view") && isOn(m, a);
  });
}
