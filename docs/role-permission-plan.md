# Kế hoạch triển khai: Vai trò & Phân quyền theo Workspace

> Phạm vi: CRUD Vai trò, gán Vai trò (chính + tạm — tạm có thể cùng workspace hoặc chéo workspace cùng chủ trọ), chỉnh quyền riêng từng nhân sự, kiểm tra quyền ở Backend + Mobile, cập nhật quyền realtime.
>
> Trạng thái: **Đang triển khai** — ✅ Phase 1 (CRUD Vai trò) đã xong · 🔧 Phase 2 đã code, chờ chạy migration + test thử · 🔧 Phase 3 đã code, chờ test thử · 🔧 Phase 4 đã code, chờ test thử · 🔧 Phase 5 đã code, chờ test thử · 🔧 Phase 6 đã code, chờ test thử · 🔧 Phase 7 đã code, chờ test thử · 🔧 Phase 8 đã có seeder + test BE tự động pass, chờ test thử trên mobile. Chi tiết ở mục 13.0.
>
> 👉 **Làm việc theo mục 13** (lộ trình từng Phase, mỗi Phase gồm cả BE + Mobile, test và review được ngay). Mục 6–11 là đặc tả kỹ thuật để tra cứu.

---

## Mục lục

1. [Bối cảnh & mục tiêu](#1-bối-cảnh--mục-tiêu)
2. [Quyết định thiết kế đã chốt](#2-quyết-định-thiết-kế-đã-chốt)
3. [Giả định đã chốt](#3-giả-định-đã-chốt)
4. [Mô hình dữ liệu](#4-mô-hình-dữ-liệu)
5. [Dữ liệu mẫu xuyên suốt](#5-dữ-liệu-mẫu-xuyên-suốt)
6. [Đặc tả BE — Nền tảng phân quyền (`permission.ts`)](#6-đặc-tả-be--nền-tảng-phân-quyền-permissionts)
7. [Đặc tả BE — Vai trò](#7-đặc-tả-be--vai-trò)
8. [Đặc tả BE — Gán vai trò](#8-đặc-tả-be--gán-vai-trò)
9. [Đặc tả BE — Tính quyền, Cache, Middleware](#9-đặc-tả-be--tính-quyền-cache-middleware)
10. [Đặc tả BE — Realtime phân quyền](#10-đặc-tả-be--realtime-phân-quyền)
11. [Đặc tả Mobile](#11-đặc-tả-mobile)
12. [Kịch bản kiểm thử](#12-kịch-bản-kiểm-thử)
13. [**Lộ trình triển khai theo Phase (BE + Mobile)** & Definition of Done](#13-lộ-trình-triển-khai-theo-phase-be--mobile--definition-of-done)
14. [Rủi ro & lưu ý](#14-rủi-ro--lưu-ý)
15. [Mở rộng sau này](#15-mở-rộng-sau-này)

---

## 1. Bối cảnh & mục tiêu

### 1.1 Hiện trạng code

| Hạng mục | Hiện trạng | Ảnh hưởng |
|---|---|---|
| Route module | `rooms`, `staffs` mount dưới `/workspaces/:workspaceId/...` (`mergeParams: true`), `authMiddleware` đặt ở `WorkspaceRoutes` | Middleware phân quyền lấy được `workspaceId` từ `req.params` ở mọi module |
| Kiểm tra quyền | `RoomService` / `StaffService` dùng `assertWorkspaceOwner` → staff hiện không gọi được API nào | Phải thay bằng middleware phân quyền |
| Tài khoản nhân sự | `StaffService.createStaff` luôn tạo user mới, email đã tồn tại → `409` | 1 user staff thuộc đúng 1 workspace "gốc" |
| Danh sách workspace / socket room | `WorkspaceService.getWorkspaces` và `RealtimeService.resolveRooms` dựa trên: sở hữu **hoặc** `workspace_staffs` | Phải tính thêm workspace có assignment tạm |
| Realtime | `RealtimeEntity.PERMISSION = "permission"` đã có sẵn ở BE (`realtimeTypes.ts`) và Mobile (`realtime_event.dart`), chưa dùng | Tái sử dụng |

### 1.2 Mục tiêu

- Chủ trọ tạo các Vai trò theo từng workspace (Quản lý, Thu ngân, …) với bộ quyền `module → action`.
- Gán 1 **vai trò chính** cho nhân sự tại workspace gốc; gán thêm **vai trò tạm** ở **cùng workspace gốc** hoặc ở **workspace khác cùng chủ trọ**.
- Chỉnh **quyền riêng** cho từng nhân sự mà không ảnh hưởng vai trò chung.
- Sửa vai trò → quyền của mọi người đang giữ vai trò đổi theo, **trừ** các action đã chỉnh riêng.
- Kiểm tra quyền tổng quát: Backend 1 middleware, Mobile 1 bộ helper/widget "lắp ráp kiểu lego".
- Thu hồi/cấp quyền → nhân sự cập nhật **ngay lập tức** (realtime).

---

## 2. Quyết định thiết kế đã chốt

| # | Quyết định | Lý do |
|---|---|---|
| D1 | Backend giữ **catalog** `module → danh sách action`, là nguồn sự thật duy nhất | Mobile render form động; thêm module không cần sửa logic |
| D2 | `roles.permissions` lưu **đầy đủ** dạng object `module → action → boolean` | Dễ đọc/monitor, khớp 1-1 với UI |
| D3 | `role_assignments.permissions` lưu **snapshot đầy đủ** `module → action → { allowed, custom }` | Nhìn 1 record là biết quyền thực tế + biết action nào chỉnh riêng |
| D4 | Sửa vai trò → **đồng bộ** xuống mọi assignment của vai trò đó (cả chính lẫn tạm) trong **cùng 1 transaction**, giữ nguyên action `custom = true` | Không sót quyền khi đổi vai trò |
| D5 | Quyền **phân tách theo workspace**. Merge `true + false = true` chỉ giữa các assignment **cùng workspace** | Chống lan quyền chéo workspace |
| D6 | **Không** lưu bảng/cột "quyền đã merge". Tính khi cần → cache Redis `perm:{userId}` qua `CacheService` | Tránh dữ liệu dẫn xuất bị lệch |
| D7 | Dạng lưu (object) ≠ dạng dùng (mảng phẳng `"room.view"`). Chuyển đổi tại **một hàm duy nhất** `toGrantedKeys()` | Check/merge đơn giản bằng `includes` / union |
| D8 | Gán chéo workspace chỉ khi **cùng chủ trọ** | Bảo mật, quyền riêng tư |
| D9 | Chủ trọ sở hữu workspace = **toàn quyền** (không cần vai trò). ADMIN bypass | Không ai khoá được chủ trọ |
| D10 | Thiếu key trong bản ghi = **không có quyền**. Luôn **duyệt theo catalog**, không duyệt theo bản ghi | Thêm/xoá action trong catalog không cần migrate data |
| D11 | Thứ tự bắt buộc khi đổi quyền: **commit DB → xoá cache → emit realtime** | Mobile refetch không đọc phải cache cũ |

---

## 3. Giả định đã chốt

> Toàn bộ giả định A1–A6 đã được chốt (2026-12-09). Đổi giả định nào thì cập nhật lại các mục liên quan được dẫn chiếu.

| # | Giả định | Phương án thay thế |
|---|---|---|
| A1 | ✅ **Đã chốt** — Chỉ **chủ trọ** (và ADMIN) được CRUD vai trò, gán/thu hồi/chỉnh quyền riêng. Catalog **không** có module `role` | Uỷ quyền cho nhân sự: để sau, xem mục 15.1 |
| A2 | ✅ **Đã chốt** — Vai trò chính chọn trên **form nhân sự** (`roleId` **không bắt buộc**). Staff chưa có vai trò = không có quyền nào | Bắt buộc chọn vai trò khi tạo staff |
| A3 | ✅ **Đã chốt** — Vai trò tạm gán qua API riêng; `expiresAt` **bắt buộc**. UI chỉ chọn **ngày** (hết hạn 23:59:59 ngày đó), chưa chọn giờ | Thêm chọn giờ cụ thể sau (không cần migration) |
| A4 | ✅ **Đã chốt** — Xoá vai trò còn người giữ: lần đầu trả `409` kèm danh sách → mobile hiện **popup cảnh báo + tick xác nhận** → gọi lại `force=true` → xoá vai trò và **tự thu hồi** mọi assignment (xem 7.5, 11.5.7) | Chặn hẳn bằng `409` (bắt gỡ từng người trước) |
| A5 | ✅ **Đã chốt** — Xoá nhân sự (**xoá mềm**) → thu hồi (**xoá mềm**) **mọi** assignment của user trong cùng transaction; user giữ nguyên bản ghi, chỉ `isActive = false` như hiện tại (xem 8.3) | — |
| A6 | ✅ **Đã chốt** — Staff có `staff.edit` **không** được đổi `roleId` (chỉ chủ trọ), **không** được sửa/xoá chính mình | — |

---

## 4. Mô hình dữ liệu

### 4.1 Catalog (`_backend/src/config/permissionCatalog.ts`)

```ts
// _backend/src/config/permissionCatalog.ts
export const PERMISSION_CATALOG = {
  room: ["view", "create", "edit", "delete"],
  staff: ["view", "create", "edit", "delete"],
} as const;

// _backend/src/utils/permission.ts
type Catalog = typeof PERMISSION_CATALOG;

export type PermissionKey = {
  [M in keyof Catalog]: `${M & string}.${Catalog[M][number]}`;
}[keyof Catalog];
// => "room.view" | "room.create" | ... | "staff.delete"
```

> Chỉ `PermissionKey` là kiểu chuỗi cố định (gõ sai tên quyền → lỗi typecheck). Các kiểu dữ liệu lưu DB dùng `Record` cho dễ đọc (4.2, 4.3). Code đầy đủ ở mục 6.

Quy ước:
- Action `view` là action nền: có bất kỳ action nào khác của module thì phải có `view`.
- Thêm module/action mới: chỉ sửa catalog + key dịch i18n.

**Ý nghĩa từng action** (áp dụng cho mọi module):

| Action | Backend (route) | Mobile (UI) |
|---|---|---|
| `view` | `GET` danh sách, `GET /:id` chi tiết | Thấy **mục sidebar** của module, vào được **màn danh sách** và **màn chi tiết** |
| `create` | `POST` tạo mới (kể cả nhân bản `/:id/duplicate`) | Nút Thêm / Nhân bản |
| `edit` | `PUT /:id` | Nút Sửa, mở form sửa |
| `delete` | `DELETE /:id` | Nút Xoá |

- Không tách "xem danh sách" và "xem chi tiết" thành 2 action: hiếm khi cần, thêm phức tạp cho UI.
- Action đặc thù sau này (vd. `invoice.export`, `invoice.approve`) thêm vào catalog của module đó, vẫn phụ thuộc `view`.
- Dữ liệu cá nhân của chính user (`/auth/me`) **không** cần `staff.view`.

### 4.2 Bảng `roles`

| Cột | Kiểu | Ràng buộc / ghi chú |
|---|---|---|
| `id` | `uuid` | PK |
| `workspaceId` | `uuid` | FK → `workspaces.id`, `ON DELETE CASCADE`, index `IDX_roles_workspace_id` |
| `name` | `varchar(100)` | Unique `(workspaceId, name)` WHERE `deletedAt IS NULL` (`IDX_roles_workspace_name_active`) |
| `description` | `text` | nullable |
| `permissions` | `jsonb` | default `'{}'`, kiểu `RolePermissions` |
| `createdAt`, `updatedAt`, `createdBy`, `updatedBy` | | `AuditableTrait` |
| `deletedAt` | | `SoftDeletableTrait` |

```ts
/** { room: { view: true, create: true, edit: true, delete: false }, staff: { ... } } */
type RolePermissions = Record<string, Record<string, boolean>>;
```

### 4.3 Bảng `role_assignments`

| Cột | Kiểu | Ràng buộc / ghi chú |
|---|---|---|
| `id` | `uuid` | PK |
| `userId` | `uuid` | FK → `users.id`, `CASCADE`, index |
| `roleId` | `uuid` | FK → `roles.id`, `CASCADE`, index. Workspace của quyền = `role.workspaceId` |
| `isPrimary` | `boolean` | default `false`. Vai trò chính tại workspace gốc |
| `permissions` | `jsonb` | default `'{}'`, kiểu `AssignmentPermissions` (snapshot) |
| `startsAt` | `timestamptz` | default `now()` |
| `expiresAt` | `timestamptz` | nullable ở DB vì vai trò chính luôn `null`. **Vai trò tạm bắt buộc có** (A3) |
| `note` | `text` | nullable |
| audit + `deletedAt` | | `AuditableTrait` + `SoftDeletableTrait`. **Thu hồi = soft delete** |

Check constraint (`@Check` của TypeORM, nằm trong migration):
- `CHK_role_assignments_expires_by_type`: `("isPrimary" = true AND "expiresAt" IS NULL) OR ("isPrimary" = false AND "expiresAt" IS NOT NULL)` → vai trò chính không hết hạn, vai trò tạm luôn có hạn.

> Cột lưu `timestamptz` (đủ ngày + giờ). UI hiện chỉ chọn **ngày** (xem 11.5.5); muốn chọn giờ sau này chỉ cần sửa UI, không cần migration.

Index:
- `IDX_role_assignments_user_primary_active`: unique `(userId)` WHERE `"isPrimary" = true AND "deletedAt" IS NULL` → mỗi nhân sự tối đa 1 vai trò chính.
- `IDX_role_assignments_user_role_active`: unique `(userId, roleId)` WHERE `"deletedAt" IS NULL` → không gán trùng.

```ts
/** { room: { view: { allowed: true, custom: false }, delete: { allowed: false, custom: true }, ... } } */
type PermissionState = { allowed: boolean; custom: boolean };
type AssignmentPermissions = Record<string, Record<string, PermissionState>>;
```

### 4.4 Định nghĩa "quyền thực tế"

```
Quyền(user, W):
  - Nếu W.userId == user          → toàn bộ catalog
  - Ngược lại                     → ⋃ toGrantedKeys(a.permissions)
                                     với a thuộc assignment của user, a còn hiệu lực,
                                     role(a).workspaceId == W

Assignment còn hiệu lực:
  a.deletedAt IS NULL
  AND role.deletedAt IS NULL AND workspace.deletedAt IS NULL
  AND a.startsAt <= NOW()
  AND (a.expiresAt IS NULL OR a.expiresAt > NOW())

User được truy cập W khi:
  sở hữu W  OR  có workspace_staffs(W) chưa xoá  OR  có assignment còn hiệu lực ở W
```

> Staff thuộc W nhưng chưa có vai trò → **truy cập được** W (thấy trong danh sách) nhưng quyền = `[]`.

---

## 5. Dữ liệu mẫu xuyên suốt

### 5.1 Bối cảnh

- Chủ trọ **Lan** (`user-Lan`) sở hữu:
  - **X** (`ws-X`) — Nhà trọ Hoa Sen
  - **Y** (`ws-Y`) — KTX Bình Minh
- Nhân sự **An** (`user-An`) — workspace gốc X.
- Nhân sự **Bình** (`user-Binh`) — workspace gốc Y.
- Bình nghỉ phép 10/12 → 15/12/2026, Lan gán tạm vai trò **Thu ngân** của Y cho An.
- Lan đã **thu hồi riêng** quyền xoá phòng của An tại X.

### 5.2 `roles`

| id | workspaceId | name | permissions |
|---|---|---|---|
| `role-QL` | `ws-X` | Quản lý | xem dưới |
| `role-TN` | `ws-Y` | Thu ngân | xem dưới |

`role-QL.permissions`
```json
{
  "room":  { "view": true, "create": true,  "edit": true,  "delete": true  },
  "staff": { "view": true, "create": true,  "edit": true,  "delete": false }
}
```

`role-TN.permissions`
```json
{
  "room":  { "view": true,  "create": false, "edit": true,  "delete": false },
  "staff": { "view": false, "create": false, "edit": false, "delete": false }
}
```

### 5.3 `role_assignments`

| id | userId | roleId | isPrimary | startsAt (+07) | expiresAt (+07) | note |
|---|---|---|---|---|---|---|
| `as-1` | `user-An` | `role-QL` | `true` | 2026-11-01 00:00 | `null` | |
| `as-2` | `user-Binh` | `role-TN` | `true` | 2026-11-01 00:00 | `null` | |
| `as-3` | `user-An` | `role-TN` | `false` | 2026-12-10 00:00 | 2026-12-15 23:59:59 | Thay Bình nghỉ phép |

`as-1.permissions` (An bị thu hồi riêng `room.delete`)
```json
{
  "room": {
    "view":   { "allowed": true,  "custom": false },
    "create": { "allowed": true,  "custom": false },
    "edit":   { "allowed": true,  "custom": false },
    "delete": { "allowed": false, "custom": true  }
  },
  "staff": {
    "view":   { "allowed": true,  "custom": false },
    "create": { "allowed": true,  "custom": false },
    "edit":   { "allowed": true,  "custom": false },
    "delete": { "allowed": false, "custom": false }
  }
}
```

`as-3.permissions` (copy nguyên từ `role-TN`, không chỉnh riêng)
```json
{
  "room": {
    "view":   { "allowed": true,  "custom": false },
    "create": { "allowed": false, "custom": false },
    "edit":   { "allowed": true,  "custom": false },
    "delete": { "allowed": false, "custom": false }
  },
  "staff": {
    "view":   { "allowed": false, "custom": false },
    "create": { "allowed": false, "custom": false },
    "edit":   { "allowed": false, "custom": false },
    "delete": { "allowed": false, "custom": false }
  }
}
```

### 5.4 Quyền thực tế & cache

Cache key `perm:user-An` (thời điểm 2026-12-12):

```json
{
  "ws-X": ["room.view", "room.create", "room.edit", "staff.view", "staff.create", "staff.edit"],
  "ws-Y": ["room.view", "room.edit"]
}
```

- TTL = `min(3600s, expiresAt(as-3) - now)`.
- Trước 10/12: `ws-Y` **không có** trong cache (An chưa thấy Y). TTL = `min(3600s, startsAt(as-3) - now)`.
- Sau 15/12 23:59:59: `ws-Y` biến mất.

Cache key `perm:user-Lan`:
```json
{
  "ws-X": ["room.view", "room.create", "room.edit", "room.delete", "staff.view", "staff.create", "staff.edit", "staff.delete"],
  "ws-Y": ["room.view", "room.create", "room.edit", "room.delete", "staff.view", "staff.create", "staff.edit", "staff.delete"]
}
```

### 5.5 Ví dụ đồng bộ khi sửa vai trò

Lan sửa `role-QL`: `staff.edit: true → false`, `room.delete` giữ `true`.

| Action | `as-1` trước | custom | `as-1` sau | Giải thích |
|---|---|---|---|---|
| `room.delete` | `false` | `true` | `false` | Giữ nguyên vì đã chỉnh riêng |
| `staff.edit` | `true` | `false` | `false` | Đi theo vai trò |
| Còn lại | — | `false` | theo vai trò | |

### 5.6 Ví dụ chỉnh quyền riêng

Lan mở form quyền của An tại X, tick lại `room.delete` + tick thêm `staff.delete`. Mobile gửi dạng boolean:

```json
{ "room":  { "view": true, "create": true, "edit": true, "delete": true },
  "staff": { "view": true, "create": true, "edit": false, "delete": true } }
```

Backend so với `role-QL` (sau 5.5: `staff.edit = false`, `staff.delete = false`) → kết quả:

| Action | allowed | custom |
|---|---|---|
| `room.delete` | `true` | `false` (trùng vai trò) |
| `staff.edit` | `false` | `false` |
| `staff.delete` | `true` | `true` (khác vai trò) |

> `custom` được **backend tính** = `allowed !== role[m][a]`, mobile không gửi cờ.

### 5.7 Ví dụ vai trò tạm trong cùng workspace

Cuối năm X cần tuyển thêm người, Lan gán tạm cho An (workspace gốc X) thêm vai trò **Phụ trách nhân sự** của chính X.

`roles` (bổ sung)

| id | workspaceId | name | permissions |
|---|---|---|---|
| `role-NS` | `ws-X` | Phụ trách nhân sự | `{"room":{"view":true,"create":false,"edit":false,"delete":false},"staff":{"view":true,"create":true,"edit":true,"delete":true}}` |

`role_assignments` (bổ sung)

| id | userId | roleId | isPrimary | startsAt (+07) | expiresAt (+07) | note |
|---|---|---|---|---|---|---|
| `as-4` | `user-An` | `role-NS` | `false` | 2026-12-20 00:00 | 2026-12-31 23:59:59 | Hỗ trợ tuyển dụng cuối năm |

Quyền của An tại X (thời điểm 2026-12-22, `as-3` đã hết hạn) = `as-1` ∪ `as-4`:

| Action | `as-1` (Quản lý, đã chỉnh riêng) | `as-4` (Phụ trách nhân sự) | Kết quả |
|---|---|---|---|
| `room.view` | ✅ | ✅ | ✅ |
| `room.create` | ✅ | ❌ | ✅ |
| `room.edit` | ✅ | ❌ | ✅ |
| `room.delete` | ❌ (custom) | ❌ | ❌ |
| `staff.view` | ✅ | ✅ | ✅ |
| `staff.create` | ✅ | ✅ | ✅ |
| `staff.edit` | ✅ | ✅ | ✅ |
| `staff.delete` | ❌ | ✅ | ✅ (`true + false = true`) |

```json
{ "ws-X": ["room.view", "room.create", "room.edit", "staff.view", "staff.create", "staff.edit", "staff.delete"] }
```

Lưu ý:
- Hết hạn `as-4` → An quay về đúng quyền của `as-1`; `as-1` không bị đụng tới.
- Merge là phép **hợp**: nếu `role-NS` có `room.delete = true` thì An **vẫn** xoá được phòng dù `as-1` đã thu hồi riêng `room.delete`. Muốn chặn thì chỉnh riêng `room.delete = false` trên chính `as-4`.
- Không gán tạm **đúng vai trò chính** của nhân sự (trùng `(userId, roleId)` → `409`), vì không thêm quyền nào.
- Gán tạm cùng workspace **không** đổi quyền truy cập workspace → không cần `syncRooms` (gọi cũng không sao).

---

## 6. Đặc tả BE — Nền tảng phân quyền (`permission.ts`)

### 6.1 Phạm vi

- **2 file mới:**
  - `_backend/src/config/permissionCatalog.ts` — chỉ chứa `PERMISSION_CATALOG` (thêm module/action mới chỉ sửa file này).
  - `_backend/src/utils/permission.ts` — logic thuần (không DB, không HTTP), dễ đọc, dễ kiểm chứng.
- **4 hàm + 1 hằng số** được export, dùng chung cho mọi phase sau:

| Export | Dùng ở đâu | Việc làm |
|---|---|---|
| `PERMISSION_CATALOG` (từ `config/permissionCatalog.ts`), `PermissionKey` | Toàn hệ thống | Catalog + kiểu tên quyền `"room.view"` |
| `ALL_PERMISSION_KEYS` | `PermissionService` (chủ trọ = full quyền), API catalog | Danh sách mọi quyền, tính 1 lần khi nạp file |
| `RolePermissions`, `PermissionState`, `AssignmentPermissions` | Entity, service | Kiểu dữ liệu lưu DB (4.2, 4.3) |
| `rolePermissionsSchema` | `roleSchema.ts`, `roleAssignmentSchema.ts` | Validate body + **chuẩn hoá luôn**: đủ key, thiếu = `false`, có action khác thì bật `view`. Module/action lạ → `400` |
| `buildAssignmentPermissions(role, selected?)` | Gán vai trò, chỉnh quyền riêng, khôi phục | Tạo snapshot `{ allowed, custom }`. Bỏ trống `selected` = copy nguyên vai trò (gán mới / khôi phục) |
| `syncAssignmentWithRole(current, role)` | Sửa vai trò (7.4) | Action `custom` giữ nguyên, còn lại theo vai trò mới |
| `toGrantedKeys(perms)` | `PermissionService` (cache, middleware, `/auth/me/permissions`) | Dạng lưu → `PermissionKey[]`. Thiếu key = không có quyền; module không có `view` thì không có gì |

Không có hàm riêng cho "khôi phục theo vai trò" (= `buildAssignmentPermissions(role)`), cũng không có hàm chuyển đổi cho response: **API trả nguyên dạng lưu DB** `{ allowed, custom }` (xem 8.6), mobile tự đọc.

### 6.2 Code

```ts
// _backend/src/utils/permission.ts
import { z } from "zod";
import { PERMISSION_CATALOG } from "../config/permissionCatalog.js";

// ─── 1. Catalog (khai báo tại src/config/permissionCatalog.ts) ──
// Thêm module/action mới: chỉ sửa permissionCatalog.ts (+ key i18n).
type Catalog = typeof PERMISSION_CATALOG;

/** "room.view" | "room.create" | ... — dùng cho requirePermission() */
export type PermissionKey = {
  [M in keyof Catalog]: `${M & string}.${Catalog[M][number]}`;
}[keyof Catalog];

export const ALL_PERMISSION_KEYS = Object.entries(PERMISSION_CATALOG).flatMap(
  ([module, actions]) => actions.map((action) => `${module}.${action}` as PermissionKey),
);

// ─── 2. Kiểu dữ liệu lưu DB ──────────────────────────────────
/** roles.permissions:            { room: { view: true, edit: false, ... } } */
export type RolePermissions = Record<string, Record<string, boolean>>;
/** role_assignments.permissions: { room: { view: { allowed, custom }, ... } } */
export type PermissionState = { allowed: boolean; custom: boolean };
export type AssignmentPermissions = Record<string, Record<string, PermissionState>>;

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
        z.object(Object.fromEntries(actions.map((a) => [a, z.boolean().optional()]))).strict().optional(),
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
    result[m][a] = old?.custom ? old : { allowed: role[m]?.[a] === true, custom: false };
  });
  return result;
}

// ─── 6. Dạng lưu → danh sách quyền (dùng cho cache, middleware, mobile) ──
/** Thiếu key = không có quyền; module không có view thì không có gì. */
export function toGrantedKeys(perms: RolePermissions | AssignmentPermissions): PermissionKey[] {
  const isOn = (m: string, a: string): boolean => {
    const v = perms[m]?.[a];
    return typeof v === "boolean" ? v : v?.allowed === true;
  };
  return ALL_PERMISSION_KEYS.filter((key) => {
    const [m, a] = key.split(".");
    return isOn(m, "view") && isOn(m, a);
  });
}
```

> Quy tắc `view`: **lúc ghi** (`normalize`) tự bật `view`; **lúc đọc** (`toGrantedKeys`) module thiếu `view` thì bỏ cả module. Lúc đọc vẫn cần vì snapshot có thể rơi vào trạng thái "có `edit` mà không có `view`" khi `view` bị thu hồi riêng rồi vai trò được thêm `edit` sau đó.

### 6.3 Verify

- [ ] `npm run typecheck` pass.
- [ ] Chạy script nháp trong scratchpad (ngoài repo) với dữ liệu mục 5:

| # | Gọi | Kỳ vọng |
|---|---|---|
| 1 | `rolePermissionsSchema.parse({ room: { edit: true } })` | `room` = `{ view: true, create: false, edit: true, delete: false }`; `staff` toàn `false` |
| 2 | `rolePermissionsSchema.parse({ invoice: { view: true } })` | Lỗi (module lạ) |
| 3 | `rolePermissionsSchema.parse({ room: { export: true } })` | Lỗi (action lạ) |
| 4 | `toGrantedKeys(as-1)` | Đúng `ws-X` ở 5.4 |
| 5 | `toGrantedKeys` của `{ room: { view: { allowed: false, custom: true }, edit: { allowed: true, custom: false } } }` | `[]` (thiếu `view`) |
| 6 | `syncAssignmentWithRole(as-1, role-QL đã sửa ở 5.5)` | Đúng bảng 5.5 |
| 7 | `buildAssignmentPermissions(role-QL, lựa chọn ở 5.6)` | Đúng bảng 5.6 |
| 8 | `buildAssignmentPermissions(role-TN)` | Mọi action `custom: false`, `allowed` = `role-TN` (= `as-3` ở 5.3) |

---

## 7. Đặc tả BE — Vai trò

### 7.1 File

| Loại | Đường dẫn |
|---|---|
| Entity | `src/entities/role.ts` |
| Migration | `npm run migration:generate -- src/migrations/CreateRolesTable` |
| Repository | `src/repositories/roleRepository.ts` |
| Module | `src/modules/role/roleController.ts`, `roleRoutes.ts`, `roleService.ts`, `roleSchema.ts` |
| Mount | `WorkspaceRoutes`: `this.router.use("/:workspaceId/roles", this.roleRoutes.router)` |
| Catalog API | `src/modules/general/*`: `GET /general/permissions/catalog` |
| Realtime | Thêm `RealtimeEntity.ROLE = "role"` (BE `realtimeTypes.ts` + Mobile `realtime_event.dart`) |
| i18n | `src/locales/vi.json`, `en.json` |

### 7.2 API

Tất cả route `roles` dùng `requireWorkspaceOwner()` (Phase 1–5 của lộ trình: tạm dùng `assertWorkspaceOwner` trong service; chuyển sang middleware ở Phase 6).

| Method | Path | Body | Ghi chú |
|---|---|---|---|
| GET | `/api/v1/general/permissions/catalog` | — | Nhãn dịch theo `Accept-Language` |
| GET | `/api/v1/workspaces/:workspaceId/roles` | — | Kèm `assignmentCount` (assignment còn hiệu lực) |
| GET | `/api/v1/workspaces/:workspaceId/roles/:id` | — | |
| POST | `/api/v1/workspaces/:workspaceId/roles` | `{ name, description?, permissions }` | `permissions` qua `rolePermissionsSchema` (validate + chuẩn hoá trong 1 bước) |
| PUT | `/api/v1/workspaces/:workspaceId/roles/:id` | `{ name?, description?, permissions? }` | Đổi `permissions` → đồng bộ assignment (7.4) |
| DELETE | `/api/v1/workspaces/:workspaceId/roles/:id` | — | Không ai giữ → xoá, `200`. Còn người giữ → `409` kèm danh sách người giữ (7.5) |
| DELETE | `/api/v1/workspaces/:workspaceId/roles/:id?force=true` | — | Đã xác nhận → xoá vai trò + **tự thu hồi** mọi assignment còn hiệu lực / sắp hiệu lực (7.5) |

> "Người đang giữ" = assignment chưa xoá và **chưa hết hạn**: vai trò chính, vai trò tạm đang hiệu lực, vai trò tạm chưa tới `startsAt`. Vai trò tạm đã hết hạn không tính.

### 7.3 Request / Response mẫu

**GET catalog** (`Accept-Language: vi`)
```json
{
  "success": true,
  "message": "Success",
  "data": [
    {
      "module": "room",
      "label": "Phòng trọ",
      "actions": [
        { "key": "view", "label": "Xem" },
        { "key": "create", "label": "Thêm" },
        { "key": "edit", "label": "Sửa" },
        { "key": "delete", "label": "Xoá" }
      ]
    },
    {
      "module": "staff",
      "label": "Nhân sự",
      "actions": [
        { "key": "view", "label": "Xem" },
        { "key": "create", "label": "Thêm" },
        { "key": "edit", "label": "Sửa" },
        { "key": "delete", "label": "Xoá" }
      ]
    }
  ]
}
```

**POST role**
```http
POST /api/v1/workspaces/ws-X/roles
Content-Type: application/json
```
```json
{
  "name": "Quản lý",
  "description": "Quản lý toàn bộ khu trọ",
  "permissions": {
    "room":  { "view": true, "create": true, "edit": true, "delete": true },
    "staff": { "view": true, "create": true, "edit": true, "delete": false }
  }
}
```
```json
{
  "success": true,
  "message": "Tạo vai trò thành công",
  "data": {
    "id": "role-QL",
    "workspaceId": "ws-X",
    "name": "Quản lý",
    "description": "Quản lý toàn bộ khu trọ",
    "permissions": {
      "room":  { "view": true, "create": true, "edit": true, "delete": true },
      "staff": { "view": true, "create": true, "edit": true, "delete": false }
    },
    "assignmentCount": 0,
    "createdAt": "2026-11-01T02:00:00.000Z",
    "updatedAt": "2026-11-01T02:00:00.000Z"
  }
}
```

**Lỗi validate** (module lạ)
```json
{
  "success": false,
  "message": "Dữ liệu không hợp lệ",
  "errors": [{ "field": "permissions", "message": "Unrecognized key: \"invoice\"" }]
}
```

### 7.4 Luồng `updateRole` khi đổi `permissions`

```
1. Kiểm tra quyền chủ trọ, tìm role theo (id, workspaceId)
2. newPerms = dto.permissions   -- đã được rolePermissionsSchema chuẩn hoá ở middleware validate
3. TRANSACTION:
   a. update roles.permissions = newPerms
   b. assignments = SELECT * FROM role_assignments WHERE roleId = :id AND deletedAt IS NULL
   c. mỗi a: a.permissions = syncAssignmentWithRole(a.permissions, newPerms)
   d. save(assignments)
4. SAU COMMIT:
   a. permissionService.notifyChanged(distinct userIds của assignments)  -- Phase 2: chưa cần; Phase 6: invalidate cache; Phase 7: + emit realtime
   b. realtime emit ws:{workspaceId} { entity: "role", action: "updated", id }
```

> Ghi chú: bao gồm cả assignment **chưa tới `startsAt`** và **đã soft delete thì bỏ qua**.

### 7.5 Luồng `deleteRole` (cảnh báo → xác nhận → xoá + tự thu hồi)

```
1. Kiểm tra quyền chủ trọ, tìm role theo (id, workspaceId) → không có: 404
2. holders = roleAssignmentRepository.findHoldersByRole(id)
     (chưa xoá AND (expiresAt IS NULL OR expiresAt > NOW())), join user + workspace gốc của user
3. Nếu holders rỗng:
     soft delete role → sau commit emit ws:{workspaceId} { entity: "role", action: "deleted", id } → 200
4. Nếu holders KHÔNG rỗng và KHÔNG có force=true:
     throw 409 role.inUse, errors = { code: "ROLE_IN_USE", holders: { primary: [...], temporary: [...] } }
5. Nếu holders KHÔNG rỗng và force=true:
     TRANSACTION:
       a. soft delete role
       b. soft delete toàn bộ holders (assignment)
     SAU COMMIT:
       c. permissionQueue.remove("assignment:{id}:start" | "assignment:{id}:expire") cho từng assignment
       d. permissionService.notifyChanged(distinct userIds)   -- xoá cache + emit permission + syncRooms
       e. emit ws:{workspaceId} { entity: "role", action: "deleted", id }
     → 200 { revokedCount, primaryRevokedCount }
```

> `AppError.conflict(message, errors)` đã hỗ trợ sẵn tham số `errors` và Global Error Handler (`app.ts`) đã trả ra `CustomResponse.error(res, err.message, err.errors, err.statusCode)` → không cần sửa hạ tầng.

**Response `409` (chưa xác nhận)** — xoá `role-QL` khi An, Cường giữ vai trò chính, Bình giữ tạm:
```json
{
  "success": false,
  "message": "Vai trò đang được gán cho 3 nhân sự",
  "errors": {
    "code": "ROLE_IN_USE",
    "holders": {
      "primary": [
        { "userId": "user-An",    "fullName": "Nguyễn Văn An" },
        { "userId": "user-Cuong", "fullName": "Lê Văn Cường" }
      ],
      "temporary": [
        {
          "userId": "user-Binh",
          "fullName": "Trần Thị Bình",
          "homeWorkspace": { "id": "ws-Y", "name": "KTX Bình Minh" },
          "startsAt": "2026-12-09T17:00:00.000Z",
          "expiresAt": "2026-12-15T16:59:59.000Z"
        }
      ]
    }
  }
}
```

**Response `200` (đã xác nhận, `force=true`)**
```json
{
  "success": true,
  "message": "Đã xoá vai trò và thu hồi 3 phân công",
  "data": { "revokedCount": 3, "primaryRevokedCount": 2 }
}
```

Hệ quả cần biết:
- Nhân sự mất vai trò chính vẫn truy cập workspace gốc nhưng **không còn quyền** (A2), trừ quyền từ vai trò tạm khác ở cùng workspace.
- Quyền chỉnh riêng trên các assignment bị thu hồi mất theo.
- Tranh chấp hiếm (được chấp nhận): ngay giữa lúc popup hiện và bấm xác nhận, có người vừa được gán vai trò này ở thiết bị khác → người đó cũng bị thu hồi dù không có trong popup.
- Dữ liệu chỉ soft delete (còn trong DB để tra cứu); **không** làm tính năng khôi phục.

### 7.6 i18n key (BE)

```json
{
  "role": {
    "created": "Tạo vai trò thành công",
    "updated": "Cập nhật vai trò thành công",
    "deleted": "Xoá vai trò thành công",
    "deletedWithRevoke": "Đã xoá vai trò và thu hồi {count} phân công",
    "notFound": "Không tìm thấy vai trò",
    "nameExists": "Tên vai trò đã tồn tại trong workspace",
    "inUse": "Vai trò đang được gán cho {count} nhân sự"
  },
  "permission": {
    "forbidden": "Bạn không có quyền thực hiện thao tác này",
    "modules": { "room": "Phòng trọ", "staff": "Nhân sự" },
    "actions": { "view": "Xem", "create": "Thêm", "edit": "Sửa", "delete": "Xoá" }
  }
}
```

### 7.7 Verify

- [ ] Migration generate + review + run thành công.
- [ ] `npm run typecheck` pass.
- [ ] Tạo trùng tên trong cùng workspace → `409`; khác workspace → OK.
- [ ] Body có module/action lạ → `400`.
- [ ] Gửi `{ "room": { "edit": true } }` → lưu ra `room.view = true` (normalize), các action thiếu = `false`.
- [ ] User không phải chủ trọ gọi → `403`.

---

## 8. Đặc tả BE — Gán vai trò

### 8.1 File

| Loại | Đường dẫn |
|---|---|
| Entity | `src/entities/roleAssignment.ts` |
| Migration | `npm run migration:generate -- src/migrations/CreateRoleAssignmentsTable` |
| Repository | `src/repositories/roleAssignmentRepository.ts` |
| Module | `src/modules/roleAssignment/` (`Controller`, `Routes`, `Service`, `Schema`) |
| Mount | `WorkspaceRoutes`: `this.router.use("/:workspaceId/role-assignments", ...)` |
| Queue | `src/queues/permission/permissionQueue.ts`, `permissionWorker.ts` + đăng ký trong `src/queues/index.ts` |
| Sửa | `src/modules/staff/staffSchema.ts`, `staffService.ts` (vai trò chính) |

### 8.2 Repository methods (dùng `createQueryBuilder`)

| Method | Mô tả |
|---|---|
| `findEffectiveByUser(userId)` | Assignment chưa xoá + chưa hết hạn (gồm cả **sắp hiệu lực** để tính TTL), join `role` (chưa xoá) + `workspace` (chưa xoá), select `permissions`, `startsAt`, `expiresAt`, `role.workspaceId`, `workspace.userId` |
| `findByRole(roleId)` | Mọi assignment chưa xoá của role |
| `countActiveByRole(roleId)` | Đếm người đang giữ (chưa xoá, chưa hết hạn) — dùng cho `assignmentCount` |
| `findHoldersByRole(roleId)` | Người đang giữ (chưa xoá, chưa hết hạn), join `user` + workspace gốc của user — dùng cho luồng xoá vai trò (7.5) |
| `findPrimaryByUser(userId)` | Assignment chính |
| `findByIdAndWorkspace(id, workspaceId)` | Join role, `role.workspaceId = :workspaceId` |
| `listByWorkspace(workspaceId)` | Danh sách người đang giữ vai trò của workspace (join user, role, workspace gốc của user) |
| `listByUserForOwner(userId, ownerId)` | Mọi assignment chưa xoá + chưa hết hạn (gồm sắp hiệu lực) của user, chỉ trong các workspace có `workspace.userId = ownerId`; join `role` + `workspace`; sắp xếp: chính → tạm cùng workspace gốc → tạm workspace khác, rồi `startsAt` |

### 8.3 Vai trò chính (trên form nhân sự)

- `createStaffSchema` / `updateStaffSchema`: thêm `roleId: ruleValidates.uuidRule().optional().nullable()`.
- `createStaff` (trong transaction đã có): nếu có `roleId` → kiểm tra `role.workspaceId === workspaceId` → tạo assignment `isPrimary = true`, `permissions = buildAssignmentPermissions(role.permissions)`.
- `updateStaff`: nếu `roleId` thay đổi:
  - Không phải chủ trọ → `403`.
  - Soft delete assignment chính cũ (nếu có) → tạo assignment chính mới (custom cũ **không** mang sang vì đổi vai trò).
  - `roleId = null` → chỉ soft delete assignment chính.
- `deleteStaff` (A5) — **toàn bộ là xoá mềm**, không xoá cứng bản ghi nào:
  ```
  TRANSACTION:
    a. softRemove(workspace_staffs)                    -- như hiện tại
    b. soft delete mọi assignment chưa xoá của user    -- chính + tạm (mọi workspace, kể cả chưa tới startsAt)
  SAU COMMIT:
    c. permissionQueue.remove(job start/expire) của các assignment vừa thu hồi
    d. permissionService.invalidate([userId])
    e. Logic hiện có giữ nguyên: hết membership → user.isActive = false (KHÔNG xoá user) + revokeUserSessions
    f. syncRooms(userId) + emit ws:{workspaceId} { entity: "staff", action: "deleted" }   -- như hiện tại
  ```
  - Hiện tại `softRemove` chưa nằm trong transaction → gom (a) + (b) vào **1 transaction** để không có trạng thái "đã xoá nhân sự nhưng còn vai trò".
  - Bản ghi `workspace_staffs`, `role_assignments`, `users` vẫn còn trong DB (có `deletedAt` / `isActive = false`) để tra cứu.
  - FK `ON DELETE CASCADE` chỉ chạy khi xoá cứng → không bị kích hoạt.
  - Không làm tính năng khôi phục nhân sự trong phạm vi này.
- Response staff bổ sung: `primaryRole: { id, name } | null`.

### 8.4 API vai trò tạm & chỉnh quyền riêng

Tất cả dùng `requireWorkspaceOwner()`.

| Method | Path | Body | Ghi chú |
|---|---|---|---|
| GET | `/workspaces/:workspaceId/role-assignments` | — | Query: `roleId?`, `userId?`. Ai đang giữ vai trò của workspace này (kể cả nhân sự mượn) |
| GET | `/workspaces/:workspaceId/role-assignments/:id` | — | Trả `permissions` nguyên dạng lưu DB `{ allowed, custom }` + `role` (kèm `role.permissions`) |
| POST | `/workspaces/:workspaceId/role-assignments` | `{ userId, roleId, startsAt?, expiresAt, note?, permissions? }` (`expiresAt` bắt buộc) | Tạo vai trò **tạm** (`isPrimary = false`) cho nhân sự cùng workspace hoặc workspace khác cùng chủ trọ |
| PUT | `/workspaces/:workspaceId/role-assignments/:id` | `{ permissions?, startsAt?, expiresAt?, note? }` | Chỉnh quyền riêng / đổi thời hạn. Áp dụng cả assignment chính (trừ đổi thời hạn) |
| POST | `/workspaces/:workspaceId/role-assignments/:id/reset` | — | Khôi phục theo vai trò |
| DELETE | `/workspaces/:workspaceId/role-assignments/:id` | — | Thu hồi (chỉ assignment tạm; assignment chính thu hồi qua form nhân sự) |

> `:workspaceId` của các API ghi = **workspace của vai trò** (`role.workspaceId`). Mobile lấy từ `assignment.workspace.id`.

**API cho tab "Vai trò & quyền" của nhân sự** (đặt trong `StaffRoutes`, `requireWorkspaceOwner()`):

| Method | Path | Ghi chú |
|---|---|---|
| GET | `/workspaces/:workspaceId/staffs/:id/role-assignments` | `:workspaceId` = workspace gốc của nhân sự. Trả **quyền thực tế** (đã merge, theo từng workspace của chủ trọ) + **danh sách assignment** trên mọi workspace của chủ trọ (`listByUserForOwner`). `effective` tính bằng `permissionService` (dùng chung cache `perm:{userId}`), chỉ giữ các workspace của chủ trọ hiện tại |

> Không cần API "candidates": việc gán vai trò tạm chỉ mở từ tab của nhân sự (nhân sự đã biết sẵn). Sheet chỉ cần danh sách workspace của chủ trọ (`GET /workspaces`) và vai trò của workspace đã chọn (`GET /workspaces/:workspaceId/roles`).

### 8.5 Ràng buộc nghiệp vụ (service)

| # | Ràng buộc | Lỗi |
|---|---|---|
| R1 | `role.workspaceId === :workspaceId` | `404 role.notFound` |
| R2 | `userId` là staff (chưa xoá) của **chính `:workspaceId`** hoặc của workspace khác có `workspace.userId` = chủ của `:workspaceId` | `403 roleAssignment.userNotInOwnerScope` |
| R3 | Không trùng `(userId, roleId)` đang hiệu lực (gồm cả trường hợp gán tạm đúng vai trò chính của nhân sự) | `409 roleAssignment.duplicated` |
| R4 | Vai trò tạm: `expiresAt` bắt buộc, `expiresAt > startsAt` và `expiresAt > now` | `400 roleAssignment.invalidPeriod` |
| R5 | Assignment chính: không có `expiresAt`, không xoá qua API tạm | `400 roleAssignment.primaryNotAllowed` |
| R6 | Không gán vai trò cho chính chủ trọ | `400 roleAssignment.ownerNotAllowed` |

### 8.6 Request / Response mẫu

**POST gán tạm** (An nhận Thu ngân ở Y)
```http
POST /api/v1/workspaces/ws-Y/role-assignments
```
```json
{
  "userId": "user-An",
  "roleId": "role-TN",
  "startsAt": "2026-12-10T00:00:00+07:00",
  "expiresAt": "2026-12-15T23:59:59+07:00",
  "note": "Thay Bình nghỉ phép"
}
```
```json
{
  "success": true,
  "message": "Gán vai trò thành công",
  "data": {
    "id": "as-3",
    "isPrimary": false,
    "user": { "id": "user-An", "fullName": "Nguyễn Văn An", "homeWorkspace": { "id": "ws-X", "code": "HSEN01", "name": "Nhà trọ Hoa Sen" } },
    "role": {
      "id": "role-TN",
      "name": "Thu ngân",
      "permissions": {
        "room":  { "view": true,  "create": false, "edit": true,  "delete": false },
        "staff": { "view": false, "create": false, "edit": false, "delete": false }
      }
    },
    "startsAt": "2026-12-09T17:00:00.000Z",
    "expiresAt": "2026-12-15T16:59:59.000Z",
    "note": "Thay Bình nghỉ phép",
    "status": "upcoming",
    "permissions": {
      "room": {
        "view":   { "allowed": true,  "custom": false },
        "create": { "allowed": false, "custom": false },
        "edit":   { "allowed": true,  "custom": false },
        "delete": { "allowed": false, "custom": false }
      },
      "staff": {
        "view":   { "allowed": false, "custom": false },
        "create": { "allowed": false, "custom": false },
        "edit":   { "allowed": false, "custom": false },
        "delete": { "allowed": false, "custom": false }
      }
    }
  }
}
```

> `status` tính khi trả về: `upcoming` (chưa tới `startsAt`) | `active` | (đã hết hạn thì không còn trong danh sách).
>
> **Quy ước response assignment:** `permissions` trả **nguyên dạng lưu DB** `{ allowed, custom }` (không có `customKeys` riêng); `role.permissions` (dạng boolean) đi kèm để màn chỉnh quyền riêng so sánh và đánh dấu "Riêng" ngay khi tick. **Body gửi lên** (POST/PUT) vẫn dùng dạng boolean như vai trò.

**PUT chỉnh quyền riêng** (An tại X — thu hồi xoá phòng)
```http
PUT /api/v1/workspaces/ws-X/role-assignments/as-1
```
```json
{
  "permissions": {
    "room":  { "view": true, "create": true, "edit": true, "delete": false },
    "staff": { "view": true, "create": true, "edit": true, "delete": false }
  }
}
```
```json
{
  "success": true,
  "message": "Cập nhật quyền thành công",
  "data": {
    "id": "as-1",
    "isPrimary": true,
    "role": {
      "id": "role-QL",
      "name": "Quản lý",
      "permissions": {
        "room":  { "view": true, "create": true, "edit": true, "delete": true  },
        "staff": { "view": true, "create": true, "edit": true, "delete": false }
      }
    },
    "permissions": {
      "room": {
        "view":   { "allowed": true,  "custom": false },
        "create": { "allowed": true,  "custom": false },
        "edit":   { "allowed": true,  "custom": false },
        "delete": { "allowed": false, "custom": true  }
      },
      "staff": {
        "view":   { "allowed": true,  "custom": false },
        "create": { "allowed": true,  "custom": false },
        "edit":   { "allowed": true,  "custom": false },
        "delete": { "allowed": false, "custom": false }
      }
    }
  }
}
```

**GET vai trò & quyền của An** (tab trong chi tiết nhân sự, thời điểm 2026-12-12)
```http
GET /api/v1/workspaces/ws-X/staffs/staff-An/role-assignments
```
```json
{
  "success": true,
  "message": "Success",
  "data": {
    "effective": [
      {
        "workspace": { "id": "ws-X", "name": "Nhà trọ Hoa Sen", "code": "HSEN01" },
        "permissions": ["room.view", "room.create", "room.edit", "staff.view", "staff.create", "staff.edit"]
      },
      {
        "workspace": { "id": "ws-Y", "name": "KTX Bình Minh", "code": "BMIN01" },
        "permissions": ["room.view", "room.edit"]
      }
    ],
    "assignments": [
      {
        "id": "as-1",
        "isPrimary": true,
        "status": "active",
        "role": { "id": "role-QL", "name": "Quản lý" },
        "workspace": { "id": "ws-X", "name": "Nhà trọ Hoa Sen", "code": "HSEN01" },
        "startsAt": "2026-10-31T17:00:00.000Z",
        "expiresAt": null,
        "note": null,
        "permissions": "… dạng { allowed, custom } — giống response PUT ở trên (room.delete: { allowed: false, custom: true })"
      },
      {
        "id": "as-3",
        "isPrimary": false,
        "status": "active",
        "role": { "id": "role-TN", "name": "Thu ngân" },
        "workspace": { "id": "ws-Y", "name": "KTX Bình Minh", "code": "BMIN01" },
        "startsAt": "2026-12-09T17:00:00.000Z",
        "expiresAt": "2026-12-15T16:59:59.000Z",
        "note": "Thay Bình nghỉ phép",
        "permissions": "… dạng { allowed, custom } — giống response POST ở trên (mọi custom: false)"
      }
    ]
  }
}
```

> `effective` chỉ gồm workspace có ít nhất 1 quyền. Nhân sự chưa có vai trò nào → `effective: []`, `assignments: []`.
> Mỗi `assignments[].role` cũng kèm `permissions` (dạng boolean) theo quy ước response assignment ở trên.

### 8.7 Job bắt đầu / hết hạn (BullMQ)

- `PermissionQueue extends BaseQueue<{ assignmentId: string; userId: string; workspaceId: string; kind: "start" | "expire" }>`.
- Khi **tạo/sửa** assignment:
  - `startsAt > now` → `add(..., { delay: startsAt - now, jobId: "assignment:{id}:start" })`.
  - Vai trò tạm (luôn có `expiresAt`) → `add(..., { delay: expiresAt - now, jobId: "assignment:{id}:expire" })`.
  - Sửa thời hạn → `remove` job cũ theo `jobId` rồi add lại.
- Khi **thu hồi / xoá** → `remove` cả 2 job.
- `PermissionWorker`: gọi `permissionService.notifyChanged([userId], workspaceId)` (idempotent, chạy lại không sai).
- Không cập nhật DB trong job (hết hạn được tính bằng điều kiện `expiresAt > NOW()`), job chỉ để **xoá cache + báo realtime**.

> Fallback nếu job bị mất (Redis mất dữ liệu): cache TTL đã giới hạn bởi mốc gần nhất nên quyền vẫn đúng; chỉ thiếu tín hiệu realtime — mobile vẫn làm tươi khi resume / resync.

### 8.8 i18n key (BE)

```json
{
  "roleAssignment": {
    "created": "Gán vai trò thành công",
    "updated": "Cập nhật quyền thành công",
    "reset": "Đã khôi phục quyền theo vai trò",
    "revoked": "Đã thu hồi vai trò",
    "notFound": "Không tìm thấy phân công vai trò",
    "duplicated": "Nhân sự đã được gán vai trò này",
    "invalidPeriod": "Thời gian hiệu lực không hợp lệ",
    "primaryNotAllowed": "Không thể thao tác này trên vai trò chính",
    "ownerNotAllowed": "Không thể gán vai trò cho chủ trọ",
    "userNotInOwnerScope": "Nhân sự không thuộc các khu trọ của bạn"
  }
}
```

### 8.9 Verify

- [ ] Migration OK; typecheck pass.
- [ ] Tạo staff kèm `roleId` → có assignment chính với snapshot đúng.
- [ ] Gán `role-TN` (ws-Y) cho An → OK; gán cho staff của chủ trọ khác → `403`; gán trùng → `409`.
- [ ] Sửa `role-QL` → `as-1` đổi đúng bảng 5.5.
- [ ] PUT quyền riêng → cờ `custom` trong `permissions` đúng bảng 5.6; POST reset → mọi action `custom: false`.
- [ ] Xoá `role-TN` khi `as-2`, `as-3` còn hiệu lực, không `force` → `409` kèm `holders` (Bình: chính, An: tạm); role + assignment **không** đổi.
- [ ] Xoá `role-TN` với `force=true` → role + `as-2`, `as-3` bị soft delete; job của `as-3` bị xoá; `perm:user-An`, `perm:user-Binh` bị xoá; `revokedCount = 2`, `primaryRevokedCount = 1`.
- [ ] Xoá vai trò không ai giữ (hoặc chỉ còn assignment đã hết hạn) → `200` ngay, không cần `force`.
- [ ] Job: tạo assignment `expiresAt = now + 2 phút` → sau 2 phút worker log chạy.

---

## 9. Đặc tả BE — Tính quyền, Cache, Middleware

### 9.1 `src/services/permissionService.ts` (`@singleton()`)

```ts
type UserPermissionMap = Record<string /*workspaceId*/, PermissionKey[]>;

interface WorkspacePermissionInfo {
  workspaceId: string;
  isOwner: boolean;
  permissions: PermissionKey[];
  temporaryUntil: string | null; // expiresAt xa nhất nếu quyền ở W CHỈ đến từ vai trò tạm; null nếu là chủ trọ hoặc có vai trò chính ở W
}
```

| Method | Mô tả |
|---|---|
| `getUserPermissions(userId): Promise<UserPermissionMap>` | Đọc `perm:{userId}` qua `CacheService.get`. Miss → `compute()` → `CacheService.set(key, map, ttl)` |
| `getWorkspacePermissions(userId, workspaceId): Promise<PermissionKey[] \| null>` | `null` = không được truy cập W |
| `getMyPermissions(userId): Promise<WorkspacePermissionInfo[]>` | Cho API `/auth/me/permissions` |
| `invalidate(userIds: string[])` | `CacheService.del(...userIds.map(k))` |
| `notifyChanged(userIds, workspaceId?)` | `invalidate` → emit `user:{id}` → `realtimeService.syncRooms(id)` |

**`compute(userId)`**
```
1. owned = SELECT id FROM workspaces WHERE userId = :userId AND deletedAt IS NULL
     → map[w] = ALL_PERMISSION_KEYS
2. member = workspaceStaffRepository.findWorkspaceIdsByUser(userId)
     → map[w] ??= []                       // truy cập được, chưa có quyền
3. rows = roleAssignmentRepository.findEffectiveByUser(userId)
     active   = rows.filter(startsAt <= now)
     upcoming = rows.filter(startsAt > now)
     mỗi a ∈ active: map[a.workspaceId] = union(map[...] ?? [], toGrantedKeys(a.permissions))
4. ttl = min(3600, ...active.expiresAt - now, ...upcoming.startsAt - now)  (giây, tối thiểu 1)
5. return { map, ttl }
```

> Workspace sở hữu luôn = full, không cần merge thêm.

### 9.2 Middleware `src/middlewares/permissionMiddleware.ts`

```ts
export const requirePermission =
  (key: PermissionKey) =>
  async (req: Request, _res: Response, next: NextFunction) => {
    try {
      if (req.user!.role === UserRole.ADMIN) return next();
      const perms = await container
        .resolve(PermissionService)
        .getWorkspacePermissions(req.user!.sub, req.params.workspaceId);
      if (!perms?.includes(key)) {
        throw AppError.forbidden(t("permission.forbidden"));
      }
      next();
    } catch (error) {
      next(error);
    }
  };

export const requireWorkspaceAccess = () => /* perms !== null */;
export const requireWorkspaceOwner  = () => /* workspace.userId === req.user.sub || ADMIN */;
```

> `key` có kiểu `PermissionKey` → gõ sai tên quyền là lỗi typecheck.

### 9.3 Gắn vào route

**`RoomRoutes`**
```ts
this.router.get("/",              requirePermission("room.view"),   this.roomController.getRooms);
this.router.get("/:id",           requirePermission("room.view"),   this.roomController.getRoomById);
this.router.post("/",             requirePermission("room.create"), validate(createRoomSchema), this.roomController.createRoom);
this.router.post("/:id/duplicate",requirePermission("room.create"), this.roomController.duplicateRoom);
this.router.put("/:id",           requirePermission("room.edit"),   validate(updateRoomSchema), this.roomController.updateRoom);
this.router.delete("/:id",        requirePermission("room.delete"), this.roomController.deleteRoom);
```

**`StaffRoutes`**: tương tự với `staff.view|create|edit|delete`.

**`RoleRoutes`**, **`RoleAssignmentRoutes`**: `requireWorkspaceOwner()`.

**`WorkspaceRoutes`**: `GET /:id` → `requireWorkspaceAccess()`; `PUT/DELETE /:id` giữ chỉ chủ trọ như hiện tại.

### 9.4 Sửa code hiện có

| File | Thay đổi |
|---|---|
| `roomService.ts` | Bỏ `assertWorkspaceOwner`; **giữ nguyên** mọi điều kiện `workspaceId` trong query (chống IDOR) |
| `staffService.ts` | Bỏ `assertWorkspaceOwner`; chặn staff sửa/xoá chính mình; `roleId` chỉ chủ trọ được đổi (A6) |
| `workspaceService.ts` | `getWorkspaces`: thêm workspace có assignment hiệu lực (lấy từ `permissionService.getUserPermissions` keys); `getWorkspaceById`: cho phép người có quyền truy cập |
| `realtimeService.ts` | `resolveRooms`: thêm `ws:{id}` của workspace có assignment hiệu lực |
| `authRoutes.ts` / `authController.ts` | Thêm `GET /auth/me/permissions` (`authMiddleware`) |

### 9.5 API `GET /api/v1/auth/me/permissions`

Response của An (2026-12-12):
```json
{
  "success": true,
  "message": "Success",
  "data": [
    {
      "workspaceId": "ws-X",
      "isOwner": false,
      "temporaryUntil": null,
      "permissions": ["room.view", "room.create", "room.edit", "staff.view", "staff.create", "staff.edit"]
    },
    {
      "workspaceId": "ws-Y",
      "isOwner": false,
      "temporaryUntil": "2026-12-15T16:59:59.000Z",
      "permissions": ["room.view", "room.edit"]
    }
  ]
}
```

### 9.6 Verify

- [ ] Typecheck pass.
- [ ] Lan (chủ trọ) thao tác mọi API như trước (không hồi quy).
- [ ] An `DELETE /workspaces/ws-X/rooms/:id` → `403`.
- [ ] An `PUT /workspaces/ws-Y/rooms/:id` → `200` trong 10–15/12, `403` trước/sau.
- [ ] An dùng id phòng của Y gọi `/workspaces/ws-X/rooms/:idY` → `404` (scoping).
- [ ] An không thấy nút/không gọi được `/workspaces/ws-Y/staffs` (thiếu `staff.view`) → `403`.
- [ ] Redis `GET perm:user-An` khớp 5.4; `TTL perm:user-An` ≤ thời gian tới mốc gần nhất.
- [ ] Sửa `role-QL` → key `perm:user-An` bị xoá; request tiếp theo tính lại đúng.

---

## 10. Đặc tả BE — Realtime phân quyền

### 10.1 Bảng sự kiện

| Sự kiện | Người nhận (`user:{id}`) | `workspaceId` | Thêm |
|---|---|---|---|
| Sửa `permissions` vai trò | Mọi user có assignment của vai trò | `role.workspaceId` | + emit `ws:{id}` entity `role` |
| Xoá vai trò (không ai giữ) | — | | emit `ws:{id}` entity `role` `deleted` |
| Xoá vai trò `force=true` (tự thu hồi) | Mọi user có assignment bị thu hồi | `role.workspaceId` | Xoá job, `invalidate`, `syncRooms`, emit `ws:{id}` entity `role` `deleted` |
| Gán vai trò tạm | User được gán | `role.workspaceId` | `syncRooms` |
| Chỉnh quyền riêng / reset | User đó | `role.workspaceId` | |
| Thu hồi vai trò tạm | User đó | `role.workspaceId` | `syncRooms` |
| Job start / expire | User đó | `role.workspaceId` | `syncRooms` |
| Đổi vai trò chính (form staff) | User đó | workspace gốc | |
| Xoá nhân sự (xoá mềm) | User đó | workspace gốc | Xoá job, `invalidate`; thu hồi phiên + ngắt socket theo luồng hiện có (`revokeUserSessions`) |

### 10.2 Envelope mẫu

```json
{
  "entity": "permission",
  "action": "updated",
  "workspaceId": "ws-Y",
  "actorId": "user-Lan",
  "at": "2026-12-09T17:00:00.000Z"
}
```

Thin event — **không** gửi `data`. Mobile tự gọi lại `/auth/me/permissions`.

### 10.3 Thứ tự bắt buộc

```
COMMIT transaction
  → permissionService.invalidate(userIds)
  → realtimeService.emit(Rooms.user(id), { entity: PERMISSION, action: UPDATED, workspaceId })
  → realtimeService.syncRooms(id)   (khi quyền truy cập workspace thay đổi)
```

### 10.4 Verify

- [ ] Mở socket của An, Lan thu hồi `as-3` → An nhận event `permission` với `workspaceId = ws-Y`, socket rời room `ws:ws-Y`.
- [ ] Lan gán `as-3` có `startsAt` quá khứ → An join `ws:ws-Y` ngay.
- [ ] Event không chứa `data`.

---

## 11. Đặc tả Mobile

### 11.1 Lõi phân quyền `lib/core/permission/`

| File | Nội dung |
|---|---|
| `permission_keys.dart` | Hằng số `Perm.roomView = 'room.view'`, `Perm.roomCreate`, …, `Perm.staffDelete` |
| `workspace_permission.dart` | Model `WorkspacePermission { workspaceId, isOwner, permissions: Set<String>, temporaryUntil }` |
| `permission_repository.dart` | `fetchMyPermissions()` → `GET /auth/me/permissions` |
| `permission_cubit.dart` | State `Map<String, WorkspacePermission>` + `isLoaded`. Xem 11.2 |
| `permission_extension.dart` | `context.can(String key)`, `context.canAny(List<String>)`, `context.isWorkspaceOwner` |
| `permission_gate.dart` | Widget gate (11.3) |
| `permission_route_guard.dart` | Map route → quyền, dùng trong `GoRouter.redirect` |

### 11.2 `PermissionCubit`

- **Khởi tạo** (khi `AuthBloc` emit `Authenticated`):
  1. Đọc `cached_permissions` từ `FlutterSecureStorage` → emit ngay (stale-while-revalidate, giống `cachedUser`).
  2. Gọi `fetchMyPermissions()` → lưu storage → emit.
- **Làm tươi** khi:
  - Realtime event `entity == permission` (bất kể `workspaceId`; refetch 1 lần, dùng `RefreshCoalescer` để gộp).
  - `IRealtimeClient.onResync`.
  - App `resumed` (cùng chỗ `AuthCheckEvent`).
  - `AuthInterceptor` nhận `403` (callback `onForbidden`).
- **Clear** khi `Unauthenticated` (xoá cả storage).
- Nhận `IRealtimeClient?` optional (dễ mock test, giống `WorkspaceBloc`).
- Huỷ subscription trong `close()`.

```dart
bool can(String workspaceId, String key) {
  final wp = state.byWorkspace[workspaceId];
  if (wp == null) return false;
  return wp.isOwner || wp.permissions.contains(key);
}
```

### 11.3 Widget & helper "lego"

```dart
// Ẩn/hiện 1 phần UI
PermissionGate(
  permission: Perm.roomCreate,
  child: AppButton(text: t('createRoom'), onPressed: _onCreate),
)

// Có fallback (vd: hiển thị disabled hoặc thông báo)
PermissionGate(
  permission: Perm.roomDelete,
  fallback: const SizedBox.shrink(),
  child: IconButton(icon: const Icon(Icons.delete), onPressed: _onDelete),
)

// Bất kỳ quyền nào trong danh sách
PermissionGate.any(
  permissions: [Perm.roomEdit, Perm.roomDelete],
  child: _ActionMenu(),
)

// Trong logic
if (context.can(Perm.staffEdit)) { ... }
```

`PermissionGate` dùng `BlocBuilder<PermissionCubit>` + `ActiveWorkspaceCubit` → tự rebuild khi quyền hoặc workspace đổi.

### 11.4 Gắn vào phần đã có

| Chỗ | Thay đổi |
|---|---|
| `lib/core/widgets/app_sidebar.dart` | `AppSidebarItem` thêm `final String? requiredPermission;` (`null` = ai vào được workspace cũng thấy) |
| `landlord_screen.dart` — `_sidebarItems` | `rooms` → `requiredPermission: Perm.roomView`; `staff` → `Perm.staffView`; `statistics` (Thống kê) → `null` **cố định**: là "trang chủ" của phần Quản lý trọ, ai vào được workspace cũng thấy, **không** có trong catalog. Từng thành phần bên trong Thống kê (vd. doanh thu, công nợ) sau này kiểm tra theo quyền `view` của module nguồn dữ liệu (quy ước X1, mục 15.2), cả BE lẫn Mobile; `roles` → **chỉ chủ trọ** (thêm cờ `ownerOnly: true` trên `AppSidebarItem`, lọc bằng `context.isWorkspaceOwner`) |
| `landlord_screen.dart` — lọc sidebar | **Thay** đoạn lọc cứng hiện tại (`if (!isStaff) ...` ẩn mục `staff` với staff) bằng lọc theo `context.can(item.requiredPermission)`. Nếu `_activeModuleKey` không còn trong danh sách sau khi lọc (vd. vừa bị thu hồi quyền qua realtime) → chuyển về **Thống kê** (luôn có, đã là mục mặc định hiện nay) |
| `landlord_screen.dart` — bottom nav | Giữ nguyên 5 mục; tab "Quản lý trọ" luôn hiện (sidebar bên trong tự lọc). Không phải chủ trọ và quyền ở workspace đang chọn rỗng → sidebar chỉ còn **Thống kê**; trang Thống kê hiển thị `AppEmptyState` `t("noPermissionInWorkspace")` thay cho nội dung |
| `lib/core/router/app_router.dart` | `redirect`: route cần quyền mà không có → về trang chủ + `AppNotification.showWarning(t('errors.forbidden'))` |
| `lib/core/network/api_client.dart` (`AuthInterceptor`) | Thêm callback `onForbidden` (giống `onUnauthorized`) |
| `lib/main.dart` | Thêm `PermissionCubit` vào `MultiBlocProvider`; nối `onForbidden`; connect/clear theo `AuthBloc` |
| `workspace_switcher_sheet.dart` | Hiện workspace được gán tạm + `AppBadge` "Tạm đến 15/12" (`temporaryUntil`) |
| Các màn hình đang mở | Mất `x.view` (do realtime) → pop về trang chủ + `AppNotification.showWarning` |
| `list_room_screen.dart`, `detail_room_screen.dart`, `room_card.dart` | Bọc nút thêm/sửa/xoá/nhân bản bằng `PermissionGate` |
| `list_staff_screen.dart`, `detail_staff_screen.dart`, `staff_card.dart` | Tương tự với `staff.*` |
| `test/widget_test.dart` | Mọi test render `LandlordScreen` cung cấp thêm `PermissionCubit` (mock owner) |

### 11.5 Feature Vai trò `lib/features/role/`

```
lib/features/role/
  data/
    models/
      role_model.dart                 # id, workspaceId, name, description, permissions (Map<String, Map<String,bool>>), assignmentCount
      permission_catalog_model.dart   # module, label, actions[{key,label}]
      role_assignment_model.dart      # id, isPrimary, user, role (kèm permissions), workspace, startsAt, expiresAt, note, status, permissions ({allowed, custom}); getter customKeys + selection (Map<String, Map<String,bool>>)
    role_repository.dart
    role_assignment_repository.dart
  presentation/
    bloc/
      role_bloc.dart / role_event.dart / role_state.dart                 # list + CRUD, RealtimeListSync<RoleModel>, entity 'role'
      staff_role_bloc.dart / ..._event.dart / ..._state.dart               # tab "Vai trò & quyền" của 1 nhân sự: tải, gán tạm, chỉnh, khôi phục, thu hồi
    screens/
      list_role_screen.dart
      role_form_screen.dart
      detail_role_screen.dart          # thông tin + danh sách người đang giữ vai trò (chỉ xem)
      assignment_permission_screen.dart# chỉnh quyền riêng 1 assignment
    widgets/
      permission_matrix.dart           # dùng chung: role form, card assignment (readOnly), màn chỉnh quyền riêng
      staff_role_tab.dart              # nội dung tab "Vai trò & quyền" trong chi tiết nhân sự
      effective_permission_card.dart   # khối "Quyền thực tế"
      role_assignment_card.dart        # card expand của 1 assignment
      assign_role_sheet.dart           # bottom sheet gán vai trò tạm (nhân sự cố định)
      role_card.dart
      delete_role_dialog.dart          # dialog xoá vai trò (thường + cảnh báo có danh sách người giữ)
```

**`PermissionMatrix`**
- Input: `catalog`, `value: Map<String, Map<String, bool>>`, `customKeys: Set<String>` (optional), `onChanged`, `readOnly`.
- Với assignment: `value` = `assignment.selection` (lấy `allowed`), `customKeys` = `assignment.customKeys` (các action có `custom == true`) — cả hai là getter trên `RoleAssignmentModel`, tính từ `permissions` server trả về.
- Mỗi module = 1 card: tiêu đề + checkbox "Chọn tất cả"; mỗi action = 1 checkbox.
- Quy tắc tương tác: tick `create/edit/delete` → tự tick `view`; bỏ `view` → bỏ toàn bộ action module đó.
- Action trong `customKeys` → `AppBadge` "Chỉnh riêng".

**Form nhân sự** (`staff_form_screen.dart`): thêm `AppDropdownField` "Vai trò chính" (danh sách role của workspace, cho phép để trống). Chỉ hiển thị khi `context.isWorkspaceOwner`.

Khi đổi vai trò chính trên form sửa, hiển thị xác nhận: "Các quyền chỉnh riêng của vai trò cũ sẽ bị bỏ." Form nhân sự là **chỗ duy nhất** đổi vai trò chính.

#### 11.5.1 Chi tiết nhân sự: 2 tab

`detail_staff_screen.dart` dùng `DefaultTabController` + `TabBar` (màu `DefaultColors.primary`):
- **Thông tin chung**: nội dung hiện tại, giữ nguyên.
- **Vai trò & quyền** (`StaffRoleTab`): **chỉ hiển thị khi `context.isWorkspaceOwner`** (A1). Người khác chỉ thấy tab Thông tin chung (ẩn `TabBar`).

Dữ liệu: `StaffRoleBloc` gọi `GET /workspaces/:workspaceId/staffs/:id/role-assignments` khi mở tab lần đầu, kéo xuống để làm mới, và tự tải lại khi nhận realtime `permission` / `role`.

```
┌─────────────────────────────────────────┐
│  Thông tin chung │ [Vai trò & quyền]     │
├─────────────────────────────────────────┤
│ QUYỀN THỰC TẾ                         ▾ │
│  Nhà trọ Hoa Sen                        │
│   Phòng trọ: Xem · Thêm · Sửa           │
│   Nhân sự:  Xem · Thêm · Sửa            │
│  KTX Bình Minh                [Tạm]     │
│   Phòng trọ: Xem · Sửa                  │
│                                         │
│ VAI TRÒ CHÍNH                           │
│ ┌─────────────────────────────────────┐ │
│ │ 🛡 Quản lý         [Chính] [1 riêng]│ │
│ │ Nhà trọ Hoa Sen · 6/8 quyền       ▾ │ │
│ └─────────────────────────────────────┘ │
│                                         │
│ VAI TRÒ TẠM                 [+ Gán tạm] │
│ ┌─────────────────────────────────────┐ │
│ │ 🛡 Phụ trách nhân sự                │ │
│ │ Nhà trọ Hoa Sen · [20/12 → 31/12] ▾ │ │
│ └─────────────────────────────────────┘ │
│ ┌─────────────────────────────────────┐ │
│ │ 🛡 Thu ngân     [KTX Bình Minh]     │ │
│ │ [Tạm đến 15/12] · 2/8 quyền       ▾ │ │
│ └─────────────────────────────────────┘ │
└─────────────────────────────────────────┘
```

#### 11.5.2 Khối "Quyền thực tế" (`EffectivePermissionCard`)

- Dữ liệu: `effective` của API trên (quyền **đã merge** theo từng workspace).
- Mặc định **mở** nếu chỉ có 1 workspace, **thu gọn** nếu có nhiều.
- Mỗi workspace: tên + `AppBadge` "Tạm" nếu quyền ở workspace đó chỉ đến từ vai trò tạm; mỗi module 1 dòng liệt kê action đang có. Module có đủ action hiển thị "Toàn quyền".
- Không có quyền nào → "Nhân sự chưa có quyền nào".
- Chỉ xem, không có thao tác.

#### 11.5.3 Card assignment (`RoleAssignmentCard`)

**Thu gọn:**
- Tên vai trò.
- Tên workspace. Nếu khác workspace gốc của nhân sự → `AppBadge` màu khác.
- Trạng thái: `Chính` | `Tạm đến dd/MM` | `Từ dd/MM đến dd/MM` (chưa tới `startsAt`).
- Số quyền đang có / tổng số action trong catalog.
- `AppBadge` "N riêng" nếu `customKeys` không rỗng.

**Mở rộng:**
- `PermissionMatrix(readOnly: true, customKeys: ...)`: checkbox **chỉ xem** (tránh bấm nhầm, tránh trạng thái sửa dở trên nhiều card).
- Ghi chú (`note`) nếu có.
- Nút:

| Loại | Nút |
|---|---|
| Vai trò chính | **Chỉnh quyền riêng** · **Khôi phục theo vai trò** (chỉ hiện khi có `customKeys`) |
| Vai trò tạm | **Chỉnh quyền riêng** · **Khôi phục** (khi có `customKeys`) · **Sửa thời hạn** · **Thu hồi** (đỏ, có dialog xác nhận) |

Thứ tự card: vai trò chính → vai trò tạm cùng workspace gốc → vai trò tạm workspace khác (đã sắp ở backend).

**Trạng thái rỗng:**
- Chưa có vai trò chính → card thông báo "Chưa có vai trò chính — nhân sự chưa có quyền nào" + nút **Gán vai trò chính** (mở form sửa nhân sự).
- Chưa có vai trò tạm → dòng chữ mờ "Chưa có vai trò tạm".

#### 11.5.4 Màn chỉnh quyền riêng (`AssignmentPermissionScreen`)

- Mở từ nút "Chỉnh quyền riêng" của card, nhận `assignment` + `catalog`.
- Tiêu đề: "{Tên vai trò} · {Tên workspace}".
- `PermissionMatrix` cho phép sửa, đánh dấu "Riêng" bằng `AppBadge`. Khi đang sửa, `customKeys` tính lại ngay trên máy: action nào có giá trị đang chọn khác `role.permissions` thì là "Riêng" (cùng công thức với backend `buildAssignmentPermissions`).
- Chú thích: "Các ô đánh dấu Riêng sẽ không thay đổi khi bạn sửa vai trò chung."
- Nút **Lưu** → `PUT /workspaces/{assignment.workspace.id}/role-assignments/{id}` với `permissions` dạng boolean. Bọc `LoadingOverlay`.
- Rời màn khi chưa lưu → dialog xác nhận bỏ thay đổi.

#### 11.5.5 Sheet gán vai trò tạm (`AssignRoleSheet`)

Chỉ mở từ nút **+ Gán tạm** trong tab của nhân sự (nhân sự cố định, không có bước chọn người).

```
┌──────── Gán vai trò tạm cho An ─────────┐
│ Workspace     [Nhà trọ Hoa Sen       ▾] │
│ Vai trò       [Chọn vai trò          ▾] │
│ Từ ngày       [10/12/2026]              │
│ Đến ngày      [15/12/2026]  (bắt buộc)  │
│               Hết hạn lúc 23:59 ngày này │
│ Ghi chú       [Thay Bình nghỉ phép    ] │
│ ▸ Xem quyền của vai trò (2/8)           │
│                                         │
│            [ Gán vai trò ]              │
└─────────────────────────────────────────┘
```

| Field | Widget | Dữ liệu / quy tắc |
|---|---|---|
| Workspace | `AppDropdownField` | Workspace **chủ trọ sở hữu** (`GET /workspaces`, lọc owned). Mặc định = workspace gốc của nhân sự |
| Vai trò | `AppDropdownField` (có search) | `GET /workspaces/:workspaceId/roles` của workspace đã chọn, **ẩn vai trò nhân sự đang giữ**. Đổi workspace → reset vai trò. Bắt buộc (`Validators.required()`) |
| Từ ngày | `AppDatePickerField` | Bắt buộc, mặc định hôm nay, không chọn ngày quá khứ. Gửi `00:00:00` theo giờ thiết bị (kèm offset, vd. `+07:00`) |
| Đến ngày | `AppDatePickerField` | **Bắt buộc** (`Validators.required()`). Phải ≥ Từ ngày (`validateErrors.invalidPeriod`). Gửi `23:59:59` theo giờ thiết bị |
| Ghi chú | `AppTextField` | Không bắt buộc |
| Xem quyền | Expand + `PermissionMatrix(readOnly: true)` | Hiện khi đã chọn vai trò |

- Submit → `POST /workspaces/{workspace đã chọn}/role-assignments` với `userId` của nhân sự. Bọc `LoadingOverlay`. Thành công → đóng sheet, `AppNotification.showSuccess`, tab tải lại.
- **Không** chỉnh quyền riêng trong sheet (giữ sheet gọn). Muốn chỉnh → dùng "Chỉnh quyền riêng" trên card mới.
- "Sửa thời hạn" của card dùng lại sheet này ở chế độ sửa (khoá Workspace + Vai trò), gọi `PUT`. Dùng để **gia hạn** hoặc **rút ngắn**; vai trò đã hiệu lực thì khoá luôn "Từ ngày".
- **Chỉ chọn ngày, không chọn giờ** (đơn vị là cả ngày: 00:00 → 23:59:59). Thay ca theo giờ hiếm gặp ở nhà trọ; khi cần thì thêm công tắc "Chọn giờ cụ thể" + time picker, backend không đổi.

#### 11.5.6 Chi tiết vai trò (`DetailRoleScreen`)

- Thông tin vai trò + `PermissionMatrix(readOnly: true)` + nút Sửa / Xoá.
- Danh sách người đang giữ vai trò (chính + tạm), **chỉ xem**; bấm vào → chi tiết nhân sự (tab Vai trò & quyền). **Không** có nút gán từ đây.

#### 11.5.7 Xoá vai trò (`DeleteRoleDialog`)

Dùng chung ở danh sách vai trò và chi tiết vai trò.

**Luồng:**
1. Bấm Xoá:
   - `assignmentCount == 0` → dialog xác nhận thường ("Xoá vai trò {name}?") → đồng ý → `DELETE` (không `force`).
   - `assignmentCount > 0` → gọi thẳng `DELETE` (không `force`) để lấy danh sách người giữ **mới nhất**.
2. Kết quả `DELETE` không `force`:
   - `200` → xoá xong (không ai giữ).
   - `409` + `errors.code == "ROLE_IN_USE"` → mở **dialog cảnh báo** với `errors.holders` (cũng áp dụng khi `assignmentCount` trên máy đã cũ).
3. Trong dialog cảnh báo, tick xác nhận → **Xoá vai trò** → `DELETE ?force=true`, bọc `LoadingOverlay`.
4. Thành công:
   - `primaryRevokedCount > 0` → `AppNotification.showWarning("Đã xoá vai trò. {n} nhân sự hiện chưa có vai trò chính.")` kèm hành động **Xem nhân sự** (mở danh sách nhân sự).
   - Ngược lại → `AppNotification.showSuccess`.
   - Đang ở chi tiết vai trò → pop về danh sách.

```
┌──────────────────────────────────────────┐
│ ⚠  Xoá vai trò "Quản lý"?                │
│                                          │
│ Vai trò đang được gán cho 3 nhân sự:     │
│                                          │
│ Vai trò chính (2)                        │
│  • Nguyễn Văn An                         │
│  • Lê Văn Cường                          │
│ Vai trò tạm (1)                          │
│  • Trần Thị Bình (KTX Bình Minh)         │
│    10/12 → 15/12                         │
│                                          │
│ Sau khi xoá:                             │
│  • 2 nhân sự sẽ KHÔNG còn vai trò chính  │
│    và mất các quyền của vai trò này.     │
│  • Vai trò tạm bị thu hồi ngay.          │
│  • Các quyền chỉnh riêng sẽ bị mất.      │
│  • Không thể hoàn tác.                   │
│                                          │
│ ☐ Tôi hiểu và vẫn muốn xoá               │
│                                          │
│          [ Huỷ ]   [ Xoá vai trò ]       │
└──────────────────────────────────────────┘
```

**Quy tắc UI:**
- Nút **Xoá vai trò** màu đỏ, **disabled** tới khi tick ô xác nhận.
- Mỗi nhóm hiển thị tối đa 5 người, còn lại: "và {n} người khác".
- Dòng "không còn vai trò chính" chỉ hiện khi nhóm Vai trò chính có người; dòng "Vai trò tạm bị thu hồi" chỉ hiện khi nhóm tạm có người.
- Nhân sự tạm từ workspace khác hiển thị kèm tên workspace gốc.
- Nội dung dialog cuộn được nếu dài; nút luôn hiển thị ở đáy.

**Điều hướng**: lối vào là mục sidebar **"Vai trò"** (`key: 'roles'`, chỉ chủ trọ) trong `LandlordScreen` (danh sách vai trò hiển thị ngay trong vùng nội dung như mục Phòng / Nhân sự); thêm route `roleForm`, `roleDetail` trong `app_router.dart`.

### 11.6 i18n Mobile (`assets/translations/vi.json`, `en.json`)

```json
{
  "roles": "Vai trò",
  "createRole": "Tạo vai trò",
  "editRole": "Sửa vai trò",
  "primaryRole": "Vai trò chính",
  "temporaryRoles": "Vai trò tạm",
  "assignTemporaryRole": "Gán vai trò tạm",
  "customizePermissions": "Chỉnh quyền riêng",
  "resetToRole": "Khôi phục theo vai trò",
  "revokeRole": "Thu hồi vai trò",
  "customized": "Chỉnh riêng",
  "temporaryUntil": "Tạm đến {date}",
  "startsFromTo": "Từ {from} đến {to}",
  "temporary": "Tạm",
  "customCount": "{count} riêng",
  "permissionCount": "{granted}/{total} quyền",
  "rolesAndPermissions": "Vai trò & quyền",
  "generalInfo": "Thông tin chung",
  "effectivePermissions": "Quyền thực tế",
  "fullAccess": "Toàn quyền",
  "noPermissions": "Nhân sự chưa có quyền nào",
  "noPermissionInWorkspace": "Bạn chưa được cấp quyền nào trong workspace này",
  "noPrimaryRole": "Chưa có vai trò chính — nhân sự chưa có quyền nào",
  "assignPrimaryRole": "Gán vai trò chính",
  "noTemporaryRoles": "Chưa có vai trò tạm",
  "editPeriod": "Sửa thời hạn",
  "viewRolePermissions": "Xem quyền của vai trò",
  "customizedHint": "Các ô đánh dấu Riêng sẽ không thay đổi khi bạn sửa vai trò chung.",
  "changePrimaryRoleWarning": "Các quyền chỉnh riêng của vai trò cũ sẽ bị bỏ.",
  "revokeRoleConfirm": "Thu hồi vai trò {role} của {name}?",
  "discardChangesConfirm": "Bỏ các thay đổi chưa lưu?",
  "deleteRoleConfirm": "Xoá vai trò {name}?",
  "deleteRoleInUseTitle": "Xoá vai trò \"{name}\"?",
  "deleteRoleInUseDesc": "Vai trò đang được gán cho {count} nhân sự:",
  "deleteRoleAfter": "Sau khi xoá:",
  "deleteRoleLosePrimary": "{count} nhân sự sẽ không còn vai trò chính và mất các quyền của vai trò này.",
  "deleteRoleRevokeTemporary": "Vai trò tạm bị thu hồi ngay.",
  "deleteRoleLoseCustom": "Các quyền chỉnh riêng sẽ bị mất.",
  "cannotUndo": "Không thể hoàn tác.",
  "deleteRoleAcknowledge": "Tôi hiểu và vẫn muốn xoá",
  "deleteRole": "Xoá vai trò",
  "andMorePeople": "và {count} người khác",
  "roleDeletedNoPrimary": "Đã xoá vai trò. {count} nhân sự hiện chưa có vai trò chính.",
  "viewStaffs": "Xem nhân sự",
  "selectAll": "Chọn tất cả",
  "permissionChanged": "Quyền của bạn vừa được cập nhật",
  "fields": {
    "roleName": "Tên vai trò",
    "roleNameHint": "VD: Quản lý, Thu ngân",
    "roleDescription": "Mô tả",
    "startsAt": "Từ ngày",
    "expiresAt": "Đến ngày",
    "expiresAtHint": "Hết hạn lúc 23:59 ngày này",
    "assignmentNote": "Ghi chú",
    "assignmentNoteHint": "VD: Thay Bình nghỉ phép"
  },
  "validateErrors": {
    "invalidPeriod": "Thời gian kết thúc phải sau thời gian bắt đầu"
  },
  "errors": {
    "forbidden": "Bạn không có quyền truy cập chức năng này"
  }
}
```

> `fields.roleName` validate qua `FieldRules` (thêm `FieldRules.roleName()` với `ValidationConfig.roleNameMax = 100`, đồng bộ BE `roleSchema.ts`).

### 11.7 Verify

- [ ] `flutter analyze` pass.
- [ ] `flutter test` pass (kèm test mới cho `PermissionGate`, `PermissionMatrix` quy tắc auto-tick `view` + chế độ `readOnly`, `StaffRoleTab` ẩn với người không phải chủ trọ, `AssignRoleSheet` validate thời hạn).
- [ ] Chạy 2 thiết bị (Lan + An) — xem mục 12.

---

## 12. Kịch bản kiểm thử

Seed: bổ sung vào `UserSeeder` (hoặc seeder mới `RolePermissionSeeder`) đúng dữ liệu mục 5 — Lan đã có (`huybach2002ct@gmail.com`), thêm workspace X/Y, staff An/Bình, roles, assignments.

| # | Kịch bản | Kỳ vọng BE | Kỳ vọng Mobile (An) |
|---|---|---|---|
| T1 | An đăng nhập (12/12) | `/auth/me/permissions` như 9.5 | Switcher thấy X và Y (badge "Tạm đến 15/12") |
| T2 | An ở X mở danh sách phòng | `GET rooms` 200 | Có nút Thêm/Sửa, **không** có nút Xoá |
| T3 | An gọi xoá phòng X (bằng Postman) | `403` | — |
| T4 | An chuyển sang Y | `GET rooms` 200, `GET staffs` 403 | Chỉ có Sửa phòng; tab/màn nhân sự ẩn |
| T5 | Lan bật lại `room.delete` cho An ở X | `as-1.room.delete = {true,false}` | Nút Xoá xuất hiện **ngay** (realtime) |
| T6 | Lan tắt `staff.edit` của vai trò Quản lý | `as-1.staff.edit = false`, `room.delete` (nếu custom) giữ | Nút sửa nhân sự biến mất ngay |
| T7 | Lan thu hồi `as-3` | Assignment soft delete, cache xoá | Y biến mất khỏi switcher; nếu đang ở Y → về trang chủ + cảnh báo |
| T8 | `as-3` tới `expiresAt` | Job chạy, cache xoá | Như T7 |
| T9 | `as-3` có `startsAt` tương lai | Trước mốc: không truy cập Y | Tới mốc: Y xuất hiện |
| T10 | Lan gán vai trò cho staff của chủ trọ khác | `403` | — |
| T11 | Xoá `role-TN` (còn `as-2` chính của Bình, `as-3` tạm của An), chưa xác nhận | `409` + `holders`; dữ liệu không đổi | — |
| T11b | Xoá `role-TN` với `force=true` | Role + `as-2`, `as-3` soft delete; job `as-3` bị xoá; emit `permission` tới Bình, An | Bình: mất toàn bộ quyền ở Y (UI tự ẩn); An: Y biến mất khỏi switcher |
| T11c | Lan xoá nhân sự An | `workspace_staffs` của An + `as-1`, `as-3` (và `as-4` nếu có) đều có `deletedAt`; **không** dòng nào bị xoá cứng; user An `isActive = false`, vẫn còn trong `users`; job của `as-3` bị xoá; `perm:user-An` bị xoá | An bị đăng xuất; card An biến mất khỏi danh sách nhân sự X; vai trò Thu ngân ở Y giảm `assignmentCount` |
| T12 | An mất mạng lúc Lan thu hồi, rồi có mạng lại | — | `onResync` → refetch → UI đúng |
| T13 | Redis down | Middleware vẫn chạy (fallback `persist_redis` / compute) | Không ảnh hưởng |
| T14 | Thêm action `room.export` vào catalog | Bản ghi cũ coi `export = false`, không lỗi | Form hiện checkbox mới |
| T15 | Gán `as-4` (Phụ trách nhân sự, cùng X) cho An, thời điểm 22/12 | Quyền X của An như 5.7, có `staff.delete` | Nút xoá nhân sự xuất hiện ngay; switcher không đổi |
| T16 | `as-4` hết hạn | Quyền X của An quay về `as-1` | Nút xoá nhân sự biến mất ngay |
| T17 | Gán tạm `role-QL` cho An (trùng vai trò chính) | `409` | Dropdown vai trò trong sheet đã ẩn `role-QL`; gọi thẳng API → `409` |

**Kịch bản UI (Lan — chủ trọ):**

| # | Kịch bản | Kỳ vọng |
|---|---|---|
| U1 | Mở chi tiết An | Có 2 tab; tab "Vai trò & quyền" hiện khối Quyền thực tế (X, Y), card Quản lý (badge Chính, 1 riêng), card Thu ngân (badge KTX Bình Minh, Tạm đến 15/12) |
| U2 | Staff có `staff.view` mở chi tiết An | Chỉ thấy tab Thông tin chung |
| U3 | Mở card Quản lý | Checkbox chỉ xem; `room.delete` bỏ tick + badge Riêng; có nút Chỉnh quyền riêng + Khôi phục |
| U4 | Chỉnh quyền riêng → tick `staff.delete` → Lưu | `LoadingOverlay`; quay về tab, card hiện "2 riêng"; khối Quyền thực tế có `staff.delete` ở X |
| U5 | Chỉnh quyền riêng → tick rồi bấm back | Dialog "Bỏ các thay đổi chưa lưu?" |
| U6 | Khôi phục theo vai trò | Card hết badge riêng; quyền về đúng `role-QL` |
| U7 | + Gán tạm → chọn KTX Bình Minh → dropdown vai trò | Chỉ hiện vai trò của Y, **không** có Thu ngân (An đang giữ) |
| U8 | Gán tạm với Đến ngày < Từ ngày | Lỗi validate `invalidPeriod`, không gọi API |
| U9 | Gán tạm thành công | Sheet đóng, thông báo thành công, card mới xuất hiện đúng nhóm/thứ tự |
| U10 | Thu hồi card Thu ngân | Dialog xác nhận → card biến mất; khối Quyền thực tế mất Y |
| U11 | An chưa có vai trò chính | Card rỗng + nút Gán vai trò chính → mở form sửa nhân sự |
| U12 | Đổi vai trò chính trên form sửa | Dialog cảnh báo mất quyền chỉnh riêng |
| U13 | Đang mở tab, `as-3` hết hạn (job) | Tab tự tải lại, card Thu ngân biến mất |
| U14 | Xoá vai trò không ai giữ | Dialog xác nhận thường → xoá → thông báo thành công |
| U15 | Xoá `role-TN` (còn người giữ) | Dialog cảnh báo: nhóm chính (Bình), nhóm tạm (An — Nhà trọ Hoa Sen, 10/12 → 15/12); nút Xoá disabled tới khi tick |
| U16 | Tick → Xoá vai trò | `LoadingOverlay`; cảnh báo "1 nhân sự hiện chưa có vai trò chính" + nút Xem nhân sự; vai trò biến mất khỏi danh sách |
| U17 | Bấm Huỷ trong dialog cảnh báo | Không gọi `force`; dữ liệu không đổi |

---

## 13. Lộ trình triển khai theo Phase (BE + Mobile) & Definition of Done

> Mỗi Phase là **một cụm chức năng trọn vẹn** gồm cả Backend lẫn Mobile, **chạy và test được ngay** sau khi xong. Mỗi Phase = **1 commit/MR** để review riêng.
> Mục 6–11 là **đặc tả kỹ thuật** (tra cứu chi tiết API, code, UI); các Phase dưới đây chỉ ra cần lấy phần nào của đặc tả.

### 13.0 Tổng quan

| Phase | Cụm chức năng | Sau Phase này test được gì | Phụ thuộc | Trạng thái |
|---|---|---|---|---|
| 1 | CRUD Vai trò | Chủ trọ tạo / sửa / xoá vai trò, tick quyền theo catalog | — | ✅ Xong |
| 2 | Gán vai trò chính + tab "Vai trò & quyền" (chỉ xem) | Chọn vai trò khi tạo/sửa nhân sự; xem vai trò + quyền thực tế của nhân sự; sửa vai trò → quyền nhân sự đổi theo | 1 | 🔧 Đã code, chờ test thử |
| 3 | Xoá vai trò đang có người giữ | Popup cảnh báo + tick xác nhận → xoá + tự thu hồi | 2 | 🔧 Đã code, chờ test thử |
| 4 | Chỉnh quyền riêng | Chỉnh quyền riêng 1 nhân sự, khôi phục theo vai trò; sửa vai trò vẫn giữ phần chỉnh riêng | 2 | 🔧 Đã code, chờ test thử |
| 5 | Vai trò tạm | Gán tạm (cùng / khác workspace), sửa thời hạn, thu hồi | 2 | 🔧 Đã code, chờ test thử |
| 6 | Áp dụng phân quyền | **Nhân sự đăng nhập dùng app đúng theo quyền** (BE chặn API, Mobile ẩn/hiện menu, nút) | 2 (nên xong 3–5) | 🔧 Đã code, chờ test thử |
| 7 | Realtime phân quyền + tự hết hạn | Thu hồi/cấp quyền → nhân sự cập nhật ngay; vai trò tạm tự bắt đầu/hết hạn | 6 | 🔧 Đã code, chờ test thử |
| 8 | Seeder + kiểm thử tổng | Chạy toàn bộ mục 12 trên dữ liệu mẫu mục 5 | 7 | 🔧 Seeder xong, BE pass; chờ test thử mobile |

```
Phase 1 ──► Phase 2 ──┬──► Phase 3
                      ├──► Phase 4
                      └──► Phase 5 ──► Phase 6 ──► Phase 7 ──► Phase 8
```

**Definition of Done chung cho MỖI Phase**
- [ ] BE: `npm run typecheck` pass (`npm run build` khi có thêm locales).
- [ ] Mobile: `flutter analyze` + `flutter test` pass (không vỡ test cũ trong `test/widget_test.dart`).
- [ ] Migration (nếu có): generate → **người review đọc file** → mới `npm run migration:run`.
- [ ] i18n đủ cả `vi.json` + `en.json` (BE `src/locales/`, Mobile `assets/translations/`).
- [ ] BE: Zod validate, `CustomResponse`, `AppError`, `createQueryBuilder`, cache qua `CacheService`, realtime emit sau commit.
- [ ] Mobile: Design System widgets, `LoadingOverlay` cho submit, `FieldRules` / `Validators`.
- [ ] Chạy hết mục **"Test thử"** của Phase đó.
- [ ] Commit gợi ý (theo style repo): `feat(roles): <mô tả Phase>`.

---

### Phase 1 — CRUD Vai trò

> ✅ **Đã xong** — commit `feat(roles): chức năng Quản lý vai trò theo từng workspace`. Xem "Ghi chú triển khai" cuối Phase.

**Mục tiêu:** chủ trọ quản lý danh sách vai trò của từng workspace, tick quyền theo catalog.

**Backend**

| # | Việc | Đặc tả |
|---|---|---|
| 1 | Tạo `src/config/permissionCatalog.ts` (catalog) + `src/utils/permission.ts` (kiểu, `rolePermissionsSchema`, 3 hàm còn lại dùng ở Phase sau nhưng viết luôn vì cùng file) | 6 |
| 2 | Entity `Role` + migration `CreateRolesTable` | 4.2 |
| 3 | `RoleRepository` | 7.1 |
| 4 | Module `role` (schema / service / controller / routes), mount `/:workspaceId/roles`. Chỉ chủ trọ: dùng tạm `assertWorkspaceOwner` trong service như các module hiện có | 7.1–7.3 |
| 5 | `assignmentCount` trả `0` (chưa có bảng gán); `DELETE` soft delete thẳng; `PUT` chưa đồng bộ gì | — |
| 6 | API catalog `GET /general/permissions/catalog` (nhãn dịch theo `Accept-Language`) | 7.2, 7.3 |
| 7 | `RealtimeEntity.ROLE`; emit `ws:{workspaceId}` sau create/update/delete | 10.1 |
| 8 | i18n `role.*`, `permission.*` | 7.6 |

**Mobile**

| # | Việc | Đặc tả |
|---|---|---|
| 1 | `RealtimeEntity.role` trong `realtime_event.dart` | — |
| 2 | `features/role/data`: `role_model`, `permission_catalog_model`, `role_repository` (CRUD + catalog) | 11.5 |
| 3 | `RoleBloc` (danh sách + CRUD, `RealtimeListSync`, entity `role`) | 11.5 |
| 4 | Widget `PermissionMatrix` (tick `create/edit/delete` → tự tick `view`; bỏ `view` → bỏ cả module; chế độ `readOnly`) | 11.5 |
| 5 | Màn `list_role_screen`, `role_form_screen` (`AppTextField` tên + mô tả, `PermissionMatrix`), `detail_role_screen` (thông tin + matrix chỉ xem), `role_card` | 11.5, 11.5.6 |
| 6 | Xoá: dialog xác nhận thường | 11.5.7 (phần thường) |
| 7 | Lối vào: thêm mục sidebar **"Vai trò"** (`key: 'roles'`) trong `LandlordScreen`; **chỉ chủ trọ thấy** (mở rộng đoạn lọc `isStaff` hiện có để ẩn thêm mục này) | 11.4 |
| 8 | Route `roleForm`, `roleDetail` trong `app_router.dart` | 11.5 |
| 9 | `FieldRules.roleName()` + `ValidationConfig.roleNameMax = 100` (đồng bộ BE) | 11.6 |
| 10 | i18n | 11.6 |
| 11 | Widget test: `PermissionMatrix` (auto-tick `view`), form vai trò validate tên | 11.7 |

**Không làm ở Phase này:** gán vai trò, danh sách người giữ, popup xoá có người giữ, kiểm tra quyền cho nhân sự.

**Test thử**
1. Chủ trọ đăng nhập → sidebar có mục **Vai trò** → danh sách rỗng.
2. Tạo "Quản lý": chỉ tick `Phòng trọ → Sửa` → `Xem` tự tick. Lưu → hiện trong danh sách.
3. Mở lại form sửa → đúng các ô đã tick. Bỏ `Xem` → cả module bỏ tick.
4. Tạo trùng tên → lỗi `409`. Tên trống / > 100 ký tự → lỗi validate.
5. Gọi API thẳng với `permissions: { invoice: { view: true } }` → `400`.
6. Xoá vai trò → biến mất.
7. Mở 2 thiết bị cùng tài khoản chủ trọ → tạo/sửa/xoá ở máy A, máy B tự cập nhật.
8. Nhân sự đăng nhập → **không** thấy mục Vai trò; gọi API `roles` bằng token nhân sự → `403`.

**Ghi chú triển khai (khác / bổ sung so với đặc tả)**

| Hạng mục | Thực tế |
|---|---|
| Catalog | Tách riêng `src/config/permissionCatalog.ts`; `permission.ts` import lại (đã cập nhật 4.1, 6.1, 6.2) |
| API catalog | `GET /general/permissions/catalog` có gắn `authMiddleware` |
| i18n BE | Mới thêm `role.created/updated/deleted/notFound/nameExists`, `permission.modules.*`, `permission.actions.*`. Còn `role.deletedWithRevoke`, `role.inUse` (Phase 3) và `permission.forbidden` (Phase 6) |
| Mobile — data | Thêm `role_remote_datasource.dart` (gọi API) bên dưới `role_repository.dart`, theo pattern các feature khác |
| Mobile — catalog | Thêm `PermissionCatalogCubit` (`presentation/bloc/permission_catalog_cubit.dart`) để tải catalog cho form / chi tiết vai trò |
| Mobile — Bloc | `RoleBloc` (có realtime) cung cấp ở `main.dart` cho danh sách; route `roleForm` / `roleDetail` tự tạo `RoleBloc` + `PermissionCatalogCubit` riêng. Danh sách tải lại khi form trả về `true` |
| Mobile — i18n | Key thực tế: `roles`, `roleTotal`, `createRole`, `editRole`, `roleCreateSubtitle`, `roleSearchHint`, `roleEmptyTitle/Subtitle`, `roleCreate/Update/DeleteSuccess`, `deleteRoleConfirm`, `roleDetailTitle`, `rolePermissions`, `roleGrantedCount`, `permissionCount`, `selectAll`, `fields.roleName/roleNameHint/roleDescription/roleDescriptionHint`. Các key khác ở 11.6 để Phase sau |
| Test | `test/features/role/role_test.dart`: `PermissionMatrix.toggle`/`toggleAll`, widget `PermissionMatrix` (auto-tick `view`, `readOnly`), `FieldRules.roleName`, `RoleFormScreen` (tên trống, > 100 ký tự, gửi đúng body) |
| Verify | `npm run typecheck` ✅ · `flutter analyze` ✅ · `flutter test` ✅ (204 test) |

**Điểm để ý (chưa xử lý, chấp nhận ở Phase 1)**
- Kiểm tra trùng tên phân biệt hoa/thường (`Quản lý` ≠ `quản lý`).
- Hai request tạo cùng tên gần như đồng thời → request sau bị unique index chặn nhưng trả `500` thay vì `409`.

---

### Phase 2 — Gán vai trò chính + tab "Vai trò & quyền" (chỉ xem)

**Mục tiêu:** chọn vai trò chính cho nhân sự; xem vai trò và quyền thực tế của nhân sự; sửa vai trò thì quyền của nhân sự đổi theo.

**Backend**

| # | Việc | Đặc tả |
|---|---|---|
| 1 | Entity `RoleAssignment` + migration `CreateRoleAssignmentsTable` (2 partial unique index + check constraint) | 4.3 |
| 2 | `RoleAssignmentRepository`: `findByRole`, `countActiveByRole`, `findPrimaryByUser`, `listByWorkspace`, `listByUserForOwner`, `findEffectiveByUser` | 8.2 |
| 3 | `staffSchema` thêm `roleId`; `createStaff` tạo assignment chính trong transaction; `updateStaff` đổi vai trò chính (chỉ chủ trọ); response thêm `primaryRole` | 8.3 |
| 4 | `deleteStaff`: gom `softRemove` + soft delete assignment vào 1 transaction (chưa có job / cache) | 8.3 |
| 5 | `RoleService`: `assignmentCount` thật; `updateRole` đồng bộ assignment bằng `syncAssignmentWithRole` trong transaction | 7.4 |
| 6 | `PermissionService.computeUserPermissions(userId)` — **chỉ phần tính**, chưa cache, chưa middleware | 9.1 (bước `compute`) |
| 7 | API `GET /workspaces/:workspaceId/staffs/:id/role-assignments` (chủ trọ) trả `effective` + `assignments` | 8.4, 8.6 |
| 8 | API `GET /workspaces/:workspaceId/role-assignments?roleId=` (danh sách người giữ, cho màn chi tiết vai trò) | 8.4 |
| 9 | i18n | 8.8 |

**Mobile**

| # | Việc | Đặc tả |
|---|---|---|
| 1 | `role_assignment_model` (getter `selection`, `customKeys`) + repository | 11.5 |
| 2 | Form nhân sự: `AppDropdownField` "Vai trò chính" (chỉ chủ trọ, cho phép trống); đổi vai trò khi sửa → dialog cảnh báo | 11.5 (form nhân sự) |
| 3 | `detail_staff_screen`: 2 tab (tab 2 chỉ chủ trọ) | 11.5.1 |
| 4 | `StaffRoleBloc` + `StaffRoleTab`: `EffectivePermissionCard`, `RoleAssignmentCard` **chỉ xem** (chưa có nút thao tác), trạng thái rỗng + nút "Gán vai trò chính" | 11.5.1–11.5.3 |
| 5 | `detail_role_screen`: danh sách người đang giữ (chỉ xem, bấm → chi tiết nhân sự) | 11.5.6 |
| 6 | i18n; widget test tab ẩn với người không phải chủ trọ | 11.6, 11.7 |

**Không làm ở Phase này:** chỉnh quyền riêng, vai trò tạm, popup xoá có người giữ, chặn quyền nhân sự.

**Test thử**
1. Tạo nhân sự An, chọn vai trò "Quản lý" → mở chi tiết An → tab **Vai trò & quyền**: khối Quyền thực tế + card Quản lý (badge Chính) đúng quyền.
2. Tạo nhân sự không chọn vai trò → tab hiện trạng thái rỗng; nút "Gán vai trò chính" mở form sửa.
3. Sửa vai trò Quản lý (bỏ `staff.edit`) → kéo làm mới tab của An → quyền đổi theo. Kiểm DB: `role_assignments.permissions` của An đã đổi.
4. Đổi vai trò chính của An trên form sửa → dialog cảnh báo → lưu → tab hiện vai trò mới.
5. Màn chi tiết vai trò → thấy An trong danh sách người giữ; `assignmentCount` đúng.
6. Xoá An → DB: `workspace_staffs` + `role_assignments` của An có `deletedAt`, không dòng nào bị xoá cứng (T11c, phần BE).
7. Gửi `roleId` của workspace khác khi tạo nhân sự → lỗi.

**Ghi chú triển khai (khác / bổ sung so với đặc tả)**

| Hạng mục | Thực tế |
|---|---|
| Migration | `1796962797471-CreateRoleAssignmentsTable.ts` viết tay theo đúng format TypeORM generate (tên PK/FK tính bằng `DefaultNamingStrategy`) vì máy dev lúc code không kết nối được DB. **Chưa chạy** `migration:run`; nên chạy `migration:generate` sau khi run để chắc không còn diff |
| Repository | Không có `findByRole` / `findPrimaryByUser` / `countActiveByRole` riêng. Thay bằng: `countActiveByRoles(roleIds)` (1 câu `GROUP BY` cho cả trang danh sách), `findPrimaryByUsers(userIds)` (gắn `primaryRole` cho danh sách nhân sự). Trong transaction dùng `manager.findBy(RoleAssignment, { roleId \| userId })` (truy vấn 1 điều kiện) |
| Repository bổ sung | `WorkspaceStaffRepository.findByUserIds` (workspace gốc + `staffId` của người giữ vai trò — dùng lại ở Phase 3 cho `holders`), `WorkspaceRepository.findIdsByOwner` |
| `PermissionService` | Chỉ có `computeUserPermissions(userId)` (chưa cache, chưa TTL) |
| Đổi vai trò chính | Tìm vai trò chính cũ **không join `role`** để soft delete được cả assignment có vai trò đã xoá (Phase 1 xoá vai trò chưa thu hồi assignment) |
| API người giữ | `GET /workspaces/:workspaceId/role-assignments?roleId=` trả thêm `user: { id, fullName, email, staffId, homeWorkspace }` (`staffId` để mobile mở chi tiết nhân sự) |
| i18n BE | Không thêm key mới (Phase 2 chỉ dùng `role.notFound`, `staff.notFound`). Key `roleAssignment.*` (8.8) để Phase 4–5 |
| Mobile — chủ trọ | Chưa có `PermissionCubit` → thêm tạm `context.isWorkspaceOwnerOf(workspaceId)` ở `lib/core/permission/permission_extension.dart` (so `workspace.userId` với user đăng nhập, ADMIN = true). Phase 6 thay bằng `context.isWorkspaceOwner` |
| Mobile — data | `role_assignment_model.dart` (+ `PermissionStateModel`, `WorkspaceBriefModel`, `RoleHolderUserModel`, `EffectivePermissionModel`, `StaffRoleAssignmentsModel`), `role_assignment_remote_datasource.dart`, `role_assignment_repository.dart`. `StaffModel` thêm `primaryRoleId`, `primaryRoleName` |
| Mobile — form nhân sự | Dropdown dùng giá trị `''` = "Không có vai trò" (vì `AppDropdownField` bỏ qua lựa chọn `null`). Sửa: chỉ gửi `roleId` khi đổi; dialog cảnh báo chỉ hiện khi đang có vai trò cũ |
| Mobile — chi tiết nhân sự | Route `staffDetail` cung cấp `StaffRoleBloc` + `PermissionCatalogCubit` (lazy, chỉ tạo khi chủ trọ mở tab); nhận thêm `initialTabIndex`. "Gán vai trò chính" mở form sửa (form lưu xong thì chi tiết đóng như hiện tại) |
| Mobile — chưa làm ở Phase 2 | Badge "Tạm" ở Quyền thực tế, badge "N riêng", badge workspace khác, nhóm "Vai trò tạm" (Phase 4–5) |
| Mobile — chi tiết vai trò | Danh sách người giữ dùng `FutureBuilder` trong màn; bấm → tải `StaffModel` rồi mở chi tiết nhân sự ở tab "Vai trò & quyền" |
| Test | `test/features/role/staff_role_test.dart`: parse `RoleAssignmentModel` (`selection`, `customKeys`), tab ẩn với người không phải chủ trọ, tab hiện quyền thực tế + card vai trò chính / trạng thái rỗng, form nhân sự ẩn ô vai trò với người không phải chủ trọ + gửi `roleId` khi tạo |
| Verify | `npm run typecheck` ✅ · `flutter analyze` ✅ · `flutter test` ✅ (211 test). Chưa chạy migration + "Test thử" trên app |

**Điểm để ý**
- ~~`computeUserPermissions` vẫn cộng quyền từ vai trò chính cho nhân sự đang **nghỉ phép**~~ → ✅ Đã chốt ở Phase 6 (2026-12-11): nhân sự không còn membership đang làm việc (thử việc / đang làm) → **bỏ qua mọi assignment** (chính + tạm, mọi workspace). Dữ liệu assignment giữ nguyên, đi làm lại là có quyền lại.

---

### Phase 3 — Xoá vai trò đang có người giữ

**Mục tiêu:** xoá vai trò còn người giữ bằng popup cảnh báo + xác nhận, tự thu hồi.

**Backend**

| # | Việc | Đặc tả |
|---|---|---|
| 1 | `findHoldersByRole` | 8.2 |
| 2 | `deleteRole`: không ai giữ → xoá; còn người giữ + không `force` → `409` kèm `holders`; `force=true` → transaction xoá vai trò + thu hồi (chưa có job / cache để dọn) | 7.5 |
| 3 | i18n `deletedWithRevoke`, `inUse` | 7.6 |

**Mobile**

| # | Việc | Đặc tả |
|---|---|---|
| 1 | `DeleteRoleDialog` đầy đủ: nhánh `409` → dialog cảnh báo (nhóm chính/tạm, tối đa 5 người, tick xác nhận, nút đỏ) → gọi `force=true` | 11.5.7 |
| 2 | Thông báo sau khi xoá + nút "Xem nhân sự" | 11.5.7 |
| 3 | i18n | 11.6 |

**Test thử:** U14–U17; T11, T11b (phần dữ liệu — phần realtime test ở Phase 7). Sau khi xoá, mở tab của nhân sự từng giữ vai trò → card đã biến mất, trạng thái "Chưa có vai trò chính".

**Ghi chú triển khai (khác / bổ sung so với đặc tả)**

| Hạng mục | Thực tế |
|---|---|
| Repository | Không thêm `findHoldersByRole`: dùng lại `listByWorkspace(workspaceId, { roleId })` (đã join `user`, lọc chưa xoá + chưa hết hạn). Workspace gốc của người giữ tạm lấy qua `WorkspaceStaffRepository.findByUserIds` |
| `deleteRole` | Luôn trả `{ revokedCount, primaryRevokedCount }` (không ai giữ → `0, 0`, message `role.deleted`; có thu hồi → `role.deletedWithRevoke`). `force` parse bằng `deleteRoleQuerySchema` (`"true"`/`"1"`). Transaction: `softRemove` role + `softRemove` assignment đang giữ. Chưa có job / cache / emit `permission` (Phase 6–7) |
| `409` holders | Mỗi người: `userId`, `fullName`, `email`; nhóm `temporary` thêm `homeWorkspace { id, name }`, `startsAt`, `expiresAt` |
| Mobile — data | `RoleHolderBriefModel`, `RoleHoldersModel`, `RoleDeleteResultModel` trong `role_model.dart`; `deleteRole(..., {force})` trả `RoleDeleteResultModel` |
| Mobile — Bloc | `RoleDeleteEvent.force`; state mới `RoleDeleteInUse(holders)` khi `409 ROLE_IN_USE`, sau đó emit lại `RoleLoaded` trước đó để danh sách không kẹt ở trạng thái tải; `RoleDeleteSuccess.result` |
| Mobile — dialog | `delete_role_dialog.dart`: `DeleteRoleDialog.request` (`assignmentCount == 0` → xác nhận thường; `> 0` → gọi `DELETE` luôn), `confirmForce` (dialog cảnh báo → `force=true`), `showResult` (cảnh báo + "Xem nhân sự" khi `primaryRevokedCount > 0`) |
| Mobile — điều hướng | Chi tiết vai trò xoá xong `pop(RoleDeleteResultModel)` → danh sách hiện thông báo. "Xem nhân sự" chuyển sidebar sang mục Nhân sự qua callback `ListRoleScreen.onViewStaffs` (truyền từ `LandlordScreen`) |
| Test | `test/features/role/role_test.dart`: bloc `409` → `RoleDeleteInUse` rồi trả lại `RoleLoaded`; `force` → `RoleDeleteSuccess` kèm số thu hồi; dialog cảnh báo (tối đa 5 người + "và n người khác", hiện workspace gốc của người giữ tạm, nút Xoá chỉ bật sau khi tick) |
| Verify | `npm run typecheck` ✅ · `npm run build` ✅ · `flutter analyze` ✅ · `flutter test` ✅ (214 test). Chưa chạy "Test thử" trên app |

---

### Phase 4 — Chỉnh quyền riêng

**Mục tiêu:** chủ trọ chỉnh quyền riêng cho 1 nhân sự; khôi phục theo vai trò.

**Backend**

| # | Việc | Đặc tả |
|---|---|---|
| 1 | `GET /role-assignments/:id` | 8.4 |
| 2 | `PUT /role-assignments/:id` với `permissions` → `buildAssignmentPermissions(role, selected)` (áp dụng cả vai trò chính) | 8.4, 8.6 |
| 3 | `POST /role-assignments/:id/reset` → `buildAssignmentPermissions(role)` | 8.4 |
| 4 | i18n | 8.8 |

**Mobile**

| # | Việc | Đặc tả |
|---|---|---|
| 1 | `AssignmentPermissionScreen` (matrix sửa được, badge "Riêng" tính ngay trên máy, dialog bỏ thay đổi) | 11.5.4 |
| 2 | Card: nút **Chỉnh quyền riêng**, **Khôi phục theo vai trò** (khi có chỉnh riêng), badge "N riêng" | 11.5.3 |
| 3 | i18n | 11.6 |

**Test thử:** U3–U6; sau đó sửa vai trò chung → phần đã chỉnh riêng của An **giữ nguyên**, phần còn lại đổi theo (đúng bảng 5.5, 5.6).

**Ghi chú triển khai (khác / bổ sung so với đặc tả)**

| Hạng mục | Thực tế |
|---|---|
| Repository | Thêm `findByIdAndWorkspace(id, workspaceId)` (dùng `holdingQuery`: assignment đã hết hạn / vai trò đã xoá → `404 roleAssignment.notFound`) |
| `PUT /role-assignments/:id` | Phase 4 chỉ nhận `{ permissions }` (**bắt buộc**). Phase 5 mở rộng `startsAt?`, `expiresAt?`, `note?` và đổi `permissions` thành optional. Chưa `invalidate` cache / emit `permission` (Phase 6–7) |
| `POST /:id/reset` | `buildAssignmentPermissions(role.permissions)`, trả assignment như `GET /:id` |
| i18n BE | Mới thêm `roleAssignment.updated/reset/notFound`. Các key còn lại của 8.8 để Phase 5 |
| Mobile — data | `IRoleAssignmentRepository.updatePermissions(workspaceId, id, permissions)`, `resetToRole(workspaceId, id)`; `workspaceId` = `assignment.workspace.id`. Mobile chưa dùng `GET /:id` (màn chỉnh quyền nhận `assignment` từ card) |
| Mobile — màn chỉnh quyền | `AssignmentPermissionScreen` (route `AppRoutes.assignmentPermission`, `extra: { assignment, catalog }`) gọi thẳng repository, `LoadingOverlay`, lưu xong `pop(true)` → tab tải lại. "Riêng" tính trên máy theo catalog; `PopScope` hỏi "Bỏ thay đổi?" khi có thay đổi chưa lưu |
| Mobile — khôi phục | Có thêm **dialog xác nhận** trước khi khôi phục (đặc tả không ghi). `StaffRoleBloc` thêm `StaffRoleResetEvent` + state `StaffRoleActionInProgress/Success/Failure` (đều kế thừa `StaffRoleLoaded` để tab giữ nội dung; Phase 5 dùng lại cho gán tạm / thu hồi) |
| Mobile — widget | `PermissionMatrix.customKeys` → `AppBadge` "Chỉnh riêng" (màu `secondary`) ở cả chế độ chỉ xem và sửa. `RoleAssignmentCard`: badge "N riêng", nút "Chỉnh quyền riêng" / "Khôi phục theo vai trò" chỉ hiện khi truyền callback (nút khôi phục chỉ khi có `customKeys`) |
| Mobile — i18n | `customizePermissions`, `resetToRole`, `resetToRoleConfirm`, `customized`, `customCount`, `customizedHint`, `discardChangesTitle`, `discardChangesConfirm`, `discard`, `roleAssignmentUpdateSuccess`, `roleAssignmentResetSuccess` |
| Test | `test/features/role/staff_role_test.dart` nhóm "Chỉnh quyền riêng (Phase 4)": badge "N riêng" + khôi phục (gọi đúng `workspaceId`/`id`, tab tải lại), ẩn nút khôi phục khi không có chỉnh riêng, badge Riêng tính lại khi tick + body gửi đi, dialog bỏ thay đổi, back không hỏi khi chưa đổi |
| Verify | `npm run typecheck` ✅ · script nháp `buildAssignmentPermissions` khớp bảng 5.6 ✅ · `flutter analyze` ✅ · `flutter test` ✅ (219 test). Chưa chạy "Test thử" trên app |

---

### Phase 5 — Vai trò tạm

**Mục tiêu:** gán vai trò tạm cho nhân sự (cùng workspace hoặc workspace khác cùng chủ trọ), sửa thời hạn, thu hồi.

**Backend**

| # | Việc | Đặc tả |
|---|---|---|
| 1 | `POST /role-assignments` (tạm, `expiresAt` bắt buộc), `PUT` đổi thời hạn, `DELETE` thu hồi | 8.4 |
| 2 | Ràng buộc R1–R6 | 8.5 |
| 3 | `status` (`upcoming` / `active`); vai trò tạm hết hạn tự biến mất nhờ điều kiện `expiresAt > NOW()` trong query (**chưa** cần job) | 4.4, 8.6 |
| 4 | i18n | 8.8 |

**Mobile**

| # | Việc | Đặc tả |
|---|---|---|
| 1 | `AssignRoleSheet` (chọn workspace của chủ trọ → vai trò, ẩn vai trò đang giữ; từ ngày / đến ngày bắt buộc; ghi chú; xem quyền) | 11.5.5 |
| 2 | Chế độ "Sửa thời hạn" (khoá workspace + vai trò) | 11.5.5 |
| 3 | Card: nút **Sửa thời hạn**, **Thu hồi** (dialog xác nhận); badge workspace khác, trạng thái `Tạm đến dd/MM` / `Từ dd/MM đến dd/MM`; thứ tự nhóm | 11.5.3 |
| 4 | i18n; widget test validate thời hạn | 11.6, 11.7 |

**Test thử:** U7–U10; T15, T17 (phần dữ liệu); gán tạm vai trò của workspace Y cho An → khối Quyền thực tế của An có thêm Y. Hết hạn: gọi API với `expiresAt = now + 2 phút` → sau 2 phút kéo làm mới tab → card biến mất.

**Ghi chú triển khai (khác / bổ sung so với đặc tả)**

| Hạng mục | Thực tế |
|---|---|
| Định dạng thời gian | `startsAt` / `expiresAt` dùng `ruleValidates.dateTimeRule()` → chỉ nhận ISO **UTC** (`...Z`), ví dụ `2026-12-15T16:59:59.000Z`. Dạng có offset `+07:00` như ví dụ 8.6 bị `400`. Mobile gửi `toUtc().toIso8601String()` |
| `POST /role-assignments` | R1 → R6 → R2 → R4 → R3. R2 dùng lại `WorkspaceStaffRepository.findByUserIds` (lọc `workspace.userId` = chủ của `:workspaceId`), R3 dùng lại `listByWorkspace({ roleId, userId })`. `startsAt` bỏ trống = `now`. Response = assignment như `GET /:id` (**không** kèm `user` như ví dụ 8.6) |
| Gán lại vai trò đã hết hạn | Assignment tạm hết hạn **không** bị xoá mềm (chỉ lọc bằng `expiresAt > NOW()`) nên vẫn chiếm unique index `(userId, roleId)`. Khi gán lại cùng vai trò, transaction xoá mềm các bản ghi hết hạn đó trước khi tạo mới |
| `PUT /role-assignments/:id` | `permissions` thành optional; thêm `startsAt?`, `expiresAt?`, `note?`. Đổi thời hạn trên vai trò chính → `400 primaryNotAllowed`; thời hạn mới kiểm R4. `note` cho phép cả vai trò chính |
| `DELETE /role-assignments/:id` | Xoá mềm, `data: null`. Vai trò chính → `400 primaryNotAllowed`. Assignment đã hết hạn → `404` |
| Chưa làm (Phase 6–7) | `invalidate` cache, emit `permission`, job start/expire |
| i18n BE | `roleAssignment.created/revoked/duplicated/invalidPeriod/primaryNotAllowed/ownerNotAllowed/userNotInOwnerScope` |
| Mobile — data | `IRoleAssignmentRepository.assignTemporary`, `updatePeriod` (`startsAt` null = không gửi), `revoke` |
| Mobile — sheet | `assign_role_sheet.dart` (`AssignRoleSheet.show`): gọi thẳng repository, lưu xong `pop(true)` → tab tải lại (giống màn chỉnh quyền riêng). Loading dùng `LoadingScreen.show/hide` (không dùng `LoadingOverlay` vì `StackFit.expand` làm sheet cao hết màn hình). Danh sách workspace lấy từ `ActiveWorkspaceCubit` (lọc cùng chủ với workspace gốc của nhân sự), không gọi lại `GET /workspaces`. Ẩn mọi vai trò nhân sự đang giữ (chính + tạm). Sửa thời hạn: khoá Workspace + Vai trò; vai trò đã hiệu lực (`status != upcoming`) khoá luôn "Từ ngày" |
| Mobile — tab | Nhóm **Vai trò tạm** + nút "Gán tạm"; card tạm có badge `Tạm đến dd/MM` / `Từ dd/MM đến dd/MM`, badge tên workspace (màu `secondary`) khi khác workspace gốc, nút Sửa thời hạn / Thu hồi (dialog `isDanger`). `StaffRoleRevokeEvent` dùng chung `_runAction` với khôi phục. Khối Quyền thực tế: badge **Tạm** cho workspace không có vai trò chính của nhân sự. `StaffRoleTab` nhận thêm `userId`, `staffName` |
| Mobile — nút Thu hồi | `AppButton` chưa có kiểu "danger" → dùng `outline` + icon đỏ; dialog xác nhận màu đỏ |
| Test | `test/features/role/staff_role_test.dart` nhóm "Vai trò tạm (Phase 5)": card tạm + badge workspace khác + badge Tạm + thu hồi, nhãn `Từ … đến …`, sheet bắt buộc vai trò / đến ngày + ẩn vai trò đang giữ, lỗi `invalidPeriod`, sửa thời hạn vai trò đã hiệu lực (không gửi `startsAt`, `expiresAt` = 23:59:59) |
| Verify | `npm run typecheck` ✅ · `flutter analyze` ✅ · `flutter test` ✅ (224 test). Chưa chạy "Test thử" trên app (máy dev không có DB) |

---

### Phase 6 — Áp dụng phân quyền (nhân sự dùng app theo quyền)

**Mục tiêu:** quyền bắt đầu có hiệu lực thật: BE chặn API, Mobile ẩn/hiện theo quyền.

**Backend**

| # | Việc | Đặc tả |
|---|---|---|
| 1 | `PermissionService`: thêm cache `perm:{userId}` (TTL theo mốc gần nhất), `getWorkspacePermissions`, `getMyPermissions`, `invalidate` | 9.1 |
| 2 | Gọi `invalidate` ở **mọi** chỗ ghi: sửa/xoá vai trò, gán, chỉnh riêng, khôi phục, thu hồi, đổi vai trò chính, xoá nhân sự | 9.1, 10.1 |
| 3 | Middleware `requirePermission`, `requireWorkspaceAccess`, `requireWorkspaceOwner` | 9.2 |
| 4 | Gắn vào route `rooms`, `staffs`, `roles`, `role-assignments`, `GET /workspaces/:id`; bỏ `assertWorkspaceOwner` trong `RoomService`/`StaffService`/`RoleService` (giữ lọc `workspaceId`) | 9.3, 9.4 |
| 5 | Luật A6 trong `StaffService` (không sửa/xoá chính mình, `roleId` chỉ chủ trọ) | 9.4 |
| 6 | `GET /auth/me/permissions` | 9.5 |
| 7 | `getWorkspaces`, `getWorkspaceById`, `resolveRooms` tính thêm workspace có vai trò tạm | 9.4 |

**Mobile**

| # | Việc | Đặc tả |
|---|---|---|
| 1 | `lib/core/permission/`: `permission_keys`, `workspace_permission`, `permission_repository`, `PermissionCubit` (cache storage + làm tươi khi đăng nhập / resume / `403`), `context.can`, `PermissionGate` | 11.1–11.3 |
| 2 | `main.dart`: provider `PermissionCubit`, nối `onForbidden` của `AuthInterceptor`, clear khi đăng xuất | 11.4 |
| 3 | Sidebar: `AppSidebarItem.requiredPermission`; **thay** đoạn lọc `isStaff` bằng `context.can`; mục **Vai trò** chỉ chủ trọ; **Thống kê** luôn hiện (không phân quyền), hiển thị empty state khi nhân sự chưa có quyền nào | 11.4 |
| 4 | `PermissionGate` cho nút Thêm/Sửa/Xoá/Nhân bản ở màn phòng và nhân sự | 11.4 |
| 5 | Router guard; switcher hiện workspace được gán tạm + badge "Tạm đến dd/MM" | 11.4 |
| 6 | Cập nhật widget test cũ (thêm `PermissionCubit` vào `MultiBlocProvider`), test `PermissionGate` | 11.7 |

**Test thử:** T1–T4, T10, T13; đăng nhập chủ trọ chạy lại thao tác phòng/nhân sự (**không hồi quy**); nhân sự chưa có vai trò → empty state. Lúc này thay đổi quyền chưa realtime: nhân sự cần kéo làm mới / mở lại app để thấy (Phase 7 xử lý).

**Ghi chú triển khai (khác / bổ sung so với đặc tả)**

| Hạng mục | Thực tế |
|---|---|
| Nhân sự tạm nghỉ | Đã chốt: không còn membership đang làm việc → `compute` bỏ qua mọi assignment (chính + tạm) → không truy cập được workspace nào (trừ workspace sở hữu) |
| `PermissionService` | `getUserPermissions` (cache `perm:{userId}` qua `CacheService`, chỉ lưu map `workspaceId → quyền`), `getWorkspacePermissions`, `getMyPermissions` (**luôn tính mới** để có `isOwner` / `temporaryUntil`, đồng thời ghi lại cache), `invalidate`. TTL = `min(3600, expiresAt tạm đang hiệu lực, startsAt sắp tới)`, tối thiểu 1s. Bỏ `computeUserPermissions` (tab "Vai trò & quyền" dùng `getUserPermissions`). Script nháp khớp 5.4 (map + TTL), sắp hiệu lực, tạm nghỉ, chủ trọ |
| `invalidate` | Sửa vai trò (đổi `permissions`), xoá vai trò `force`, tạo / sửa / khôi phục / thu hồi assignment, đổi vai trò chính, đổi trạng thái làm việc, xoá nhân sự; **thêm** tạo / xoá workspace (xoá: chủ trọ + nhân sự + người giữ vai trò của workspace) vì danh sách workspace và room socket giờ lấy từ cache. Luôn gọi **sau commit**, trước `syncRooms` |
| Middleware | `src/middlewares/permissionMiddleware.ts`. `workspaceId` lấy từ `req.params.workspaceId ?? req.params.id`. `requirePermission` / `requireWorkspaceAccess`: workspace không tồn tại → `403` (không còn `404` như `assertWorkspaceAccess` cũ). `requireWorkspaceOwner`: `404` / `403` như cũ |
| Route | `roles`, `role-assignments`: `router.use(requireWorkspaceOwner())` cho cả router. `GET /staffs/:id/role-assignments`: `requireWorkspaceOwner()` |
| Service | Bỏ check quyền trong `RoomService` / `RoleService` / `StaffService` (giữ lọc `workspaceId`); `StaffService` đổi sang `getWorkspaceOrFail` (cần `workspace.code`, `workspace.userId`). `RoleAssignmentService` **giữ** `assertWorkspaceOwner` (cần `workspace.userId` cho R2/R6) + có thêm middleware. Tham số `userRole` không còn dùng ở vài method nhưng giữ chữ ký để không sửa controller |
| A6 | `staff.cannotModifySelf` (`403`) khi sửa / xoá chính mình; gửi `roleId` (tạo) hoặc đổi vai trò chính (sửa) khi không phải chủ trọ → `403 permission.forbidden` |
| Workspace / room socket | `getWorkspaces` (non-admin) = `workspace.id IN (keys của getUserPermissions)`; `getWorkspaceById` bỏ check (đã có `requireWorkspaceAccess`); `RealtimeService.resolveRooms` = `user:{id}` + `ws:{id}` theo keys của map. `findWorkspaceIdsByUser` join `workspace` để loại workspace đã xoá mềm. Xoá `WorkspaceStaffRepository.hasWorkspaceAccess` (không còn dùng) |
| i18n BE | `permission.forbidden`, `staff.cannotModifySelf` |
| Mobile — lõi | `lib/core/permission/`: `permission_keys.dart` (`Perm`), `workspace_permission.dart`, `permission_repository.dart` (gọi thẳng `BaseService`, không tách datasource), `permission_cubit.dart` (`PermissionState.can`, `load` = cache `cached_permissions` → server, `refresh`, `clear`; chưa nghe realtime — Phase 7), `permission_gate.dart` (`PermissionGate`, `PermissionGate.any`; thiếu provider → `fallback`), `permission_route_guard.dart` |
| Mobile — extension | Thêm `context.can` / `context.canAny` (đọc 1 lần, không rebuild — UI cần rebuild dùng `PermissionGate`). **Giữ** `context.isWorkspaceOwnerOf(workspaceId)` (Phase 2) thay vì thêm `context.isWorkspaceOwner` |
| Mobile — `main.dart` | `PermissionCubit` tạo **sau** `ApiClient(...)` (để repository dùng client đã cấu hình); `onForbidden` → `refresh()`; `Authenticated` → `load()`, `Unauthenticated` → `clear()`, resume → `refresh()` |
| Mobile — sidebar | `AppSidebarItem.requiredPermission` + `ownerOnly`. Chưa chọn workspace → giữ đủ mục (mỗi mục tự hiện "Chọn khu trọ" như cũ). Mục đang mở bị ẩn → hiển thị Thống kê (không đổi `_activeModuleKey`, có lại quyền thì quay về). Thống kê: `AppEmptyState` `noPermissionInWorkspace` khi không phải chủ trọ và quyền rỗng |
| Mobile — nút | `RoomCard` / `StaffCard`: callback `onEdit` / `onDuplicate` / `onDelete` thành optional (`null` = ẩn mục menu), list truyền theo `context.can`. Nút Thêm (header + empty state) và nút Sửa / Xoá ở màn chi tiết bọc `PermissionGate` |
| Mobile — router guard | `GoRouter.redirect`: route phòng / nhân sự theo quyền, `roleForm` / `roleDetail` chỉ chủ trọ; quyền chưa tải hoặc thiếu provider → cho qua. Bị chặn → `AppRoutes.wrapper` + `showWarning(errors.forbidden)` |
| Mobile — switcher | Badge `temporaryUntil` ("Tạm đến dd/MM", màu `secondary`) từ `PermissionCubit` |
| Mobile — chưa làm | Ẩn nút Sửa / Xoá trên card của **chính mình** (BE đã chặn `403`); đóng màn đang mở khi mất `x.view` (Phase 7) |
| Mobile — i18n | `noPermissionInWorkspace`, `noPermissionInWorkspaceSubtitle` |
| Test | `test/core/permission/permission_test.dart`: `PermissionState.can`, parse `temporaryUntil`, `PermissionCubit` (cache → server + lưu, lỗi mạng giữ quyền cũ, `clear`), `PermissionGate` (ẩn/hiện, rebuild, fallback khi thiếu provider), sidebar `LandlordScreen` (nhân sự `room.view`, nhân sự chưa có quyền, chủ trọ). Thêm `PermissionCubit` vào `wrapper_screen_test` / `workspace_screen_test` |
| Verify | `npm run typecheck` ✅ · `npm run build` ✅ · `flutter analyze` ✅ · `flutter test` ✅ (233 test). Chưa chạy "Test thử" trên app (máy dev không có DB) |

---

### Phase 7 — Realtime phân quyền + tự bắt đầu / hết hạn

**Mục tiêu:** thay đổi quyền đến nhân sự ngay lập tức; vai trò tạm tự bắt đầu / hết hạn kèm cập nhật UI.

**Backend**

| # | Việc | Đặc tả |
|---|---|---|
| 1 | `permissionService.notifyChanged` (invalidate → emit `permission` tới `user:{id}` → `syncRooms`) ở mọi sự kiện bảng 10.1 | 10.1–10.3 |
| 2 | Queue `src/queues/permission/` (`permissionQueue`, `permissionWorker`): job `start` / `expire` khi tạo/sửa vai trò tạm; xoá job khi thu hồi, xoá vai trò `force`, xoá nhân sự | 8.7 |

**Mobile**

| # | Việc | Đặc tả |
|---|---|---|
| 1 | `PermissionCubit` nghe realtime `permission` + `onResync` (gộp bằng `RefreshCoalescer`) | 11.2 |
| 2 | `StaffRoleTab` / `RoleBloc` tự tải lại khi có `permission` / `role` | 11.5.1 |
| 3 | Đang ở màn mất quyền `x.view` → về trang chủ + cảnh báo; mục sidebar đang mở bị ẩn → chuyển về **Thống kê** | 11.4 |

**Test thử (2 thiết bị: Lan + An):** T5–T9, T11b (phần realtime), T12, T16, U13.

**Ghi chú triển khai (khác / bổ sung so với đặc tả)**

| Hạng mục | Thực tế |
|---|---|
| `notifyChanged` | Đặt ở `RealtimeService.notifyPermissionChanged(userIds, workspaceId?)` (**không** ở `PermissionService`): `RealtimeService` đã inject `PermissionService` (cho `resolveRooms`), đặt ngược lại sẽ vòng phụ thuộc DI. Thứ tự: `invalidate` → emit `permission` `updated` tới `user:{id}` (1 lần emit cho nhiều user) → `syncRooms` từng user. Luôn gọi `syncRooms` (không phân biệt sự kiện có đổi quyền truy cập workspace hay không) cho đơn giản |
| Chỗ gọi | Thay toàn bộ `invalidate` của Phase 6: sửa vai trò (đổi `permissions`), xoá vai trò `force`, tạo / sửa / khôi phục / thu hồi assignment, đổi vai trò chính / trạng thái làm việc, xoá nhân sự, **tạo / xoá workspace** (thiết bị khác của chủ trọ và nhân sự của workspace bị xoá cũng làm tươi quyền). `syncRooms` riêng lẻ trong `StaffService` / `WorkspaceService` bỏ vì đã nằm trong `notifyPermissionChanged` |
| Queue | `src/queues/permission/permissionQueue.ts` (`@singleton()` — 1 kết nối Redis dùng chung, khác `MailQueue`), `permissionWorker.ts`; đăng ký trong `queues/index.ts`. Payload thêm `roleId`. `jobId` = `assignment-{id}-start` / `-expire` (BullMQ không cho `:` trong custom id). `schedule(assignment, workspaceId)` luôn xoá job cũ rồi đặt lại theo `startsAt` / `expiresAt` (mốc đã qua thì bỏ); `delay` cộng thêm **1s** để lúc tính lại quyền assignment chắc chắn đã đổi trạng thái. `removeOnComplete: true`. `schedule` / `cancel` tự bắt lỗi (chỉ log) — job chỉ là tín hiệu, API đã commit không được fail |
| Đặt / xoá job | Tạo vai trò tạm → `schedule`; sửa thời hạn → `schedule` lại; thu hồi → `cancel`; xoá vai trò `force` → `cancel` các assignment tạm; xoá nhân sự → `cancel` mọi assignment vừa thu hồi. **Không** xoá job khi xoá workspace (job chạy sau vẫn vô hại) |
| Worker | `notifyPermissionChanged([userId], workspaceId)` + emit `role` `updated` (`id = roleId`, không `version`) tới `ws:{workspaceId}` → màn của chủ trọ (danh sách vai trò: `assignmentCount`; tab "Vai trò & quyền": trạng thái / card biến mất) tự tải lại — U13 cần vì event `permission` chỉ tới `user:{nhân sự}` |
| Mobile — `PermissionCubit` | Nhận `IRealtimeClient?`; event `permission` (mọi workspace) + `onResync` → `RefreshCoalescer` → `refresh()`. Chỉ khi `state.isLoaded` (đã `clear()` khi đăng xuất thì bỏ qua) |
| Mobile — switcher | `ActiveWorkspaceCubit` **không** tự nghe `permission` (chạy đua với `PermissionCubit` sẽ làm mất cảnh báo "đang ở Y"). `MyApp` nghe `PermissionCubit`: so quyền cũ / mới → `enforcePermissionChange(...)` → nếu tập workspace đổi thì gọi `ActiveWorkspaceCubit.refreshWorkspaces()` (mới, làm mới ngầm qua coalescer) |
| Mobile — rời màn mất quyền | `permission_route_guard.dart`: tách luật dùng chung `_isRouteAllowed` cho `permissionRedirect` và hàm mới `enforcePermissionChange` (đọc `router.state` = route trên cùng, kể cả route `push`). Màn đang mở không còn quyền → `router.go(wrapper)` + `showWarning(errors.forbidden)`. Workspace đang chọn không còn truy cập được → `showWarning(errors.workspaceAccessRevoked)` (switcher tự chuyển sang workspace đầu tiên sau khi làm mới). Mục sidebar đang mở bị ẩn → Thống kê: đã có từ Phase 6 |
| Mobile — `StaffRoleBloc` | Nhận `IRealtimeClient?`; event `role` / `permission` / `onResync` → coalescer → tải lại ngầm, chỉ khi tab đã có dữ liệu và không đang chạy thao tác (khôi phục / thu hồi). Router lấy client qua `RepositoryProvider<IRealtimeClient>` mới trong `MyApp` (`_realtimeClientOf`, thiếu provider → `null`). `RoleBloc` không cần sửa (đã nghe `role` qua `RealtimeListSync`) |
| i18n Mobile | `errors.workspaceAccessRevoked`. BE không thêm key |
| Test | `test/core/permission/permission_test.dart` nhóm "Realtime phân quyền (Phase 7)": `PermissionCubit` gộp event + resync, bỏ qua khi chưa đăng nhập / đã `clear`; `enforcePermissionChange` mất quyền màn đang mở → về trang chủ + cảnh báo, mất workspace đang chọn → cảnh báo. `staff_role_test.dart` nhóm "Realtime (Phase 7)": tải lại khi `role` / `permission` / resync, bỏ qua khi chưa mở tab / entity khác |
| Verify | `npm run typecheck` ✅ · `npm run build` ✅ · `flutter analyze` ✅ · `flutter test` ✅ (237 test). Đã chạy thử queue thật trên Redis local (DB 15, đã dọn): đặt / đặt lại / bỏ mốc đã qua / huỷ job, worker chạy sau mốc ~1s. Chưa chạy "Test thử" 2 thiết bị (máy dev không có DB) |

---

### Phase 8 — Seeder + kiểm thử tổng

| # | Việc |
|---|---|
| 1 | Seeder dữ liệu mục 5 (workspace X/Y, An, Bình, vai trò, assignment) — `UserSeeder` hoặc `RolePermissionSeeder` mới |
| 2 | Chạy toàn bộ mục 12 (T1–T17, U1–U17) |
| 3 | Rà lại checklist mục 14 (rủi ro) |

**Ghi chú triển khai**

| Hạng mục | Thực tế |
|---|---|
| Seeder | `src/seeders/rolePermissionSeeder.ts` (`RolePermissionSeeder`, đăng ký cuối danh sách trong `seeders/index.ts`). Chạy riêng: `npm run seed RolePermissionSeeder`. Cần đã có `UserSeeder` (chủ trọ) + `DataUnitsSeeder` (phường/xã) |
| Dữ liệu | Lan = `huybach2002ct@gmail.com` (giữ nguyên tên "Huy Bách"). X = **Nhà trọ Hoa Sen** (`HOASEN`), Y = **KTX Bình Minh** (`BMINH`), mỗi workspace 3 phòng `P-101..103`. An = `an@roomee.vn` (gốc X, `HOASEN-NV01`), Bình = `binh@roomee.vn` (gốc Y, `BMINH-NV01`), mật khẩu `password`. Vai trò: Quản lý (X), Thu ngân (Y), Phụ trách nhân sự (X, **chưa gán** — dành cho T15). as-1 / as-2 / as-3 đúng mục 5.3 |
| Ngày của as-3 | Tính **theo ngày chạy seed** (giờ VN): `startsAt` = 00:00 của (hôm nay − 2), `expiresAt` = 23:59:59 của (hôm nay + 3) — giữ đúng khoảng cách của plan (10/12 → 15/12, test 12/12) để seed lúc nào cũng còn hiệu lực. as-1 / as-2 bắt đầu cố định 2026-11-01 |
| Chạy lại | Xoá **cứng** X / Y (cascade phòng, nhân sự, vai trò, assignment) + user An / Bình (cascade phiên đăng nhập) rồi tạo mới → đưa kịch bản về trạng thái ban đầu. An / Bình có id mới nên phải đăng nhập lại |
| Cache | Sau khi seed, xoá `perm:{Lan}` (Redis + `persist_redis`), nếu không chủ trọ bị `403` ở X / Y mới tới khi cache hết hạn. CLI seed chạy bằng `tsx` (không có decorator metadata) nên **không** `container.resolve` được → tạo tay `new CacheService(new PersistRedisRepository())` và tự `connectRedis` / `closeRedis`. Hệ quả: `npm run seed` giờ cần `REDIS_URL` |
| Không làm | Seeder **không** đặt job BullMQ cho as-3 (mốc hết hạn cách vài ngày; quyền vẫn đúng nhờ điều kiện thời gian + TTL cache). Muốn test T8 thì sửa thời hạn as-3 trên app (API sẽ đặt job) |
| Kiểm thử BE tự động | Chạy trên DB Postgres tạm + Redis DB 15 (đã xoá sau khi chạy), server thật, gọi API: **58/58 pass** — T1–T7, T8 (job start/expire chạy, quyền mất đúng mốc), T9, T10, T11, T11b, T11c, T15, T16, T17 + seed lại xoá cache `perm:Lan`. Script không commit (chỉ dùng 1 lần) |
| Chưa chạy | Cần thiết bị / thao tác tay: **U1–U17**, phần Mobile của T1–T17 (UI ẩn/hiện, realtime tới máy An), **T12** (mất mạng), **T13** (tắt Redis — không tắt Redis dùng chung của máy dev), **T14** (thêm action vào catalog — chỉ là thay đổi code tạm) |
| Rà mục 14 | Mọi route `rooms` / `staffs` có `requirePermission`; `roles` / `role-assignments` / `staffs/:id/role-assignments` có `requireWorkspaceOwner`. Service phòng lọc theo `workspaceId` (`findByIdAndWorkspace`); gán vai trò của Y qua route X → `404`. Không phát hiện rủi ro mới |

---

## 14. Rủi ro & lưu ý

| Rủi ro | Giảm thiểu |
|---|---|
| Quên gắn `requirePermission` ở route mới | Checklist khi tạo module; review route file |
| IDOR: có quyền ở Y nhưng truyền id tài nguyên của X | Service luôn lọc theo `workspaceId` (giữ nguyên pattern `findByIdAndWorkspace`) |
| Cache lệch khi quên `invalidate` | Gom mọi thay đổi quyền qua `permissionService.notifyChanged`; TTL tối đa 1h làm lưới an toàn |
| Sửa vai trò có nhiều người giữ → transaction dài | Quy mô nhà trọ nhỏ (vài chục bản ghi); nếu lớn thì update bằng 1 câu SQL `jsonb` |
| Nhân sự tự nâng quyền | A1 + A6: chỉ chủ trọ quản lý vai trò & `roleId` |
| Job BullMQ mất | Quyền vẫn đúng nhờ điều kiện thời gian + TTL; mobile refetch khi resume/resync |
| Mobile hiển thị quyền cũ khi offline | Chỉ là UX; BE luôn chặn; `403` → refetch |
| Đồng hồ thiết bị sai | Mobile không tự tính hết hạn; dựa vào server + realtime |

---

## 15. Mở rộng sau này

- Thêm module mới (vd. `invoice: ["view","create","edit","delete","export"]`): sửa catalog + i18n + gắn `requirePermission` vào route + `PermissionGate` ở UI. **Không** cần migration dữ liệu.
- Thêm room realtime theo module (`ws:{id}:{module}`) dựa trên quyền `x.view` trong `resolveRooms`.
- Lịch sử phân quyền (audit log) nếu cần truy vết "ai cấp quyền gì, lúc nào".
- Cho nhân sự quản lý vai trò (bỏ A1) — xem 15.1.
- Quy ước dữ liệu liên module khi làm module mới (hợp đồng, hoá đơn, …) — xem 15.2.

### 15.1 Uỷ quyền quản lý vai trò cho nhân sự (chưa làm)

**Thay đổi kỹ thuật** (không cần migration):
- Catalog thêm `role: ["view", "create", "edit", "delete", "assign"]`.
- Route `roles` / `role-assignments`: đổi `requireWorkspaceOwner()` → `requirePermission("role.xxx")` (chủ trọ vẫn qua vì có full quyền).
- Thêm các luật dưới đây vào `roleService` / `roleAssignmentService` cho người **không phải chủ trọ**.

| # | Luật | Nếu thiếu |
|---|---|---|
| L1 | Chỉ cấp quyền **⊆ quyền thực tế của mình** tại workspace đó (tạo/sửa vai trò, gán, chỉnh quyền riêng) | Tự tạo vai trò full quyền rồi gán cho người khác/cho mình |
| L2 | Chỉ tác động lên vai trò / assignment có quyền **⊆ quyền của mình** | Hạ quyền cấp trên (vd. xoá hết quyền vai trò Quản lý) |
| L3 | **Không** sửa vai trò mình đang giữ; **không** gán / chỉnh / thu hồi / gia hạn assignment của chính mình | Tự giữ quyền khi bị thu hồi, tự gia hạn vai trò tạm |
| L4 | Chỉ gán cho nhân sự **cùng workspace**; gán chéo workspace chỉ chủ trọ | Lộ / tác động nhân sự workspace khác |
| L5 | Tách action `assign` khỏi `edit` | Không thể cho phép "chỉ gán vai trò có sẵn" |

**Mobile:**
- `PermissionMatrix` disable checkbox vượt quyền của người thao tác.
- `AssignRoleSheet`: người không phải chủ trọ chỉ được chọn workspace hiện tại.
- Ẩn thao tác trên chính mình.

**Chấp nhận:** nhân sự có quyền tạm X tạo vai trò chứa X → khi quyền tạm hết hạn, vai trò vẫn giữ X (vai trò thuộc workspace, không thuộc người tạo).

**Ước lượng:** Phase 1–5 của lộ trình nặng thêm ~30–40%.

### 15.2 Quy ước dữ liệu liên module (áp dụng khi làm module mới)

> Chưa cần ở Phase 1–8 (catalog mới có `room`, `staff`; các form vai trò / gán vai trò chỉ chủ trọ dùng). Áp dụng từ module đầu tiên có form chọn dữ liệu của module khác.

#### X1 — Dữ liệu của module B hiển thị trong màn hình module A

- Cần quyền **`B.view`**, kiểm tra ở **backend** (không chỉ ẩn UI).
- Dữ liệu đầy đủ của B → mobile gọi API của B (API tự `requirePermission("B.view")`).
- Bản tóm tắt nhỏ của B nhúng trong API của A (vd. `activeContract` trong chi tiết phòng) → chỉ trả khi user có `B.view`, **không có quyền thì bỏ hẳn field**. Mobile hiển thị phần đó khi field có mặt.

#### X2 — API select cho dropdown

Mỗi module tự triển khai API select của mình (tự quyết định format `label`, sắp xếp, bộ lọc), dùng chung các mảnh hạ tầng để không lặp code.

```
GET /workspaces/:workspaceId/<module>/select?search=&ids=&limit=&<filter riêng của module>
```

| Hạng mục | Quy tắc |
|---|---|
| Kiểm tra | `authMiddleware` + `requireWorkspaceAccess()` — chỉ cần **vào được workspace**, **không** cần `x.view`. Không bao giờ bỏ kiểm tra workspace (chống liệt kê dữ liệu workspace khác) |
| Response | Cố định `[{ "id": string, "label": string }]` cho mọi module |
| Label | Mỗi module tự format (vd. phòng: `"P101 · Tầng 1"`, nhân sự: `"HSEN01-NV01 · Nguyễn Văn An"`). Không chứa dữ liệu nhạy cảm (SĐT, giá, ghi chú); dữ liệu về người chỉ dùng mã + họ tên |
| Tham số chung | `search` (lọc server-side), `ids` (lấy lại giá trị đã chọn khi mở form sửa), `limit` (mặc định 20, tối đa 50) |
| Bộ lọc riêng | Mỗi module khai báo whitelist, chỉ trường không nhạy cảm (vd. `rooms/select?status=available`) |
| Bên nhận | API ghi vẫn kiểm tra id gửi lên **thuộc đúng workspace** (vd. `POST contract` xác nhận `roomId` thuộc `workspaceId`) |
| Loại trừ | Module mà chính tên bản ghi đã nhạy cảm → không mở select, hoặc yêu cầu `x.view` |

**Mảnh dùng chung (Backend):**

| Mảnh | Vị trí đề xuất | Nội dung |
|---|---|---|
| `selectQuerySchema` | `src/utils/ruleValidate.ts` hoặc `src/utils/select.ts` | Zod cho `search`, `ids` (mảng uuid), `limit` (1–50, mặc định 20); module `.extend()` thêm bộ lọc riêng |
| `SelectOption` | `src/utils/select.ts` | `type SelectOption = { id: string; label: string }` |
| `applySelectQuery(qb, query, opts)` | `src/utils/select.ts` | Gắn `search` (ILIKE trên các cột module chỉ định), `ids`, `limit`, `orderBy` vào `createQueryBuilder` |
| `requireWorkspaceAccess()` | `src/middlewares/permissionMiddleware.ts` | Có từ Phase 6 của lộ trình |

Mỗi module chỉ viết: route `GET /select`, method repository dùng `applySelectQuery`, và hàm map bản ghi → `{ id, label }`.

**Mảnh dùng chung (Mobile):**

| Mảnh | Nội dung |
|---|---|
| `SelectOptionModel` | `{ id, label }` → map thẳng sang `AppDropdownOption(value: id, label: label)` có sẵn |
| `SelectOptionRepository.fetch(path, {search, ids, filters})` | Gọi API select bất kỳ theo path |
| `AppDropdownField` | Hiện nhận danh sách tĩnh + `isLoading` + `initialLabel` và tìm kiếm phía client → **dùng được ngay**: tải select (tối đa 50) rồi truyền vào `options`; `initialLabel` dùng khi mở form sửa. Chỉ bổ sung tìm kiếm phía server (gọi lại API theo `search`) khi dữ liệu vượt 50 bản ghi |

Ví dụ:
```json
GET /api/v1/workspaces/ws-X/rooms/select?status=available&search=P1
{
  "success": true,
  "message": "Success",
  "data": [
    { "id": "room-101", "label": "P101 · Tầng 1" },
    { "id": "room-105", "label": "P105 · Tầng 1" }
  ]
}
```

**Đánh đổi đã chấp nhận:** mọi người vào được workspace đều liệt kê được mã + tên bản ghi của các module có select. Đổi lại chủ trọ không cần hiểu module nào phụ thuộc module nào khi cấp quyền (cấp `contract.create` là đủ để tạo hợp đồng).
