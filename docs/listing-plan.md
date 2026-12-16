# Kế hoạch triển khai: Đăng tin cho thuê trọ

> Phạm vi: chủ trọ / nhân sự quản lý tin đăng cho thuê phòng trong từng workspace (khu trọ): tạo từ dữ liệu phòng có sẵn, xem trước, đăng, sửa, ẩn, đẩy tin, xoá. Chưa hiển thị tin ở Trang chủ, nhưng dữ liệu và màn chi tiết phải sẵn sàng để Trang chủ dùng lại.
>
> Trạng thái: 🚧 **Đã duyệt. Cụm 1–2 code xong, chờ review / test.** Cụm 3–6 chưa làm.
>
> 👉 **Làm việc theo mục 6**: 6 cụm, mỗi cụm gồm cả Backend + Mobile, chạy và test được ngay trên app. Mục 1–5 là đặc tả để tra cứu.

---

## Mục lục

1. [Mục tiêu & phạm vi](#1-mục-tiêu--phạm-vi)
2. [Quyết định](#2-quyết-định)
3. [Mô hình dữ liệu](#3-mô-hình-dữ-liệu)
4. [Quy tắc nghiệp vụ](#4-quy-tắc-nghiệp-vụ)
5. [Đặc tả API & Mobile](#5-đặc-tả-api--mobile)
6. [**Lộ trình triển khai theo cụm (BE + Mobile)**](#6-lộ-trình-triển-khai-theo-cụm-be--mobile)
7. [Kịch bản kiểm thử tổng](#7-kịch-bản-kiểm-thử-tổng)
8. [Rủi ro & lưu ý](#8-rủi-ro--lưu-ý)
9. [Việc để lại cho module Trang chủ](#9-việc-để-lại-cho-module-trang-chủ)
10. [Checklist cuối mỗi cụm](#10-checklist-cuối-mỗi-cụm)

---

## 1. Mục tiêu & phạm vi

### 1.1 Làm gì

- Thêm module **Đăng tin** vào sidebar của workspace, cạnh Phòng trọ / Nhân sự / Phí dịch vụ.
- Tạo tin: chọn phòng → app tải dữ liệu phòng → hiện các field đã fill sẵn.
- Xem trước tin ngay cả khi chưa lưu, bằng đúng giao diện người thuê sẽ thấy.
- Lưu nháp, đăng, sửa, ẩn, đăng lại, đẩy tin, xoá.
- Tác giả của tin là **workspace**, không phải tài khoản chủ trọ.

### 1.2 Không làm ở đợt này

| Không làm | Ghi chú |
|---|---|
| Hiển thị tin ở Trang chủ, tìm kiếm, API public | Module riêng, xem mục 9 |
| Gọi điện / mở Zalo thật | Chỉ dựng giao diện nút, làm cùng Trang chủ |
| Lượt xem, lưu tin yêu thích | Làm cùng Trang chủ |
| Nhân bản tin | Mỗi phòng chỉ có 1 tin nên không có ý nghĩa |
| Bản đồ, "phòng gần tôi" | Workspace chưa có toạ độ |
| Section "Đăng tin" trong màn chi tiết workspace | Chỉ vào qua sidebar |

---

## 2. Quyết định

### 2.1 Đã chốt

| # | Quyết định | Lý do |
|---|---|---|
| D1 | **Nhóm A (sửa được, lưu riêng trong tin):** tiêu đề, mô tả, ảnh, giá thuê, tiền cọc. Không ghi ngược về phòng | Nội dung quảng cáo có thể khác dữ liệu quản lý nội bộ |
| D2 | **Nhóm B (chỉ xem, luôn đọc từ phòng):** diện tích, tầng, số người tối đa, tiện nghi | Tin luôn đúng với phòng thật, không phải xử lý lệch dữ liệu |
| D3 | **Nhóm C (chỉ xem, luôn đọc từ workspace):** tên, loại, địa chỉ, liên hệ, ảnh khu trọ, phí dịch vụ | Workspace là tác giả của tin |
| D4 | Phòng sắp trống vẫn hiển thị nếu `availableFrom` chưa qua | Chủ trọ thường tìm khách trước khi phòng trống |

### 2.2 Đã duyệt cùng plan

| # | Quyết định | Lý do |
|---|---|---|
| D5 | Mỗi phòng có tối đa **1 tin chưa xoá**. Muốn làm mới thì **đẩy tin**, tối đa 1 lần / 24 giờ | Tránh tin trùng; giữ được số liệu của tin về sau |
| D6 | Phòng **đang sửa chữa** xử lý giống phòng đang có người thuê (D4). Phòng **ngưng sử dụng** không đăng được | Phòng sửa xong cũng là "sắp trống" |
| D7 | Ảnh của tin là **bản copy**, không dùng chung file với ảnh phòng | Gỡ ảnh khỏi phòng sẽ xoá luôn file trên Cloudinary |
| D8 | Ảnh của tin lưu ở thư mục `listings/<workspaceId>`, **không chứa email** | Thư mục ảnh hiện tại có email chủ trọ và nhân viên, email sẽ lộ ra trong URL ảnh công khai |
| D9 | Nhân sự thuộc workspace được upload ảnh | Hiện chỉ chủ workspace upload được. Thay đổi này áp dụng cho cả form phòng |

---

## 3. Mô hình dữ liệu

### 3.1 Enum & hằng số (`_backend/src/utils/constanst.ts`)

```ts
export enum ListingStatus {
  DRAFT = "draft", // Nháp
  PUBLISHED = "published", // Đang đăng
  HIDDEN = "hidden", // Đã ẩn
}

export enum ListingGenderPreference {
  ANY = "any", // Không yêu cầu
  MALE = "male", // Chỉ nam
  FEMALE = "female", // Chỉ nữ
}

/** Trạng thái hiển thị thực tế, tính lúc đọc, không lưu DB. */
export enum ListingDisplayState {
  VISIBLE = "visible",
  DRAFT = "draft",
  HIDDEN = "hidden",
  ROOM_UNAVAILABLE = "room_unavailable",
  ROOM_INACTIVE = "room_inactive",
  WORKSPACE_INACTIVE = "workspace_inactive",
}

export const LISTING_TITLE_MAX_LENGTH = 150;
export const LISTING_DESCRIPTION_MAX_LENGTH = 2000;
export const LISTING_PRICE_MAX = 1_000_000_000;
export const LISTING_MIN_LEASE_MONTHS_MAX = 60;
export const LISTING_PUSH_COOLDOWN_HOURS = 24;
```

Thêm `LISTING = "listing"` vào `ImageEntityType`. Giới hạn độ dài phải khớp với `ValidationConfig` phía mobile.

### 3.2 Bảng `listings` (`_backend/src/entities/listing.ts`)

| Cột | Kiểu | Null | Ghi chú |
|---|---|---|---|
| `id` | uuid | | PK |
| `workspaceId` | uuid | | FK `workspaces`, `CASCADE`. **Tác giả của tin** |
| `roomId` | uuid | | FK `rooms`, `CASCADE` |
| `title` | varchar(150) | ✓ | Nháp được để trống |
| `description` | text | ✓ | Nháp được để trống |
| `rentPrice` | integer | | Mặc định 0 |
| `deposit` | integer | | Mặc định 0 |
| `availableFrom` | date | ✓ | Ngày có thể dọn vào |
| `minLeaseMonths` | integer | ✓ | Thời hạn thuê tối thiểu |
| `genderPreference` | enum | | Mặc định `any` |
| `status` | enum | | Mặc định `draft` |
| `publishedAt` | timestamptz | ✓ | Lần đăng đầu tiên, không đổi về sau |
| `pushedAt` | timestamptz | ✓ | Lần lên đầu gần nhất |

Kế thừa `AuditableTrait` + `SoftDeletableTrait`.

**Index**

- `UQ_listings_room_active`: unique (`roomId`) với điều kiện `"deletedAt" IS NULL`.
- `IDX_listings_workspace_status_active`: (`workspaceId`, `status`) với điều kiện `"deletedAt" IS NULL`.

Ảnh dùng bảng `images` hiện có với `entityType = "listing"`. Ảnh đầu tiên (`sortOrder = 0`) là ảnh bìa.

---

## 4. Quy tắc nghiệp vụ

### 4.1 Chuyển trạng thái

| Từ | Đến | Cách làm |
|---|---|---|
| (mới) | `draft` / `published` | `POST /listings` |
| `draft` | `published` | `PUT /:id` kèm `status: "published"` |
| `published` | `hidden` | `PATCH /:id/status` |
| `hidden` | `published` | `PATCH /:id/status` |

Tin đã đăng không quay lại `draft`. Chuyển trạng thái khác bảng trên → `400`.

### 4.2 Điều kiện để đăng

- **Lưu nháp:** chỉ cần `roomId` hợp lệ và phòng chưa có tin.
- **Đăng, đăng lại, hoặc lưu thay đổi của tin đang đăng:**
  - Có tiêu đề và mô tả.
  - `rentPrice > 0`.
  - Có ít nhất 1 ảnh, tối đa 10.
  - Phòng không ở trạng thái `inactive`.
  - Phòng `occupied` / `maintenance` thì bắt buộc có `availableFrom` từ hôm nay trở đi.

Backend luôn kiểm tra lại, không chỉ dựa vào mobile.

### 4.3 Trạng thái hiển thị

Tính theo thứ tự, dừng ở điều kiện đầu tiên khớp:

1. Tin là nháp → `draft`
2. Tin đã ẩn → `hidden`
3. `workspace.status != 1` → `workspace_inactive`
4. Phòng `inactive` → `room_inactive`
5. Phòng `available` → `visible`
6. Phòng `occupied` / `maintenance` và `availableFrom >= hôm nay` → `visible`
7. Còn lại → `room_unavailable`

"Hôm nay" tính theo giờ `Asia/Ho_Chi_Minh`. Phòng đổi trạng thái thì kết quả tự đổi theo, không cần cron hay code đồng bộ.

Nhãn ngày vào: `availableFrom` sau hôm nay → "Trống từ dd/MM/yyyy"; còn lại → "Có thể dọn vào ngay".

### 4.4 Đẩy tin

- Chỉ đẩy được khi trạng thái hiển thị là `visible`. Không thì `409` kèm lý do.
- Chỉ đẩy được khi `pushedAt` đã qua 24 giờ. Không thì `429`.
- Điều kiện 24 giờ nằm ngay trong câu `UPDATE ... WHERE`, để bấm đúp không đẩy 2 lần.
- Lần đăng đầu: `publishedAt = pushedAt = now`.
- Đăng lại tin đã ẩn: quá 24 giờ kể từ `pushedAt` thì đặt `pushedAt = now`, chưa quá thì giữ nguyên.
- **Sửa tin không đổi `pushedAt`.**

### 4.5 Ảnh

- Form gửi danh sách `path` theo đúng thứ tự, có thể trộn ảnh của phòng và ảnh mới upload.
- Khi lưu, backend xử lý từng `path`:
  1. Ảnh thuộc phòng đã chọn → copy trên Cloudinary sang `listings/<workspaceId>`, tạo bản ghi `temp` của người dùng.
  2. Ảnh `temp` của người dùng hoặc ảnh sẵn có của tin → giữ nguyên.
  3. Ảnh khác → `400`.
- Sau khi lưu tin, gọi `syncImages` hiện có để gắn ảnh. Nếu lưu tin lỗi, ảnh `temp` được cron hiện có dọn.

### 4.6 Xoá

- Xoá tin: xoá mềm tin và ảnh của tin. Phòng được chọn lại khi tạo tin mới.
- Xoá phòng: xoá mềm luôn tin của phòng. Xoá phòng là xoá mềm nên `ON DELETE CASCADE` của DB **không** chạy, phải xử lý trong code.
- Kẽ hở chấp nhận ở v1: xoá tin rồi tạo lại thì né được giới hạn 24 giờ.

### 4.7 Phân quyền

Thêm vào `PERMISSION_CATALOG`: `listing: ["view", "create", "edit", "delete"]`.

| Quyền | Cho phép |
|---|---|
| `listing.view` | Xem danh sách, xem trước |
| `listing.create` | Lấy dữ liệu phòng, tạo tin |
| `listing.edit` | Sửa, ẩn, đăng lại, đẩy tin |
| `listing.delete` | Xoá |

Tạo tin không yêu cầu thêm `room.view` hay `serviceFee.view`, vì module có API lấy dữ liệu riêng.

### 4.8 Realtime

Entity mới: `listing`. Room: `Rooms.workspace(workspaceId)`. Luôn emit sau khi ghi DB.

| Thao tác | Action |
|---|---|
| Tạo | `created` |
| Sửa nội dung | `updated` |
| Đăng, ẩn, đăng lại, đẩy tin | `bulk_changed` (thứ tự / bộ lọc thay đổi) |
| Xoá tin, xoá phòng có tin | `deleted` |
| Sửa phòng đang có tin | `bulk_changed` |

Dòng cuối phải dùng `bulk_changed`: `updated` so sánh `updatedAt` của tin, mà sửa phòng không làm `updatedAt` của tin thay đổi nên máy khác sẽ bỏ qua.

---

## 5. Đặc tả API & Mobile

### 5.1 API

Tiền tố: `/api/v1/workspaces/:workspaceId/listings`

| Method | Path | Quyền | Cụm | Mô tả |
|---|---|---|---|---|
| GET | `/` | view | 1 | Danh sách: phân trang, `search`, `status` |
| GET | `/room-options` | create | 2 | Phòng để chọn, kèm `listingId` nếu đã có tin |
| GET | `/room-source/:roomId` | create | 2 | Dữ liệu fill sẵn vào form |
| POST | `/` | create | 2 | Tạo tin |
| GET | `/:id` | view | 4 | Chi tiết |
| PUT | `/:id` | edit | 5 | Sửa |
| PATCH | `/:id/status` | edit | 5 | Ẩn / đăng lại |
| DELETE | `/:id` | delete | 5 | Xoá |
| POST | `/:id/push` | edit | 6 | Đẩy tin |

Route tĩnh (`/room-options`, `/room-source/...`) phải khai báo trước `/:id`.

Thứ tự danh sách mặc định: `pushedAt DESC, createdAt DESC`. PostgreSQL xếp `NULL` lên trước khi `DESC`, nên tin nháp nằm trên cùng, sau đó là tin mới đẩy.

Upload ảnh: `POST /general/upload` nhận thêm `scope: "listing"` (bắt buộc kèm `workspaceId`) để lưu vào thư mục ở D8.

### 5.2 Response

**`ListingItemDto`**: dùng cho danh sách.

```jsonc
{
  "id": "uuid",
  "workspaceId": "uuid",
  "room": { "id": "uuid", "code": "P101", "name": null, "status": "available", "rentPrice": 3000000, "deposit": 3000000 },
  "title": "Phòng trọ 25m² - Phường X",
  "rentPrice": 2800000,
  "availableFrom": null,
  "coverImageUrl": "https://...",
  "status": "published",
  "displayState": "visible",
  "publishedAt": "...",
  "pushedAt": "...",
  "nextPushAt": "...",
  "createdAt": "...",
  "updatedAt": "..."
}
```

**`ListingDetailDto`**: phần công khai. Trang chủ sau này trả đúng cấu trúc này.

```jsonc
{
  "title": "...", "description": "...",
  "rentPrice": 2800000, "deposit": 3000000,
  "availableFrom": null, "minLeaseMonths": 6, "genderPreference": "any",
  "pushedAt": "...",
  "images": [{ "id": "uuid", "path": "...", "url": "...", "sortOrder": 0 }],
  "room": { "floor": 1, "area": 25, "maxOccupants": 3, "amenities": [], "customAmenities": [] },
  "serviceFees": [{ "name": "Tiền điện", "chargeType": "by_meter", "unit": "kWh", "price": 3500 }],
  "workspace": {
    "id": "uuid", "name": "Nhà trọ Hoa Sen", "type": "rented_room",
    "icon": null, "color": null, "description": null, "images": [],
    "address": "...", "province": {}, "ward": {},
    "contactName": "...", "contactPhone": "...", "contactZalo": null
  }
}
```

- `GET /:id` trả `ListingItemDto & { detail: ListingDetailDto }`.
- `GET /room-source/:roomId` trả `{ room, detail }`, trong đó `detail` đã fill sẵn từ phòng: tiêu đề gợi ý, mô tả, giá, cọc, ảnh. Form tạo và form sửa vì vậy dùng chung một cách khởi tạo.
- `ListingDetailDto` viết bằng **danh sách field cho phép**, không trả thẳng entity. Không được có: `userId`, email, mã phòng, `createdBy` / `updatedBy`, ghi chú của phí dịch vụ.
- Chỉ trả phí dịch vụ có `isActive = true`.

### 5.3 Body tạo / sửa

| Field | Rule |
|---|---|
| `roomId` | Chỉ khi tạo, uuid, thuộc workspace |
| `title` | ≤ 150 |
| `description` | ≤ 2000 |
| `rentPrice`, `deposit` | Số nguyên, 0 đến 1.000.000.000 |
| `availableFrom` | `YYYY-MM-DD` hoặc null |
| `minLeaseMonths` | Số nguyên 1–60 hoặc null |
| `genderPreference` | `any` / `male` / `female` |
| `images` | Mảng path, ≤ 10 (từ cụm 3) |
| `status` | `draft` / `published` |

**Mã lỗi chính:** `400` dữ liệu sai hoặc chưa đủ điều kiện đăng · `403` thiếu quyền · `404` không thấy tin / phòng · `409` phòng đã có tin, hoặc tin không hiển thị nên không đẩy được · `429` chưa đủ 24 giờ.

### 5.4 File mới

```text
_backend/src/
  entities/listing.ts
  repositories/listingRepository.ts
  modules/listing/{listingRoutes,listingController,listingService,listingSchema}.ts
  migrations/<timestamp>-CreateListingsTable.ts

lib/
  core/models/listing_model.dart            # ListingModel (item) + ListingDetailModel
  features/listing/
    data/{listing_remote_datasource,listing_repository}.dart
    presentation/
      bloc/{listing_bloc,listing_event,listing_state}.dart
      screens/{list_listing_screen,listing_form_screen,listing_preview_screen}.dart
      widgets/{listing_card,listing_detail_view}.dart

test/features/listing/
```

### 5.5 Giao diện

**Danh sách**

```text
┌────────────────────────────────────┐
│ [Tất cả] [Đang đăng] [Nháp] [Đã ẩn]│
├────────────────────────────────────┤
│ [Ảnh]  Phòng trọ 25m² - Phường X ⋮ │
│        2.800.000đ/tháng            │
│        P101 · Đang đăng            │
│        Đẩy lần cuối: 30 ngày trước │
│                      [ ↑ Đẩy tin ] │
├────────────────────────────────────┤
│ [Ảnh]  Phòng trọ 20m² - Phường X ⋮ │
│        2.500.000đ/tháng            │
│        P102 · Đang đăng            │
│        ⚠ Không hiển thị: phòng đã  │
│          có người thuê             │
└────────────────────────────────────┘
```

- Chạm card → Xem trước. Menu ⋮: Xem trước, Sửa, Ẩn / Đăng lại, Xoá (lọc theo quyền).
- Nháp chưa có tiêu đề thì hiện "Tin chưa có tiêu đề".

**Form và Xem trước**

```text
FORM                              XEM TRƯỚC
┌──────────────────────────┐      ┌──────────────────────────┐
│ ←  Tạo tin     Lưu nháp  │      │ ⓘ Bạn đang xem trước     │
│ Phòng  [ P101 - Tầng 1 ▾]│      │ [ Ảnh lớn, vuốt    1/8 ] │
│ ── hiện sau khi tải xong │      │ 2.800.000đ/tháng         │
│ Ảnh    [Bìa][ ][ ][+]    │      │ Tiêu đề tin              │
│ Tiêu đề, mô tả           │      │ 📍 Địa chỉ khu trọ       │
│ Giá thuê | Tiền cọc      │      │ 25m² · 3 người · Tầng 1  │
│ Ngày vào | Thuê tối thiểu│      │ Cọc · Ngày vào · Thời hạn│
│ Đối tượng thuê           │      │ Tiện nghi                │
│ 🔒 Thông tin phòng  [Sửa]│      │ Phí dịch vụ              │
│ 🔒 Phí dịch vụ           │      │ Mô tả                    │
│ 🔒 Đăng bởi: Khu trọ ABC │      │ 🏠 Khu trọ ABC           │
├──────────────────────────┤      ├──────────────────────────┤
│ [Xem trước]  [Đăng tin]  │      │ [Gọi điện]      [Zalo]   │
└──────────────────────────┘      └──────────────────────────┘
```

| Tình huống | Xử lý |
|---|---|
| Chưa chọn phòng | Chỉ hiện ô chọn phòng, ẩn các field và thanh nút |
| Đang tải dữ liệu phòng | `LoadingOverlay` |
| Tải lỗi | Giữ ô chọn phòng, hiện lỗi và nút Thử lại |
| Phòng đã có tin / ngưng sử dụng | Dòng bị mờ kèm nhãn lý do |
| Đổi sang phòng khác | Hỏi xác nhận vì sẽ ghi đè nội dung đã nhập |
| Giá tin khác giá phòng | Dòng "Giá phòng hiện tại: … · Dùng giá này" |
| Phòng chưa trống | `availableFrom` bắt buộc khi đăng, có dòng giải thích |
| Phí dịch vụ giá 0đ | Form nhắc cập nhật; Xem trước hiện "Liên hệ" |
| Nút "Sửa thông tin phòng" | Chỉ hiện khi có `room.edit`. Quay lại thì **chỉ tải lại nhóm B**, giữ nguyên nội dung đã nhập |
| Ảnh đang upload | Chặn Lưu / Đăng / Xem trước, dùng thông báo có sẵn `imagePickerWaitingUpload` |
| Sửa tin đã đăng / đã ẩn | Nút chính là "Lưu thay đổi", không có "Lưu nháp" |

**Xem trước giống bản thật:** `ListingDetailView(detail: ListingDetailModel)` là widget duy nhất vẽ nội dung tin. `ListingPreviewScreen` chỉ bọc thêm banner và tắt nút liên hệ. Không viết giao diện thứ hai cho Trang chủ.

---

## 6. Lộ trình triển khai theo cụm (BE + Mobile)

**Cách làm việc:** xong mỗi cụm thì dừng, báo kết quả và chờ review / test. Chỉ làm cụm tiếp theo khi cụm trước đã được duyệt. Mỗi cụm là 1 commit riêng.

| Cụm | Kết quả thấy được trên app | Phụ thuộc |
|---|---|---|
| 1 | Mục "Đăng tin" trong sidebar, danh sách trống | |
| 2 | Chọn phòng → tự fill → lưu nháp | 1 |
| 3 | Ảnh và nút "Đăng tin" | 2 |
| 4 | Chi tiết và Xem trước | 3 |
| 5 | Sửa, ẩn, đăng lại, xoá | 4 |
| 6 | Đẩy tin | 5 |

### Cụm 1: Khung module và danh sách

**Backend**

- [x] Enum, hằng số và `ImageEntityType.LISTING` (mục 3.1).
- [x] Entity `Listing` và migration tạo **đủ cột**, để các cụm sau không phải migrate lại.
- [x] `PERMISSION_CATALOG` thêm `listing`; nhãn `permission.modules.listing` trong `vi.json` / `en.json`.
- [x] `rolePermissionSeeder.ts`: thêm `listing` cho 3 role mẫu.
- [x] `RealtimeEntity.LISTING`.
- [x] `GET /listings`: join phòng, ảnh bìa lấy qua `getImagesMap`, tính `displayState` và `nextPushAt`.
- [x] Gắn `ListingRoutes` vào `workspaceRoutes.ts`.

**Mobile**

- [x] `Perm.listingView/Create/Edit/Delete`, `RealtimeEntity.listing`, enum trong `constanst.dart`.
- [x] `ListingModel`, datasource, repository.
- [x] `ListingBloc`: load, load more, `RealtimeListSync`.
- [x] `ListListingScreen`: tìm kiếm, kéo để tải lại, trạng thái trống. `ListingCard` bản cơ bản.
- [x] `LandlordScreen`: mục sidebar và tab, tạo Bloc với `realtimeClient: realtimeClientOf(context)`.
- [x] i18n `vi` + `en`.

**Nghiệm thu**

- [ ] Chủ trọ thấy mục "Đăng tin", mở ra danh sách trống.
- [ ] Ma trận phân quyền có dòng "Đăng tin" với 4 quyền.
- [ ] Nhân sự không có `listing.view`: không thấy mục này, gọi API trả `403`.
- [ ] `migration:revert` rồi `migration:run` đều chạy được.

### Cụm 2: Tạo tin nháp

**Backend**

- [x] `GET /room-options`.
- [x] `GET /room-source/:roomId`: dùng lại `RoomService.getRoomById`, lấy thêm workspace, phí dịch vụ và tiêu đề gợi ý.
- [x] Hàm dựng `ListingDetailDto` theo danh sách field cho phép (dùng lại ở cụm 4).
- [x] `POST /listings`, chỉ nhận `status = draft`. Vi phạm unique index thì trả `409`, không trả `500`.
- [x] Emit `created`.

**Mobile**

- [x] `ListingDetailModel`, `FieldRules` và `ValidationConfig` cho tin đăng.
- [x] Route `/listing/create` kèm quyền trong `permission_route_guard.dart`.
- [x] `ListingFormScreen`: chọn phòng, hiện field sau khi tải xong, thẻ chỉ xem cho nhóm B và C, các tình huống ở mục 5.5 (trừ ảnh và đăng tin).
- [x] Giá dùng `ThousandsSeparatorInputFormatter` và `parseGroupedInt`.
- [x] Nút tạo tin ở danh sách và trạng thái trống, lọc theo `listing.create`.

> Ở cụm này "Lưu nháp" là nút chính ở cuối màn hình. Cụm 3 chuyển nó lên app bar khi có nút "Đăng tin".

**Nghiệm thu**

- [ ] Mới mở form chỉ thấy ô chọn phòng; chọn xong thì các field được fill đúng.
- [ ] Lưu nháp xong, tin xuất hiện trong danh sách và phòng đó bị mờ ở lần tạo sau.
- [ ] Sửa giá trong tin không làm đổi giá phòng.
- [ ] Sửa diện tích qua "Sửa thông tin phòng" rồi quay lại: diện tích mới, tiêu đề đã nhập còn nguyên.
- [ ] Hai máy cùng mở danh sách: máy kia tự cập nhật.
- [ ] Nhân sự chỉ có quyền `listing` (không có quyền phòng) vẫn tạo được nháp.

### Cụm 3: Ảnh và đăng tin

**Backend**

- [ ] `ImageService.resolveUploadFolder`: đổi kiểm tra "là chủ workspace" thành "có quyền truy cập workspace" qua `PermissionService.getWorkspacePermissions`.
- [ ] `POST /general/upload` nhận `scope`.
- [ ] `CloudinaryService.duplicateImage` nhận thêm thư mục đích (không truyền thì giữ hành vi cũ).
- [ ] Copy ảnh phòng thành ảnh `temp` của tin (mục 4.5).
- [ ] `POST /listings` nhận `images` và `status = published`; kiểm tra điều kiện đăng (mục 4.2); đặt `publishedAt`, `pushedAt`.

**Mobile**

- [ ] `AppImagePicker`: thêm tuỳ chọn "Đặt làm ảnh bìa" và callback trả `List<ImageModel>`. Cả hai mặc định tắt để form phòng và workspace không đổi.
- [ ] Form: khối ảnh fill sẵn ảnh phòng, upload qua `customUploader` với `scope: listing`.
- [ ] Nút "Đăng tin" với validate đầy đủ; "Lưu nháp" trên app bar.
- [ ] Card hiện ảnh bìa và trạng thái.

> Ở cụm này chỉ đăng được khi **tạo mới**. Mở lại nháp đã lưu để đăng cần form sửa, làm ở cụm 5.

**Nghiệm thu**

- [ ] Đăng tin với ảnh phòng trộn ảnh mới, đúng thứ tự, đúng ảnh bìa.
- [ ] **Gỡ ảnh khỏi phòng: ảnh trong tin vẫn xem được.**
- [ ] URL ảnh của tin không chứa email.
- [ ] Thiếu tiêu đề / mô tả / giá / ảnh: không đăng được nhưng vẫn lưu nháp được.
- [ ] Phòng đang có người thuê: bắt buộc chọn ngày trống.
- [ ] Nhân sự upload được ảnh ở cả form tin và form phòng. Người ngoài workspace vẫn bị `403`.

### Cụm 4: Chi tiết và Xem trước

**Backend**

- [ ] `GET /listings/:id`.

**Mobile**

- [ ] `ListingDetailView`: thư viện ảnh vuốt, giá, địa chỉ, thông số, tiện nghi, phí dịch vụ, mô tả, thẻ khu trọ, thanh liên hệ.
- [ ] `ListingPreviewScreen` và route `/listing/preview`, mở được theo 2 cách: truyền sẵn `ListingDetailModel` từ form chưa lưu, hoặc truyền `id` từ danh sách.
- [ ] Nút "Xem trước" trong form; chạm card để xem.
- [ ] Widget test: field trống, phí 0đ, nhãn ngày vào, banner.

**Nghiệm thu**

- [ ] Sửa vài field, chưa lưu, bấm Xem trước: thấy đúng nội dung vừa sửa; quay lại không mất dữ liệu.
- [ ] Lưu rồi mở từ danh sách: giống hệt bản xem trước.
- [ ] Response không chứa các field cấm ở mục 5.2.

### Cụm 5: Sửa, ẩn, đăng lại, xoá

**Backend**

- [ ] `PUT /:id`, `PATCH /:id/status`, `DELETE /:id` theo mục 4.1, 4.2, 4.6.
- [ ] `RoomService.deleteRoom`: xoá tin và ảnh của tin, emit `deleted`.
- [ ] `RoomService.updateRoom`: phòng đang có tin thì emit `bulk_changed` cho `listing`.
- [ ] `RoomService` chỉ inject `ListingRepository`, không inject `ListingService`, để tránh phụ thuộc vòng.

**Mobile**

- [ ] Route `/listing/edit`; form sửa khoá ô chọn phòng và có dòng so sánh giá.
- [ ] Menu thao tác trên card theo quyền, hộp thoại xác nhận xoá.
- [ ] Bộ lọc trạng thái; dòng lý do không hiển thị.
- [ ] `roomDeleteConfirm`: thêm câu "Tin đăng của phòng (nếu có) cũng sẽ bị xoá."

**Nghiệm thu**

- [ ] Đổi phòng sang "Đang có người thuê": tin báo không hiển thị. Đặt ngày trống trong tương lai: hiển thị lại.
- [ ] Mở lại nháp, bổ sung nội dung rồi đăng được.
- [ ] Ẩn rồi đăng lại hoạt động đúng; tin đã đăng không về nháp được.
- [ ] Xoá tin: phòng chọn lại được. Xoá phòng: tin biến mất.
- [ ] Nhân sự chỉ có `view` không thấy nút thao tác, gọi API trả `403`.

### Cụm 6: Đẩy tin và hoàn thiện

**Backend**

- [ ] `POST /:id/push` theo mục 4.4. Câu `UPDATE` phải tự gán `updatedBy`, vì `AuditSubscriber` không chạy với QueryBuilder.
- [ ] Đăng lại tin đã ẩn: áp dụng quy tắc 24 giờ.

**Mobile**

- [ ] Nút "Đẩy tin" và "Đẩy lần cuối: …" trên card.
- [ ] Chưa đủ 24 giờ: nút mờ, ghi "Đẩy lại sau X giờ" (tính từ `nextPushAt`). Tin không hiển thị: ẩn nút.

**Tài liệu**

- [ ] Cập nhật `.agents/rule/roomee.md` và trạng thái trong file này.

**Nghiệm thu**

- [ ] Đẩy tin: lên đầu nhóm tin đã đăng; đẩy lại ngay thì bị chặn.
- [ ] Gọi API 2 lần đồng thời: chỉ 1 lần thành công.
- [ ] Sửa tin không làm đổi vị trí.
- [ ] Đăng lại tin ẩn quá 24 giờ thì lên đầu; chưa quá thì giữ vị trí.

---

## 7. Kịch bản kiểm thử tổng

Chạy sau cụm 6, dùng tài khoản seed.

1. Chủ trọ tạo tin từ phòng trống có đủ ảnh và tiện nghi → xem trước → đăng.
2. Sửa giá phòng → form sửa tin báo lệch giá → bấm "Dùng giá này".
3. Đổi phòng sang có người thuê → tin không hiển thị, không đẩy được → đặt ngày trống → hiển thị lại.
4. Ẩn → đăng lại → đẩy tin → đẩy tiếp và bị chặn.
5. Gán cho nhân sự quyền `listing.view` + `create` → nhân sự tạo được tin nhưng không sửa / xoá được.
6. Mở 2 thiết bị: mọi thao tác ở trên đều tự cập nhật ở máy còn lại.
7. Đổi app sang tiếng Anh: không còn chuỗi tiếng Việt cố định hoặc key chưa dịch.
8. Xoá phòng → tin biến mất.

---

## 8. Rủi ro & lưu ý

| Rủi ro | Cách xử lý |
|---|---|
| Quyền được cache tới 1 giờ (`perm:{userId}`), ngay sau khi thêm quyền mới có thể bị `403` | Mở lại app, hoặc gọi `GET /auth/me/permissions` để tính lại |
| Nhân sự đã có vai trò sẽ chưa có quyền đăng tin | Đúng thiết kế: quyền mới mặc định tắt, chủ trọ tự bật |
| Copy ảnh tốn thêm dung lượng và làm bước lưu chậm hơn | Copy song song; chỉ copy ảnh được chọn; tối đa 10 ảnh |
| Nới quyền upload ảnh hưởng form phòng | Test lại form phòng ở cụm 3 |
| Mô tả phòng có thể chứa ghi chú nội bộ và bị fill vào tin | Ghi chú dưới ô mô tả: "Nội dung này sẽ hiển thị công khai" |
| Backend chưa có test tự động | Typecheck và gọi thử API theo từng mục nghiệm thu; không thêm framework test ở đợt này |

---

## 9. Việc để lại cho module Trang chủ

- **API public:** dùng lại hàm dựng `ListingDetailDto`. Điều kiện hiển thị ở mục 4.3 cần viết thành điều kiện SQL.
- **Sắp xếp:** theo `pushedAt`. Thêm index (`status`, `pushedAt`) khi có câu query thật.
- **Màn chi tiết:** bọc `ListingDetailView`, bật nút Gọi và Zalo.
- **Ảnh khu trọ (cần xử lý trước khi mở công khai):** ảnh workspace hiện có email chủ trọ trong URL. Cần đổi thư mục lưu và chuyển các ảnh cũ. Đợt này chưa ảnh hưởng vì tin chưa hiển thị cho người ngoài.
- **Bản đồ / "gần tôi":** cần thêm toạ độ vào workspace. Nên quyết định sớm, vì workspace tạo trước đó sẽ phải bổ sung vị trí.

---

## 10. Checklist cuối mỗi cụm

- [ ] Đúng phạm vi của cụm, không làm trước việc của cụm sau.
- [ ] Backend: `npm run typecheck` pass; đã gọi thử API, gồm trường hợp lỗi và thiếu quyền.
- [ ] Mobile: `flutter analyze` và `flutter test` pass; có test cho phần mới.
- [ ] Đủ `vi.json` và `en.json` ở cả hai phía.
- [ ] Dùng widget và `DefaultColors` có sẵn; submit form có `LoadingOverlay`.
- [ ] Emit realtime sau khi ghi DB; Bloc được truyền `realtimeClient`.
- [ ] Đã test tay theo mục Nghiệm thu của cụm.
