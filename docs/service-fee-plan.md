# Kế hoạch triển khai: Phí dịch vụ theo Workspace

> Phạm vi: chủ trọ quản lý danh sách phí dịch vụ của từng workspace (khu trọ) — 4 phí hệ thống mặc định (Điện, Nước, Wifi, Đổ rác) + phí tự tạo; 4 kiểu tính tiền; sửa trực tiếp trên màn hình theo cơ chế khoá/mở; lưu 1 lần theo batch; lịch sử thay đổi giá; phân quyền & realtime.
>
> Trạng thái: ✅ **Đã triển khai xong Phase 1–3** (BE + Mobile + migration + seed + test tự động); còn test UI thủ công trên thiết bị.
>
> 👉 **Làm việc theo mục 6** (lộ trình từng Phase, mỗi Phase gồm cả BE + Mobile, test và review được ngay). Mục 1–5 là đặc tả kỹ thuật để tra cứu.

---

## Mục lục

1. [Mục tiêu & phạm vi](#1-mục-tiêu--phạm-vi)
2. [Quyết định đã chốt](#2-quyết-định-đã-chốt)
3. [Mô hình dữ liệu](#3-mô-hình-dữ-liệu)
4. [Quy tắc nghiệp vụ](#4-quy-tắc-nghiệp-vụ)
5. [Đặc tả API & Mobile](#5-đặc-tả-api--mobile)
6. [**Lộ trình triển khai theo Phase (BE + Mobile)**](#6-lộ-trình-triển-khai-theo-phase-be--mobile)
7. [Kịch bản kiểm thử tổng](#7-kịch-bản-kiểm-thử-tổng)
8. [Rủi ro & lưu ý](#8-rủi-ro--lưu-ý)
9. [Mở rộng sau này](#9-mở-rộng-sau-này)
10. [Checklist cuối task](#10-checklist-cuối-task)

---

## 1. Mục tiêu & phạm vi

### 1.1 Làm gì

- Mỗi workspace có danh sách phí dịch vụ riêng.
- 4 phí hệ thống được **seed thật** khi tạo workspace: Tiền điện, Tiền nước, Wifi, Phí đổ rác.
- Chủ trọ tự tạo thêm phí (gửi xe, giặt, nước bình…), sửa, xoá mềm, ngưng áp dụng — **tất cả trên cùng 1 màn hình** (inline).
- 4 kiểu tính tiền: `BY_METER`, `BY_QUANTITY`, `PER_PERSON`, `PER_ROOM`.
- Màn hình có 2 chế độ: **chỉ đọc** (mặc định) và **chỉnh sửa**; lưu 1 lần bằng nút "Xác nhận".
- Mỗi lần đổi **giá / đơn vị / kiểu tính** → ghi 1 dòng lịch sử (ai đổi, từ bao nhiêu → bao nhiêu, lúc nào); xem qua bottom sheet.
- Nhân sự có quyền `serviceFee.view` / `serviceFee.edit`; thay đổi đồng bộ realtime giữa các thiết bị.

### 1.2 Không làm ở v1

| Không làm | Workaround hiện tại | Xem |
|---|---|---|
| Danh sách → chi tiết → form tạo mới | Sửa inline trên 1 màn hình | D14 |
| Search / filter / sort / phân trang | Danh sách chỉ 4–20 dòng | D14 |
| Giá bậc thang (điện theo bậc) | 1 giá đơn | 9.1 |
| Phí phát sinh 1 lần (sửa điều hòa, phạt vi phạm) | Tách module "Khoản thu khác" sau | 9.2 |
| Override giá riêng từng phòng | Phí áp dụng toàn workspace | 9.3 |
| Định mức miễn phí (VD wifi free 2 người đầu) | Dùng `per_room` hoặc giá 0 | 9.4 |
| Ngày hiệu lực giá mới | Sửa là áp dụng ngay, đã có history truy vết | 9.5 |
| Ghi chỉ số điện/nước, hóa đơn | Module riêng, xem mục 4.5 | 4.5 |

---

## 2. Quyết định đã chốt

| # | Quyết định | Lý do |
|---|---|---|
| D1 | 4 kiểu tính (`by_meter`, `by_quantity`, `per_person`, `per_room`). Mọi kiểu đều là `số lượng × đơn giá`, khác nhau ở **nguồn lấy số lượng** | `chargeType` là hợp đồng dữ liệu với module hóa đơn sau này |
| D2 | Chỉ `by_meter` / `by_quantity` có `unit`; 2 kiểu còn lại **ép `unit = null`** | Tránh dữ liệu vô nghĩa ("Wifi 100k/kWh") |
| D3 | `unit` là `varchar(20)` + danh sách gợi ý ở mobile, **không** tạo bảng `units` | Đơn giản, linh hoạt |
| D4 | Phạm vi = **workspace**, chưa hỗ trợ override theo phòng | Thêm bảng `room_service_fees` sau không phá dữ liệu cũ |
| D5 | 4 phí mặc định là **bản ghi thật** với `code` cố định + `isSystem = true` | Backfill idempotent, không hardcode logic |
| D6 | Giá mặc định của 4 phí = `0` | Chủ trọ tự nhập giá thực tế |
| D7 | Phí hệ thống: **khoá `code`, chặn xoá**, nhưng cho sửa `name / chargeType / unit / price / note / isActive` | Nhiều nơi tính nước theo người, wifi theo người |
| D8 | Lịch sử giá dạng **diff log** (1 dòng = 1 lần đổi), chỉ ghi khi `price`/`unit`/`chargeType` đổi | Khớp UI "chỉ hiện nút khi đã từng đổi" |
| D9 | History ghi **trong cùng transaction** với update, và **đọc bản ghi cũ trước khi normalize `unit`** | Chống lệch sổ, chống mất `unitBefore` |
| D10 | Xoá: phí hệ thống → lỗi tại item; phí tự tạo → xoá mềm | Giữ lịch sử, không mất dữ liệu tham chiếu tương lai |
| D11 | `historyCount` trả trong list để mobile ẩn/hiện nút Lịch sử (1 query `LEFT JOIN + COUNT`, không N+1) | Không gọi N lần |
| D12 | Không dùng `CacheService` cho module này | Dữ liệu vài dòng, đổi rất ít |
| D13 | Realtime: thêm `RealtimeEntity.SERVICE_FEE`, emit tới `Rooms.workspace(workspaceId)`; thao tác batch phát **1 event `BULK_CHANGED`** | `resolveRooms` chỉ cho user join `ws:{id}`, không có room `ws:{id}:module` |
| D14 | **UI 1 màn hình, sửa inline**: không màn chi tiết, không màn form, không search/filter/sort, không phân trang (`GET` trả toàn bộ) | Dữ liệu 4–20 dòng, mỗi dòng 4 field |
| D15 | Khoá/mở chỉnh sửa bằng nút trên header: `Chỉnh sửa` → hiện `Huỷ` + `Xác nhận` | Tránh chạm nhầm khi chỉ muốn xem |
| D16 | Lưu **1 lần, all-or-nothing** qua `PUT /batch` trong 1 transaction | Không có trạng thái "lưu được 2/5 card" |
| D17 | Chống ghi đè: mỗi item gửi kèm `updatedAt`, lệch → `409` toàn request; đang sửa mà có realtime → banner cảnh báo | Tránh mất dữ liệu khi 2 thiết bị cùng sửa |
| D18 | Permission chỉ `view` + `edit` (thêm card / xoá card nằm trong `edit`), bỏ `create` | Batch save thì thêm/xoá chỉ là 2 loại thay đổi trong cùng 1 lần lưu |
| D19 | Lịch sử mở bằng **bottom sheet**, không tạo route màn riêng | Dữ liệu vài dòng, đang đứng ngay trong màn phí |
| D20 | Không có giá bậc thang, không phí 1 lần, không định mức miễn phí ở v1 | Giữ module gọn, thêm sau không phá dữ liệu |
| D21 | **Lối vào theo đúng pattern 2 module đã có (Phòng trọ / Nhân sự)**: mục **sidebar** trong `LandlordScreen` render **inline** (`embedded: true`) + **section** trong `DetailWorkspaceScreen` + route chỉ để deep-link. Cả 2 lối lọc theo `Perm.serviceFeeView`, **không** dùng `isOwner` | Đồng bộ UX toàn app; nhân sự có `view` vẫn vào được như Phòng trọ / Nhân sự |

---

## 3. Mô hình dữ liệu

### 3.1 Enum + helper (`_backend/src/utils/constanst.ts`)

Đặt cạnh `RoomStatus` / `WorkspaceType` để đồng bộ style (snake_case value).

```ts
export enum ServiceFeeChargeType {
  BY_METER = "by_meter", // Theo chỉ số đồng hồ (kWh, m³…)
  BY_QUANTITY = "by_quantity", // Theo số lượng (xe, bình, lượt…)
  PER_PERSON = "per_person", // Theo đầu người (người/tháng)
  PER_ROOM = "per_room", // Theo phòng (phòng/tháng)
}

/** Nguồn sự thật duy nhất: kiểu nào cần đơn vị. Dùng cho Zod, service, mobile, hóa đơn sau này. */
export function serviceFeeRequiresUnit(type: ServiceFeeChargeType): boolean {
  return (
    type === ServiceFeeChargeType.BY_METER ||
    type === ServiceFeeChargeType.BY_QUANTITY
  );
}

/** 4 phí mặc định — seed khi tạo workspace & backfill cho workspace cũ. */
export const DEFAULT_SERVICE_FEES = [
  { code: "electricity", name: "Tiền điện", chargeType: ServiceFeeChargeType.BY_METER, unit: "kWh" },
  { code: "water", name: "Tiền nước", chargeType: ServiceFeeChargeType.BY_METER, unit: "m³" },
  { code: "wifi", name: "Wifi", chargeType: ServiceFeeChargeType.PER_ROOM, unit: null },
  { code: "garbage", name: "Phí đổ rác", chargeType: ServiceFeeChargeType.PER_ROOM, unit: null },
] as const;
```

### 3.2 Bảng `service_fees`

```ts
@Entity({ name: "service_fees" })
@Index("IDX_service_fees_workspace_name_active", ["workspaceId", "name"], {
  unique: true,
  where: '"deletedAt" IS NULL',
})
@Index("IDX_service_fees_workspace_code_active", ["workspaceId", "code"], {
  unique: true,
  where: '"deletedAt" IS NULL AND code IS NOT NULL',
})
export class ServiceFee extends Mixin(AuditableTrait, SoftDeletableTrait) {
  id: string;                       // uuid PK
  workspaceId: string;              // uuid FK workspaces ON DELETE CASCADE
  code: string | null;              // varchar(50) — chỉ phí hệ thống
  name: string;                     // varchar(100)
  chargeType: ServiceFeeChargeType; // enum
  unit: string | null;              // varchar(20)
  price: number;                    // integer, VND, default 0
  note: string | null;              // text
  isSystem: boolean;                // default false
  isActive: boolean;                // default true
  // + AuditableTrait: createdAt, updatedAt, createdBy, updatedBy
  // + SoftDeletableTrait: deletedAt
}
```

`updatedAt` là mốc dùng cho kiểm tra ghi đè (D17) — **đọc nguyên giá trị DB trả về**, không tự sinh ở client.

### 3.3 Bảng `service_fee_price_histories`

**Append-only** — không có API update/delete. Không dùng `AuditableTrait` (cột `updatedAt/updatedBy` là cột chết).

```ts
@Entity({ name: "service_fee_price_histories" })
@Index("IDX_service_fee_price_histories_fee_created", ["serviceFeeId", "createdAt"])
export class ServiceFeePriceHistory {
  id: string;                                  // uuid PK
  serviceFeeId: string;                        // uuid FK service_fees ON DELETE CASCADE
  priceBefore: number;                         // integer
  priceAfter: number;                          // integer
  unitBefore: string | null;                   // varchar(20)
  unitAfter: string | null;                    // varchar(20)
  chargeTypeBefore: ServiceFeeChargeType;      // enum
  chargeTypeAfter: ServiceFeeChargeType;       // enum
  changedBy: string | null;                    // uuid FK users ON DELETE SET NULL
  createdAt: Date;                             // timestamptz
}
```

### 3.4 Migration & backfill

Hai migration riêng:

1. `CreateServiceFeesTable` — tạo enum type + bảng + 2 index unique partial + backfill.
2. `CreateServiceFeePriceHistoriesTable` (Phase 3) — bảng + index.

Backfill (dùng `WHERE NOT EXISTS` thay vì `ON CONFLICT` để không phụ thuộc partial index):

```sql
INSERT INTO service_fees
  ("workspaceId", "code", "name", "chargeType", "unit", "price", "isSystem", "isActive", "createdAt", "updatedAt")
SELECT w.id, v.code, v.name, v.charge_type::service_fees_charge_type_enum, v.unit, 0, true, true, now(), now()
FROM workspaces w
CROSS JOIN (
  VALUES
    ('electricity', 'Tiền điện',    'by_meter', 'kWh'),
    ('water',       'Tiền nước',    'by_meter', 'm³'),
    ('wifi',        'Wifi',         'per_room', NULL),
    ('garbage',     'Phí đổ rác',   'per_room', NULL)
) AS v(code, name, charge_type, unit)
WHERE w."deletedAt" IS NULL
  AND NOT EXISTS (
    SELECT 1 FROM service_fees f
    WHERE f."workspaceId" = w.id AND f.code = v.code AND f."deletedAt" IS NULL
  );
```

> Tên enum type do TypeORM sinh ra khi generate — **đọc lại file migration** rồi sửa câu `::<type>` cho khớp trước khi chạy.

Ngoài migration, **seed trong `WorkspaceService.createWorkspace`** (Phase 1) để workspace mới có ngay 4 phí, nằm **cùng transaction** với `workspace.save()`.

### 3.5 Hợp đồng dữ liệu với module hóa đơn (tương lai)

Ghi 1 comment duy nhất cạnh enum để 2 module không hiểu lệch:

```
by_meter    → quantity = chỉ số cuối kỳ − đầu kỳ   (bảng meter_readings)
by_quantity → quantity = nhập tay mỗi kỳ            (không cộng dồn)
per_person  → quantity = số người đang ở của phòng
per_room    → quantity = 1
```

Hóa đơn **bắt buộc snapshot** `name, chargeType, unit, price` vào dòng hóa đơn khi lập → sửa giá sau này không làm sai hóa đơn cũ.

---

## 4. Quy tắc nghiệp vụ

### 4.1 Validate từng item (trong batch)

| Field | Rule |
|---|---|
| `name` | bắt buộc, 1–100 ký tự, trim; **unique trong workspace** (chỉ tính bản ghi chưa xoá) |
| `chargeType` | `z.nativeEnum(ServiceFeeChargeType)` |
| `price` | int, `0 ≤ price ≤ 1_000_000_000` (VND); **bắt buộc khi `isActive = true`**, không bắt buộc khi phí “Không áp dụng” |
| `unit` | bắt buộc 1–20 ký tự khi `serviceFeeRequiresUnit()` **và `isActive = true`**; **ép `null`** với `per_person`/`per_room` |
| `note` | optional, ≤ 500 ký tự |
| `isActive` | boolean, default `true`. `false` = khu trọ không thu phí này → bỏ qua validate `price`/`unit`; gửi thiếu `price` thì **giữ nguyên giá cũ** trên server |
| `code`, `isSystem` | **không nhận từ client** |
| `fees` (mảng) | 1–50 item / lần lưu |

Quyết định: **ép `null` im lặng** cho `unit` thừa, không trả lỗi (mobile đổi kiểu có thể còn text cũ trong controller).

**Uniqueness phải check trên cả 3 tập**: trong payload, với DB, và loại trừ item đang bị xoá trong chính payload đó (nếu không, đổi tên A↔B trong cùng 1 lần lưu sẽ báo trùng sai).

### 4.2 Quy tắc ghi lịch sử giá

Chỉ ghi khi: `price` **hoặc** `unit` **hoặc** `chargeType` khác **bản ghi hiện tại trong DB** (không tin giá trị client gửi kèm). Không ghi khi đổi `name` / `note` / `isActive`.

Thứ tự bắt buộc trong **1 transaction**:

```
1. đọc toàn bộ fee hiện tại của workspace (1 query)
2. kiểm tra ghi đè (updatedAt) → 409 nếu lệch
3. validate nghiệp vụ (tên trùng, xoá phí hệ thống, unit…) → 400 kèm index
4. với từng item update: so sánh với bản ghi cũ → nếu khác 3 trường thì tạo dòng history
   (đọc unit cũ TRƯỚC khi normalize unit theo chargeType mới)
5. insert / update / soft-delete
6. commit → emit realtime BULK_CHANGED
```

Không ghi history cho item tạo mới (4 phí seed giá 0 sẽ sinh dòng "0 → 0" vô nghĩa; nút Lịch sử chỉ hiện khi `historyCount > 0`).

Trong cùng 1 lần lưu: sửa giá rồi sửa về giá trị cũ → so với DB thấy không đổi → **không** sinh history.

### 4.3 Xoá / ngưng áp dụng

| Trường hợp | Hành vi |
|---|---|
| Item `deleted: true` với phí `isSystem = true` | Lỗi `400` tại item đó (`serviceFee.cannotDeleteSystem`) → không item nào được lưu |
| Item `deleted: true` với phí tự tạo | Xoá mềm (`deletedAt`); history giữ nguyên |
| Ngưng dùng 1 phí hệ thống | `isActive = false` — card vẫn hiện (mờ + badge "Không áp dụng", ẩn dòng preview vì phí không được tính) |
| Thêm card rồi xoá trước khi Xác nhận | Không gửi gì lên server (card chưa có `id`) |

### 4.4 Lưu batch & chống ghi đè

- **All-or-nothing**: nếu 1 item lỗi validate → không item nào được ghi, trả `400` kèm `errors: [{ index, field, message }]` để mobile hiện lỗi đúng card.
- **Chống ghi đè**: item có `id` phải gửi kèm `updatedAt` client đang giữ. Server so với DB:
  - lệch → `409` toàn request, `errors` kèm danh sách `{ index, name }` bị lệch.
  - So sánh bằng epoch ms, **dung sai 1000ms** (tránh sai số serialize `timestamptz` ↔ ISO ms).
  - Item tạo mới: không có `updatedAt`, không check.
- Lỗi "không tìm thấy fee / fee thuộc workspace khác" → `400` tại item (không lộ dữ liệu workspace khác).

### 4.5 Ngoài phạm vi module này

Số lượng khi tính tiền (chỉ số đồng hồ, số người, số lượng thực tế) **không** thuộc module này. Module này chỉ là **bảng đơn giá**. `chargeType` là cầu nối để module Ghi chỉ số / Hóa đơn biết lấy số lượng ở đâu (mục 3.5).

---

## 5. Đặc tả API & Mobile

### 5.1 API

Mount: thêm vào `WorkspaceRoutes` (`/:workspaceId/service-fees`, `mergeParams: true`).

| Method | Path | Quyền | Ghi chú |
|---|---|---|---|
| GET | `/workspaces/:workspaceId/service-fees` | `serviceFee.view` | Trả **toàn bộ** list (không phân trang), sort `isSystem DESC, createdAt ASC` |
| PUT | `/workspaces/:workspaceId/service-fees/batch` | `serviceFee.edit` | Tạo + sửa + xoá mềm trong 1 transaction; trả về list mới |
| GET | `/workspaces/:workspaceId/service-fees/:id/history` | `serviceFee.view` | Không phân trang, sort `createdAt DESC` |

**Không có** `GET /:id`, `POST /`, `PUT /:id`, `DELETE /:id` — UI inline + batch nên không cần.

### 5.2 Response shapes

```jsonc
// GET list — mỗi item (historyCount có từ Phase 3; trước đó không có field này)
{
  "id": "uuid",
  "code": "electricity",        // null với phí tự tạo
  "name": "Tiền điện",
  "chargeType": "by_meter",
  "unit": "kWh",
  "price": 0,
  "note": null,
  "isSystem": true,
  "isActive": true,
  "historyCount": 0,
  "createdAt": "...",
  "updatedAt": "2026-01-10T09:12:00.000Z"   // client giữ lại để check ghi đè
}
```

```jsonc
// PUT /batch — request
{
  "fees": [
    // sửa item đã có (bắt buộc id + updatedAt)
    { "id": "uuid", "updatedAt": "2026-01-10T09:12:00.000Z",
      "name": "Tiền điện", "chargeType": "by_meter", "unit": "kWh",
      "price": 4000, "note": null, "isActive": true },
    // tạo mới (không có id, không có updatedAt)
    { "name": "Gửi xe", "chargeType": "by_quantity", "unit": "xe",
      "price": 50000, "note": null, "isActive": true },
    // xoá mềm
    { "id": "uuid", "updatedAt": "2026-01-10T09:12:00.000Z", "deleted": true }
  ]
}
// response 200: data = mảng service fee mới (cùng shape GET list)
```

```jsonc
// 400 — lỗi validate theo item
{ "success": false, "message": "Dữ liệu không hợp lệ",
  "errors": [ { "index": 1, "field": "unit", "message": "..." } ] }

// 409 — dữ liệu đã thay đổi ở thiết bị khác
{ "success": false, "message": "Dữ liệu vừa được thay đổi ở thiết bị khác",
  "errors": [ { "index": 0, "name": "Tiền điện" } ] }
```

```jsonc
// GET /:id/history — data là mảng (không phân trang)
[
  { "id": "uuid", "priceBefore": 3500, "priceAfter": 4000,
    "unitBefore": "kWh", "unitAfter": "kWh",
    "chargeTypeBefore": "by_meter", "chargeTypeAfter": "by_meter",
    "changedBy": { "id": "uuid", "fullName": "Huy Bach" },
    "createdAt": "..." }
]
```

### 5.3 i18n keys (BE `src/locales/{vi,en}.json`)

```
serviceFee.notFound
serviceFee.nameAlreadyExists
serviceFee.unitRequired
serviceFee.cannotDeleteSystem
serviceFee.staleData
serviceFee.fetchSuccess / updatedSuccess
```

### 5.4 Mobile UI

```
lib/features/service_fee/
  data/
    models/service_fee_model.dart
    models/service_fee_draft.dart              # bản nháp khi đang sửa
    models/service_fee_history_model.dart      # Phase 3
    service_fee_remote_datasource.dart
    service_fee_repository.dart
  presentation/
    bloc/service_fee_bloc.dart
    bloc/service_fee_event.dart
    bloc/service_fee_state.dart
    screens/service_fee_screen.dart             # prop embedded (sidebar vs route)
    widgets/service_fee_card.dart
    widgets/service_fee_history_sheet.dart     # Phase 3
```

**Lối vào — y hệt 2 module đã có (Phòng trọ / Nhân sự): 2 lối vào + 1 route guard**

1. **Sidebar** (`landlord_screen.dart`) — mục thứ 3, ngay dưới "Nhân sự":

   ```dart
   AppSidebarItem(
     key: _serviceFeeModuleKey, // 'service_fees'
     labelKey: 'sidebarServiceFees',
     icon: Icons.receipt_long_outlined,
     activeIcon: Icons.receipt_long,
     requiredPermission: Perm.serviceFeeView,
   ),
   ```

   + `case _serviceFeeModuleKey:` trong `_buildModuleContent` → `_buildServiceFeeTab(wsState)`
   + `_buildServiceFeeTab` render **inline**, copy đúng `_buildStaffTab`: chưa chọn workspace → `AppEmptyState` + nút chọn khu trọ; có workspace →

   ```dart
   BlocProvider<ServiceFeeBloc>(
     key: ValueKey('service-fee-${activeWs.id}'),
     create: (context) =>
         ServiceFeeBloc(realtimeClient: realtimeClientOf(context)),
     child: ServiceFeeScreen(workspaceId: activeWs.id, embedded: true),
   )
   ```

2. **Section trong `DetailWorkspaceScreen`**: `_buildSection` "Quản lý phí dịch vụ" (icon + title + subtitle + chevron) — bọc **`PermissionGate(Perm.serviceFeeView)`**, **không** bọc `if (isOwner)` như section "Quản lý nhân sự".
3. **Route** `AppRoutes.serviceFee = '/service-fee'` **chỉ để deep-link**: `ServiceFeeScreen(embedded: false, workspaceId: ...)` tự dựng `Scaffold` + AppBar có nút back. Đồng thời thêm `AppRoutes.serviceFee: Perm.serviceFeeView` vào `_routePermissions` (`lib/core/permission/permission_route_guard.dart`).

> `ServiceFeeScreen` **bắt buộc có prop `bool embedded = false`** (giống `ListStaffScreen`): `true` → `return content;` trước khi bọc `Scaffold` (không AppBar, không nút back); `false` → bọc `Scaffold` + AppBar như route riêng.

#### Header (vị trí nút "Tạo mới" của module rooms)

```
Phí dịch vụ (4)                         [ Chỉnh sửa ]     ← chỉ đọc
Phí dịch vụ (4)              [ Huỷ ]   [ Xác nhận ]       ← đang sửa
```

- Nút **Chỉnh sửa** chỉ hiện khi có quyền `serviceFee.edit` (bọc `PermissionGate`).
- Nút **Huỷ**: bỏ toàn bộ thay đổi, quay về danh sách đã lưu (có dialog xác nhận nếu đã có thay đổi).
- Nút **Xác nhận**: validate toàn bộ → gọi batch → `LoadingOverlay`; nút bị disable trong lúc gửi.

#### Card

```
┌─────────────────────────────────────────────────┐
│ Tiền điện                    [Hệ thống]    🕘    │   ← chế độ xem
│ [ Theo chỉ số đồng hồ                        ▾ ] │
│ [ kWh                    ] [ 4.000             ] │
│ 4.000 đ/kWh                                      │
└─────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────┐
│ [ Tiền điện                    ]      [Hệ thống] │   ← chế độ sửa
│ [ Theo chỉ số đồng hồ                        ▾ ] │
│ [ kWh                    ] [ 4.000             ] │
│ 4.000 đ/kWh                                      │
└─────────────────────────────────────────────────┘
```

- Cả 2 chế độ **giữ nguyên layout**; chế độ xem chỉ set `enabled: false` (D15). Icon 🗑 chỉ hiện ở chế độ sửa và **ẩn với phí hệ thống**; icon 🕘 chỉ hiện ở chế độ xem và khi `historyCount > 0`.
- Kiểu tính chọn bằng `AppDropdownField` (có sẵn prop `enabled`) — 4 lựa chọn, mỗi lựa chọn kèm mô tả ngắn.
- Đơn vị + giá nằm cùng hàng (`unit` bên trái, `price` bên phải). Đơn vị **chỉ hiện** với `by_meter` / `by_quantity`; với 2 kiểu còn lại thì ô đơn vị ẩn và ô giá chiếm toàn bộ dòng.
- Đơn giá: `ThousandsSeparatorInputFormatter`, parse bằng `FunctionHelper.parseGroupedInt()` (nhớ null-check).
- `isActive`: switch nhỏ trong card (chỉ bật ở chế độ sửa).

#### Preview (1 hàm format duy nhất)

| Kiểu | Preview |
|---|---|
| `by_meter` | `4.000 đ/kWh` |
| `by_quantity` | `50.000 đ/xe` |
| `per_person` | `100.000 đ/người/tháng` |
| `per_room` | `100.000 đ/phòng/tháng` |

Nếu `price = 0` → `Chưa thiết lập giá` (không hiển thị `0 đ/...`).

#### Nút cuối danh sách

`+ Thêm phí dịch vụ` — **chỉ hiện ở chế độ sửa**, disable khi đã đạt 50 phí. Bấm → append card nháp (`name` rỗng, `chargeType = per_room`, `price = 0`, `isActive = true`), focus vào ô tên.

#### Trạng thái & xử lý

| Tình huống | Hành vi |
|---|---|
| Đang xem, có realtime event | Tự refetch (silent), không hiện loading |
| Đang sửa, có realtime event | **Không** tự ghi đè; hiện banner "Dữ liệu vừa thay đổi ở thiết bị khác" + nút "Tải lại" (bỏ thay đổi, tải lại) |
| Xác nhận khi có lỗi | Không gọi API; hiện lỗi inline từng field, **cuộn tới card lỗi đầu tiên** |
| Server trả `400` kèm index | Map lỗi vào đúng card, cuộn tới card đó |
| Server trả `409` | Dialog "Dữ liệu đã thay đổi ở thiết bị khác" + nút "Tải lại" |
| Back / chuyển workspace khi đang sửa và có thay đổi | `PopScope(canPop: false)` + dialog "Bỏ các thay đổi chưa lưu?" |
| Lưu thành công | Thoát chế độ sửa, thay state bằng list server trả về, `AppNotification.showSuccess` |

### 5.5 i18n keys (Mobile `assets/translations/{vi,en}.json`)

Nhóm root: `sidebarServiceFees` (mục sidebar), `serviceFeeTitle`, `serviceFeeCount`, `serviceFeeEdit`, `serviceFeeCancel`, `serviceFeeConfirm`, `serviceFeeAdd`, `serviceFeeEmptyTitle`, `serviceFeeEmptySubtitle`, `serviceFeeSaved`, `serviceFeeSystemBadge`, `serviceFeeInactiveBadge`, `serviceFeeNoPrice`, `serviceFeeHistoryTitle`, `serviceFeeHistoryEmpty`, `serviceFeeStaleTitle`, `serviceFeeStaleDesc`, `serviceFeeReload`, `serviceFeeDiscardTitle`, `serviceFeeDiscardDesc`, `serviceFeeDiscardConfirm`, `serviceFeeMaxReached`.

Nhóm `fields`: `serviceFeeName`, `serviceFeeNameHint`, `serviceFeeChargeType`, `serviceFeeUnit`, `serviceFeeUnitHint`, `serviceFeePrice`, `serviceFeeNote`, `serviceFeeIsActive`.

Nhóm `serviceFee.chargeType.*`: `byMeter`, `byMeterDesc`, `byQuantity`, `byQuantityDesc`, `perPerson`, `perPersonDesc`, `perRoom`, `perRoomDesc`.

Nhóm `validateErrors`: `unitRequired`, `unitRequiredWhenMeter`, `serviceFeeNameExists`, `priceRequired`, `priceOutOfRange`.

---

## 6. Lộ trình triển khai theo Phase (BE + Mobile)

> Mỗi Phase là **một cụm chức năng trọn vẹn** gồm cả Backend lẫn Mobile, **chạy và test được ngay** sau khi xong. Mỗi Phase = **1 commit/MR** để review riêng.

### 6.0 Tổng quan

| Phase | Cụm chức năng | Sau Phase này test được gì | Phụ thuộc | Trạng thái |
|---|---|---|---|---|
| 1 | Nền dữ liệu + Màn xem | Mọi workspace có đủ 4 phí; mở màn hình thấy 4 card chỉ đọc + preview | — | ✅ Hoàn thành (còn test UI thủ công bước 3–8) |
| 2 | Khoá/mở chỉnh sửa + Lưu batch | Bấm Chỉnh sửa → thêm/sửa/xoá card → Xác nhận lưu 1 lần; Huỷ; chống ghi đè; realtime | 1 | ✅ Hoàn thành (còn test UI thủ công bước 1–12) |
| 3 | Lịch sử giá | Đổi giá → icon 🕘 xuất hiện → mở bottom sheet xem lịch sử | 2 | ✅ Hoàn thành (còn test UI thủ công bước 1–8) |

```
Phase 1 ──► Phase 2 ──► Phase 3
```

**Definition of Done chung cho MỖI Phase**

- [ ] BE: `npm run typecheck` pass (`npm run build` khi có thêm locales).
- [ ] Mobile: `flutter analyze` + `flutter test` pass (không vỡ `test/widget_test.dart`).
- [ ] Migration (nếu có): generate → **đọc lại file** → mới `npm run migration:run`; chạy lại lần 2 không lỗi.
- [ ] i18n đủ cả `vi.json` + `en.json` (BE `src/locales/`, Mobile `assets/translations/`).
- [ ] BE: Zod validate, `CustomResponse`, `AppError`, `createQueryBuilder`, realtime emit **sau commit**.
- [ ] Mobile: Design System widgets, `LoadingOverlay` khi submit, `FieldRules`/`Validators`, format tiền bằng helper.
- [ ] Chạy hết mục **"Test thử"** của Phase đó.
- [ ] Commit gợi ý: `feat(service-fees): <mô tả Phase>`.

---

### Phase 1 — Nền dữ liệu + Màn xem (chỉ đọc)

**Mục tiêu:** có dữ liệu 4 phí cho **mọi** workspace (cũ + mới); mobile mở được màn hình thấy 4 card chỉ đọc kèm preview.

**Backend**

| # | Việc | File |
|---|---|---|
| 1 | Enum `ServiceFeeChargeType`, `serviceFeeRequiresUnit()`, `DEFAULT_SERVICE_FEES` | `src/utils/constanst.ts` |
| 2 | Entity `ServiceFee` | `src/entities/serviceFee.ts` |
| 3 | Migration `CreateServiceFeesTable` + backfill 4 phí cho workspace cũ | `src/migrations/` |
| 4 | Seed 4 phí khi tạo workspace, **trong cùng transaction** với `workspace.save()` | `src/modules/workspace/workspaceService.ts` |
| 5 | Repository: `findAllByWorkspace` (sort `isSystem DESC, createdAt ASC`) | `src/repositories/serviceFeeRepository.ts` |
| 6 | Module: `serviceFeeSchema.ts` (param schema), `serviceFeeService.ts` (`getServiceFees`), `serviceFeeController.ts`, `serviceFeeRoutes.ts` (`requirePermission("serviceFee.view")`) | `src/modules/serviceFee/` |
| 7 | Mount router lồng `/:workspaceId/service-fees` | `src/modules/workspace/workspaceRoutes.ts` |
| 8 | Catalog quyền: `serviceFee: ["view", "edit"]` | `src/config/permissionCatalog.ts` |
| 9 | `SERVICE_FEE: "service_fee"` | `src/realtime/realtimeTypes.ts` |
| 10 | i18n `serviceFee.*` | `src/locales/{vi,en}.json` |

**Mobile**

| # | Việc | File |
|---|---|---|
| 1 | `RealtimeEntity.serviceFee = 'service_fee'` | `lib/core/realtime/realtime_event.dart` |
| 2 | `Perm.serviceFeeView`, `Perm.serviceFeeEdit` | `lib/core/permission/permission_keys.dart` |
| 3 | `ServiceFeeModel` (gồm `updatedAt`) + hàm format preview theo `chargeType` | `features/service_fee/data/models/` |
| 4 | Datasource + Repository `getServiceFees(workspaceId)` | `features/service_fee/data/` |
| 5 | `ServiceFeeBloc`: load, refetch, nghe socket `SERVICE_FEE` (đang xem → refetch silent) | `features/service_fee/presentation/bloc/` |
| 6 | `service_fee_screen` (header tiêu đề + số lượng, list card) + `service_fee_card` (chỉ đọc: `enabled: false` + preview) + loading/error state; **prop `embedded` (mặc định `false`)**: `true` → `return content;` trước khi bọc `Scaffold`, giống `ListStaffScreen` | `features/service_fee/presentation/` |
| 7 | **Lối vào 1 — sidebar:** `_serviceFeeModuleKey`, `AppSidebarItem` (`requiredPermission: Perm.serviceFeeView`), `case` trong `_buildModuleContent`, `_buildServiceFeeTab` render inline `embedded: true` (chưa chọn workspace → `AppEmptyState`) | `lib/core/screens/landlord_screen.dart` |
| 8 | **Lối vào 2 — section** "Quản lý phí dịch vụ" trong `DetailWorkspaceScreen`, bọc `PermissionGate(Perm.serviceFeeView)` (**không** dùng `isOwner`) | `features/workspace/.../detail_workspace_screen.dart` |
| 9 | Route `AppRoutes.serviceFee` + `GoRoute` (`embedded: false`, truyền `realtimeClientOf(context)` + `workspaceId`) + **thêm `AppRoutes.serviceFee: Perm.serviceFeeView` vào `_routePermissions`** | `lib/core/router/app_router.dart`, `lib/core/permission/permission_route_guard.dart` |
| 10 | i18n (nhóm key ở 5.5, gồm `sidebarServiceFees`) | `assets/translations/{vi,en}.json` |

**Không làm ở Phase này:** nút Chỉnh sửa, batch, thêm/xoá card, lịch sử.

**Test thử**

1. `npm run migration:run` → `SELECT count(*) FROM service_fees` = 4 × số workspace chưa xoá.
2. Chạy lại migration lần 2 → không lỗi, không nhân đôi dữ liệu.
3. Tạo workspace mới trên app → mở "Phí dịch vụ": có đúng 4 card, thứ tự Điện / Nước / Wifi / Rác, phí hệ thống có badge, preview hiện `Chưa thiết lập giá`.
4. Các ô nhập bị disable, không gõ được, không có nút Chỉnh sửa.
5. Gọi `GET` bằng token nhân sự chưa có quyền → `403`.
6. Tab **Quản lý trọ** → sidebar có mục **Phí dịch vụ** ngay dưới **Nhân sự**; bấm vào → danh sách hiện **inline** (không AppBar, không nút back riêng). Vào lại từ section trong chi tiết workspace → màn push có nút back.
7. Nhân sự **không** có `serviceFee.view` → không thấy mục sidebar, không thấy section trong chi tiết workspace; gõ thẳng `/service-fee` → về trang chủ + cảnh báo `forbidden`.
8. Đang mở mục Phí dịch vụ, quyền `serviceFee.view` bị thu hồi qua realtime → tự chuyển về **Thống kê**.

**Verify:** `npm run typecheck` · `flutter analyze` · `flutter test`.

---

### Phase 2 — Khoá/mở chỉnh sửa + Lưu batch

**Mục tiêu:** toàn bộ thao tác thêm/sửa/xoá/ngưng áp dụng làm trên 1 màn hình, lưu 1 lần.

**Backend**

| # | Việc | Ghi chú |
|---|---|---|
| 1 | `batchServiceFeesSchema`: `fees` 1–50 item, mỗi item `id?`/`updatedAt?`/`deleted?` + field nghiệp vụ; `superRefine` trả lỗi kèm `index` | 4.1 |
| 2 | `batchSave` bước 1: load toàn bộ fee hiện tại của workspace (1 query) | 4.2 |
| 3 | Bước 2: check ghi đè `updatedAt` (dung sai 1000ms) → `409` kèm `[{index, name}]` | 4.4 |
| 4 | Bước 3: validate nghiệp vụ → `400` kèm `[{index, field, message}]`: tên trùng (payload + DB, loại trừ item bị xoá), `unit` bắt buộc, xoá phí hệ thống, id không thuộc workspace | 4.1, 4.3 |
| 5 | Bước 4–5: transaction insert/update/soft-delete; chuẩn hoá `unit`; trả list mới | 4.2 |
| 6 | Route `PUT /batch` + `validate(schema)` + `requirePermission("serviceFee.edit")` | |
| 7 | Emit 1 event `RealtimeEntity.SERVICE_FEE` / `RealtimeAction.BULK_CHANGED` tới `Rooms.workspace(workspaceId)` **sau commit** | D13 |
| 8 | i18n message lỗi/`staleData`/`updatedSuccess` | |

**Mobile**

| # | Việc | Ghi chú |
|---|---|---|
| 1 | `ServiceFeeDraft` (kèm `tempId` cho card mới, giữ `original` để tính dirty) | 5.4 |
| 2 | Bloc: `EnterEdit`, `CancelEdit`, `AddCard`, `RemoveCard`, `FieldChanged`, `Confirm`; state `isEditing`/`isSaving`/`errors` | |
| 3 | Header: nút **Chỉnh sửa** (bọc `PermissionGate` `Perm.serviceFeeEdit`); khi sửa → **Huỷ** + **Xác nhận** | D15 |
| 4 | Card: input tên (chỉ ở chế độ sửa), `AppDropdownField` kiểu tính, ô đơn vị + ô giá (ẩn/hiện theo kiểu), switch `isActive`, icon 🗑 (ẩn với phí hệ thống) | 5.4 |
| 5 | Nút `+ Thêm phí dịch vụ` cuối danh sách (chỉ ở chế độ sửa, disable khi đủ 50) | |
| 6 | Validate trước khi gửi: `FieldRules` + `Validators`; check trùng tên client-side; cuộn tới card lỗi đầu tiên | 5.4 |
| 7 | Gọi batch → map lỗi `400` theo `index`; `409` → dialog + "Tải lại"; thành công → thoát chế độ sửa + `AppNotification.showSuccess` | |
| 8 | `PopScope(canPop: false)` + dialog "Bỏ thay đổi chưa lưu?" khi back / đổi workspace lúc đang sửa và dirty | |
| 9 | Đang sửa mà có realtime → banner "Dữ liệu vừa thay đổi ở thiết bị khác" + nút "Tải lại" (không tự ghi đè) | D17 |
| 10 | `LoadingOverlay` khi Xác nhận, disable cả 2 nút để chống bấm đúp | |
| 11 | Widget test: card phí hệ thống không có 🗑; bật chế độ sửa thì input enable; thiếu đơn vị với `by_meter` → báo lỗi | |

**Không làm ở Phase này:** lịch sử giá.

**Test thử**

1. Bấm **Chỉnh sửa** → các ô chuyển sang nhập được, nút đổi thành **Huỷ** + **Xác nhận**.
2. Sửa "Tiền điện" thành `4.000`, chọn `by_meter`, đơn vị `kWh` → preview đổi ngay khi gõ.
3. Bấm `+ Thêm phí dịch vụ` → card trống cuối danh sách; nhập "Gửi xe", `by_quantity`, `xe`, `50.000`.
4. Bấm **Xác nhận** → `LoadingOverlay` → list mới, thoát chế độ sửa, có thông báo thành công.
5. Sửa 3 card nhưng để 1 card thiếu đơn vị (kiểu `by_meter`) → Xác nhận **không gửi API**, báo lỗi tại card đó, cuộn tới card lỗi.
6. Tạo 2 card cùng tên trong 1 lần lưu → báo lỗi trùng tên ngay trên client.
7. Bấm 🗑 trên phí `isSystem` → không có icon; giả lập gửi `deleted: true` bằng Postman → `400` tại item, **không item nào được lưu**.
8. Sửa 1 card rồi bấm **Huỷ** → dialog xác nhận → quay về dữ liệu cũ.
9. Đang sửa, bấm back → dialog "Bỏ thay đổi chưa lưu?".
10. Mở 2 thiết bị: máy A đang sửa, máy B sửa + Xác nhận → máy A hiện banner cảnh báo; bấm Xác nhận trên máy A → `409` + dialog "Tải lại".
11. Máy A đang **xem** (không sửa), máy B lưu → máy A tự cập nhật danh sách.
12. Tắt `isActive` của Wifi → lưu → card mờ + badge "Không áp dụng", dòng preview bị ẩn.

**Verify:** `npm run typecheck` · `flutter analyze` · `flutter test`.

---

### Phase 3 — Lịch sử giá

**Mục tiêu:** mỗi lần đổi giá/đơn vị/kiểu tính ghi lại 1 dòng; icon 🕘 chỉ hiện khi đã từng đổi.

**Backend**

| # | Việc | Ghi chú |
|---|---|---|
| 1 | Entity `ServiceFeePriceHistory` | 3.3 |
| 2 | Migration `CreateServiceFeePriceHistoriesTable` | bảng + index |
| 3 | Ghi history trong `batchSave` (so với bản ghi DB, đọc `unit` cũ trước khi normalize) | 4.2 |
| 4 | `historyCount` trong list: `LEFT JOIN` + `COUNT` + `GROUP BY` (1 query) | D11 |
| 5 | `GET /:id/history` (kèm `changedBy` chọn `id, fullName`) + `requirePermission("serviceFee.view")` | |
| 6 | i18n | |

**Mobile**

| # | Việc | Ghi chú |
|---|---|---|
| 1 | `ServiceFeeHistoryModel` + `historyCount` trong `ServiceFeeModel` | |
| 2 | Datasource + Repository `getHistory` | |
| 3 | Icon 🕘 trên card, **chỉ hiện khi `historyCount > 0`** và đang ở chế độ xem | |
| 4 | `service_fee_history_sheet` (bottom sheet): timeline giảm dần, mỗi dòng `4.000 đ → 5.000 đ / kWh` + người đổi + thời điểm | D19 |
| 5 | Hiển thị đúng khi đổi kiểu: `Theo chỉ số (kWh) 3.500 đ → Theo phòng 100.000 đ` | |
| 6 | i18n | |

**Test thử**

1. Sửa "Tiền điện" `0 → 4.000` → lưu → icon 🕘 xuất hiện; mở sheet thấy `0 đ → 4.000 đ / kWh`, đúng người đổi, đúng thời điểm.
2. Bấm Xác nhận mà không sửa gì → `historyCount` **không** tăng.
3. Đổi `unit` `kWh → m³`, giá giữ nguyên → sinh history (không bỏ sót).
4. Đổi `chargeType` `by_meter → per_room` → history ghi `unitBefore = "kWh"`, `unitAfter = null`.
5. Đổi tên/ghi chú → **không** sinh history.
6. Trong cùng 1 lần lưu, sửa giá rồi sửa về giá trị cũ → không sinh history.
7. Phí mới tạo trong batch → **không** có history.
8. Xoá mềm 1 phí đã có history → lưu thành công, không lỗi FK.

**Verify:** `npm run typecheck` · `flutter analyze` · `flutter test`.

---

## 7. Kịch bản kiểm thử tổng

| # | Kịch bản | Kỳ vọng |
|---|---|---|
| T1 | Workspace cũ (trước migration) | Có đúng 4 phí, giá 0, `isSystem = true` |
| T2 | Tạo workspace mới | Có 4 phí ngay |
| T3 | Batch tạo phí `by_meter` thiếu `unit` | `400`, `errors[].index` đúng item, **không item nào lưu** |
| T4 | Batch tạo phí `per_room` kèm `unit` | Lưu thành công, `unit = null` |
| T5 | 2 item cùng tên trong 1 batch | `400` tại item thứ 2 |
| T6 | Đổi tên A↔B trong cùng 1 batch | Thành công (loại trừ item đang xoá/đổi trong payload) |
| T7 | Tên trùng với phí ở workspace khác | Thành công (unique theo workspace) |
| T8 | `deleted: true` trên phí hệ thống | `400` tại item, không item nào lưu |
| T9 | `deleted: true` trên phí tự tạo | `200`, item mất khỏi list, `deletedAt` có giá trị |
| T10 | `updatedAt` lệch | `409` + `errors[{index, name}]`, dữ liệu không đổi |
| T11 | Batch 5 item, 1 item lỗi | Không item nào được ghi (kiểm tra lại DB) |
| T12 | Đổi giá 3 lần (3 batch) | `historyCount = 3` |
| T13 | Batch không đổi gì | `historyCount` không đổi |
| T14 | Đổi `unit`/`chargeType` | Sinh history, `unitBefore` giữ giá trị cũ |
| T15 | Chỉ đổi `name`/`note`/`isActive` | Không sinh history |
| T16 | Nhân sự chỉ có `view` gọi `PUT /batch` | `403` |
| T17 | Nhân sự không có quyền gọi `GET` | `403` |
| T18 | Hai thiết bị, 1 lưu | Thiết bị còn lại nhận đúng 1 event, refetch đúng |

**Kịch bản UI:**

| # | Kịch bản | Kỳ vọng |
|---|---|---|
| U1 | Mở màn hình (mặc định) | 4 card chỉ đọc, ô nhập disable, chỉ có nút Chỉnh sửa |
| U2 | Bấm Chỉnh sửa | Input enable, nút đổi thành Huỷ + Xác nhận, hiện nút Thêm phí dịch vụ |
| U3 | Bấm Thêm phí dịch vụ | Card trống cuối danh sách, focus ô tên |
| U4 | Chọn kiểu `per_person` | Ô đơn vị biến mất, ô giá chiếm cả dòng, preview `... đ/người/tháng` |
| U5 | Nhập giá `4000` | Tự format `4.000`; preview cập nhật ngay |
| U6 | Bấm Xác nhận khi đang gửi | `LoadingOverlay` hiện, 2 nút bị disable |
| U7 | Phí hệ thống ở chế độ sửa | Không có icon 🗑, vẫn có badge "Hệ thống" |
| U8 | Phí chưa từng đổi giá | Không có icon 🕘 |
| U9 | Đổi workspace ở bottom bar khi đang sửa | Dialog "Bỏ các thay đổi chưa lưu?" |
| U10 | Nhân sự chỉ có `view` | Không thấy nút Chỉnh sửa, các ô vẫn disable |
| U11 | Mở từ sidebar (tab Quản lý trọ) | Render inline, **không** có AppBar/nút back; AppBar của `LandlordScreen` hiện tiêu đề "Phí dịch vụ" |
| U12 | Mở từ section chi tiết workspace | Màn push có AppBar + nút back, nội dung giống hệt U11 |

---

## 8. Rủi ro & lưu ý

| # | Rủi ro | Cách phòng |
|---|---|---|
| 1 | Batch lưu được một phần (mất tính all-or-nothing) | Toàn bộ validate xong mới mở transaction; test T11 |
| 2 | So sánh `updatedAt` lệch do `timestamptz` microsecond vs ISO ms | So sánh epoch ms với dung sai 1000ms (4.4) |
| 3 | History mất `unitBefore` nếu normalize trước khi ghi | Thứ tự 4.2, test T14 |
| 4 | Đổi tên A↔B trong 1 batch bị báo trùng sai | Loại trừ item bị xoá/đang đổi tên khỏi tập check (4.1) |
| 5 | Migration backfill nhân đôi dữ liệu khi chạy lại | `WHERE NOT EXISTS`, test chạy 2 lần |
| 6 | Tên enum type trong migration tự sinh khác dự đoán | Đọc lại file migration trước khi chạy (3.4) |
| 7 | `price` là `integer` (VND) — vượt 2.1 tỷ sẽ lỗi | Validate `≤ 1_000_000_000` |
| 8 | Ô `unit` + `price` cùng hàng bị chật trên máy nhỏ (giá 100.000.000) | Ẩn ô đơn vị với 2 kiểu không cần; cho phép giá chiếm toàn dòng; kiểm tra trên màn 360dp |
| 9 | Người dùng không nhận ra phải bấm Xác nhận | Đổi màu/viền card khi dirty + banner "Có thay đổi chưa lưu" trên header |
| 10 | Realtime tự ghi đè khi đang sửa | Không refetch khi `isEditing`; hiện banner cảnh báo (5.4) |
| 11 | Quên đồng bộ `Perm` mobile → nút Chỉnh sửa hiện sai | Phase 1 bước 2 |
| 12 | Xoá phí đã dùng trong hóa đơn (tương lai) | Hiện xoá mềm nên không mất dữ liệu; khi có hóa đơn sẽ thêm chặn |
| 13 | Quên lối vào (chỉ làm 1 trong 3: sidebar / section / route guard) → lệch UX so với Phòng trọ & Nhân sự | Làm đủ cả 3 theo D21; test Phase 1 bước 6–8 |

---

## 9. Mở rộng sau này

### 9.1 Giá bậc thang
Thêm `pricingMode: 'single' | 'tiered_progressive' | 'tiered_block'` (default `single`) + bảng `service_fee_tiers(serviceFeeId, fromValue, toValue, price)`. Phí cũ hiểu là "1 bậc 0 → ∞" nên **không cần migrate dữ liệu**. Lưu ý 2 cách tính khác nhau nhiều: lũy tiến từng phần (như EVN) vs chia bậc nguyên khối.

### 9.2 Phí phát sinh 1 lần
Module riêng "Khoản thu khác" — gắn phòng + thời điểm, không có đơn giá × số lượng.

### 9.3 Override theo phòng
Bảng `room_service_fees(roomId, serviceFeeId, price?, chargeType?)`. Đọc: override nếu có, ngược lại dùng workspace.

### 9.4 Định mức miễn phí / bao gồm trong giá thuê
Thêm `includedQuantity` hoặc `isIncludedInRent` cho từng phí.

### 9.5 Ngày hiệu lực giá mới
Thêm `effectiveFrom` vào `service_fee_price_histories` nếu cần hẹn giá áp dụng từ ngày X.

---

## 10. Checklist cuối task

- [ ] Đúng scope: **không** search/filter/sort/phân trang, không màn chi tiết, không màn form.
- [ ] Migration có backfill idempotent; workspace mới tự có 4 phí.
- [ ] `serviceFeeRequiresUnit()` là **nguồn sự thật duy nhất**.
- [ ] Batch: all-or-nothing, `updatedAt` + `409`, lỗi trả kèm `index`.
- [ ] History ghi trong transaction, đọc cũ trước khi normalize, so sánh đủ 3 trường, không tin giá trị client.
- [ ] `historyCount` 1 query; icon 🕘 chỉ hiện khi `> 0` và ở chế độ xem.
- [ ] Realtime emit `Rooms.workspace(...)` sau commit, batch phát 1 event `BULK_CHANGED`; đang sửa thì **không** ghi đè.
- [ ] Lối vào đủ 3 chỗ như Phòng trọ / Nhân sự: mục **sidebar** (`Perm.serviceFeeView`, render `embedded: true`) + **section** trong `DetailWorkspaceScreen` (bọc `PermissionGate`, không dùng `isOwner`) + **route guard** `_routePermissions`.
- [ ] Permission chỉ `view` + `edit`; nút Chỉnh sửa bọc `PermissionGate`.
- [ ] Mobile dùng Design System widgets, `LoadingOverlay`, `ThousandsSeparatorInputFormatter`, `FieldRules`.
- [ ] i18n đủ `vi` + `en` cả 2 phía, không hardcode.
- [ ] `npm run typecheck` · `flutter analyze` · `flutter test` pass.
