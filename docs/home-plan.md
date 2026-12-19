# Kế hoạch triển khai: Trang chủ hiển thị tin đăng cho thuê trọ

> Phạm vi: Xây dựng màn hình Trang chủ để người dùng đã đăng nhập khám phá, tìm kiếm, lọc, xem chi tiết và liên hệ các tin đăng cho thuê phòng đang ở trạng thái hiển thị (`visible`). Dùng chung cho cả 3 màn hình: `HomeScreen` (Tenant chưa có HĐ), `TenantScreen` tab 0 (Tenant đã có HĐ) và `LandlordScreen` tab 0 (Chủ trọ / Nhân viên).
>
> Trạng thái: **Đã chốt thiết kế & quyết định chính. Hoàn thành toàn bộ 4 cụm triển khai Trang chủ.**
>
> 👉 **Làm việc theo mục 6**: 4 cụm, mỗi cụm kiểm chứng độc lập trên backend/app. Mục 1–5 là đặc tả để tra cứu.

---

## Mục lục

1. [Mục tiêu & phạm vi](#1-mục-tiêu--phạm-vi)
2. [Quyết định đã chốt](#2-quyết-định-đã-chốt)
3. [Thiết kế giao diện & bố cục](#3-thiết-kế-giao-diện--bố-cục)
4. [Đặc tả Backend & Database](#4-đặc-tả-backend--database)
5. [Đặc tả Mobile](#5-đặc-tả-mobile)
6. [Lộ trình triển khai theo cụm](#6-lộ-trình-triển-khai-theo-cụm)
7. [Kịch bản kiểm thử tổng](#7-kịch-bản-kiểm-thử-tổng)
8. [Rủi ro, lưu ý & việc để lại](#8-rủi-ro-lưu-ý--việc-để-lại)
9. [Checklist cuối mỗi cụm](#9-checklist-cuối-mỗi-cụm)

---

## 1. Mục tiêu & phạm vi

### 1.1 Làm gì

- Xây dựng API danh sách & chi tiết tin đăng cho thuê (bảo vệ bằng `authMiddleware`, **không** kiểm tra quyền thành viên workspace).
- Bổ sung partial index trên bảng `listings` cho sắp xếp theo `pushedAt`.
- Xây dựng feed Trang chủ dùng chung (`HomeFeedView`) với:
  - Header chọn nhanh Tỉnh/Thành (+ Phường/Xã) và chuông thông báo (`NotificationBadge`).
  - Thanh tìm kiếm (debounce 400ms) + nút mở `AppFilterDrawer` có badge số bộ lọc đang bật.
  - Hàng chip lọc nhanh cuộn ngang.
  - Thanh tổng số tin + sắp xếp + **nút chuyển đổi 2 kiểu thẻ: Dọc / Ngang** (lưu vào `FlutterSecureStorage`).
  - Pull-to-refresh và infinite scroll phân trang.
- Gắn `HomeFeedView` vào cả 3 màn hình: `HomeScreen`, `TenantScreen` (tab 0), `LandlordScreen` (tab 0).
- Bổ sung Bottom Navigation Bar **3 tab** (`Trang chủ`, `Tin nhắn`, `Menu`) cho `HomeScreen`.
- Màn chi tiết tin đăng bọc `ListingDetailView` có sẵn, kích hoạt nút **Gọi** (`tel:`) và **Zalo** (`https://zalo.me/...`) bằng `url_launcher`.

### 1.2 Không làm ở đợt này

| Không làm | Ghi chú |
|---|---|
| Public API (không cần đăng nhập) | Hiện bắt buộc đăng nhập / tạo tài khoản trước |
| Migrate thư mục ảnh workspace trên Cloudinary | Đã chốt giữ nguyên ở giai đoạn dev/test; bắt buộc xử lý trước khi launch production (xem mục 8) |
| Bản đồ / "Phòng gần tôi" | Workspace chưa có tọa độ (lat/lng) |
| Yêu thích / lưu tin, lịch sử xem, lượt xem | Chưa có bảng dữ liệu; đã chừa vị trí góc trên phải ảnh dọc cho nút tim sau này |
| Realtime broadcast cho toàn bộ người xem Trang chủ | Tránh phát socket & query DB hàng loạt; dùng pull-to-refresh + reload khi đổi bộ lọc |
| Lọc theo tiện nghi (`amenityIds`) | Chưa đưa vào v1 để giữ truy vấn gọn; có thể bổ sung sau |

---

## 2. Quyết định đã chốt

| # | Quyết định | Lý do |
|---|---|---|
| D1 | **Kiểu thẻ tin đăng:** Hỗ trợ **2 kiểu (Dọc ảnh 16:9 & Ngang compact ảnh vuông)** có nút chuyển đổi ngay trên toolbar | Đáp ứng cả nhu cầu xem ảnh lớn lẫn quét nhanh nhiều tin |
| D2 | **Lưu chế độ xem:** Persist key `home_listing_view_mode` (`vertical` \| `horizontal`) trong `FlutterSecureStorage` | Giữ đúng lựa chọn người dùng giữa các lần mở app |
| D3 | **Phạm vi gắn Trang chủ:** Dùng chung `HomeFeedView` cho `HomeScreen`, `TenantScreen` (tab 0) và `LandlordScreen` (tab 0) | Không nhân đôi code; cả chủ trọ và người thuê có HĐ vẫn xem được thị trường |
| D4 | **Bottom Nav cho `HomeScreen`:** Thêm 3 tab (`Trang chủ`, `Tin nhắn`, `Menu`) tái sử dụng `MenuScreen` | Người dùng mới vẫn truy cập được Hồ sơ, Đổi mật khẩu, Thông báo và Đăng xuất sau khi bỏ nút Đăng xuất giữa màn hình |
| D5 | **Xác thực API:** Toàn bộ endpoint `/api/v1/listings*` đều gắn `authMiddleware` (chưa làm public) | Đơn giản hóa giai đoạn hiện tại, tái sử dụng luồng Auth/Refresh Token có sẵn |
| D6 | **`workspace.images` (Hướng 1):** Giữ nguyên trả `workspace.images` trong `ListingDetailDto` ở giai đoạn dev/test | Hiển thị đầy đủ ảnh đại diện khu trọ ở mục "Đăng bởi". Ghi chú bắt buộc migrate thư mục ảnh trước khi mở production |

---

## 3. Thiết kế giao diện & bố cục

### 3.1 Tổng thể màn hình (Wireframe)

```text
┌─────────────────────────────────────────┐
│ 📍 TP. Hồ Chí Minh ▾             🔔(2)  │  ← Header khu vực & Thông báo
├─────────────────────────────────────────┤
│ [ 🔍 Tìm đường, khu trọ, tiêu đề... ]   │  ← Search bar (debounce 400ms)
│                                    [🎛2]│     + Nút mở AppFilterDrawer
├─────────────────────────────────────────┤
│ (Tất cả) (Phòng trọ) (CH mini) (KTX) →  │  ← Chip lọc nhanh (cuộn ngang)
├─────────────────────────────────────────┤
│ 128 tin phù hợp    [Mới đẩy ▾] [▤ / ☰]  │  ← Toolbar: tổng số, sort, toggle view
├─────────────────────────────────────────┤
│  Danh sách tin (Dọc hoặc Ngang)         │  ← Pull-to-refresh + Infinite scroll
│  ...                                    │
├─────────────────────────────────────────┤
│  Trang chủ  │  ...  │ Tin nhắn │  Menu  │  ← Bottom Navigation Bar
└─────────────────────────────────────────┘
```

### 3.2 Xử lý AppBar & Bottom Nav trên 3 màn hình

| Màn hình | AppBar chung | Bottom Nav | Tab 0 |
|---|---|---|---|
| `HomeScreen` (Tenant chưa có HĐ) | Không dùng (dùng header của `HomeFeedView`) | **Thêm mới 3 tab:** `Trang chủ`, `Tin nhắn`, `Menu` | `HomeFeedView` |
| `TenantScreen` (Tenant đã có HĐ) | **Ẩn** khi `_selectedIndex == 0` | Giữ nguyên `tenantNavItems` (4 tab) | `HomeFeedView` |
| `LandlordScreen` (Chủ trọ / NV) | **Ẩn** khi `_selectedIndex == 0` | Giữ nguyên `landlordNavItems` (5 tab) | `HomeFeedView` |

> Lưu ý: Tái sử dụng `NotificationBadge` trên chuông thông báo ở header `HomeFeedView` (bấm vào `context.push(AppRoutes.notifications)`) và giữ nguyên `NotificationBadge` trên tab `Menu` theo design hiện tại.

### 3.3 Hai kiểu thẻ tin đăng (`HomeListingCard`)

Dùng **chung** `DefaultColors`, `FontSizes`, `AppBadge` từ `lib/core/configs/app_theme.dart` và `lib/core/widgets/app_badge.dart`. **Không** dùng lại `ListingCard` quản lý (vì thẻ đó chứa mã phòng, trạng thái nháp/ẩn, nút đẩy tin và popup menu).

#### Kiểu A — Dọc (`ListingViewMode.vertical`, mặc định)
```text
┌────────────────────────────────────┐
│ ┌────────────────────────────────┐ │
│ │ [Dọn vào ngay]     Ảnh 16:9    │ │  ← góc trên trái: badge dọn vào
│ │                          [1/6] │ │  ← góc dưới phải: tổng số ảnh (nếu > 1)
│ └────────────────────────────────┘ │
│ 3.500.000đ/tháng      25m² · 2 ng  │  ← giá màu secondary bold, thông số nhỏ
│ Phòng ban công thoáng mát gần ĐH...│  ← tối đa 2 dòng, ellipsis
│ 📍 P. Linh Trung, TP. Thủ Đức      │  ← địa chỉ rút gọn (phường, tỉnh)
│ [Phòng trọ] [Chỉ nữ]    2 giờ trước│  ← loại hình, giới tính (nếu != any), pushedAt
└────────────────────────────────────┘
```

#### Kiểu B — Ngang (`ListingViewMode.horizontal`)
```text
┌────────────────────────────────────┐
│ ┌──────────┐ 3.500.000đ/tháng      │  ← ảnh vuông 104×104, bo góc 12
│ │          │ Phòng ban công thoáng │  ← tối đa 2 dòng
│ │ Ảnh 1:1  │ 25m² · 2 ng · P. Linh │  ← gộp gọn 1 dòng, ellipsis
│ │   [1/6]  │ [Dọn ngay] [Chỉ nữ]   │  ← badge gọn + thời gian pushedAt
│ └──────────┘           2 giờ trước │
└────────────────────────────────────┘
```

**Quy tắc hiển thị dữ liệu trên thẻ:**
- Giá thuê: `FunctionHelper.formatCurrency(item.rentPrice)` + `t('listingPricePerMonth')` (nếu `0` → `t('listingContactForPrice')`).
- Trạng thái dọn vào:
  - `availableFrom == null` hoặc `<= hôm nay`: badge `DefaultColors.success` — `t('listingAvailableNow')` (thẻ ngang rút gọn nếu cần để không tràn dòng).
  - `availableFrom > hôm nay`: badge `DefaultColors.info` — `t('listingAvailableFromDate', {'date': ...})`.
- Thời gian đẩy tin: chỉ hiện khi `pushedAt != null`, dùng lại `timeAgoRecent` / `timeAgoHours` / `timeAgoDays` sẵn có trong `vi.json`.
- Badge giới tính: chỉ hiển thị khi `genderPreference != ListingGenderPreference.any`.
- Placeholder ảnh: nền `DefaultColors.background` + `Icons.image_outlined` (hoặc `Icons.broken_image_outlined` khi lỗi tải mạng).

### 3.4 Khu vực tìm kiếm, lọc & sắp xếp

- **Header khu vực (`LocationPickerSheet`):**
  - Mặc định lấy `user.province` (từ `AuthBloc`) nếu user đã cập nhật hồ sơ; chưa có thì `Toàn quốc`.
  - Chọn **Tỉnh/Thành phố** → nạp danh sách **Phường/Xã** qua `/general/provinces/:provinceId/wards` (tùy chọn "Tất cả phường/xã").
  - Đặt ở sheet riêng để tránh lỗi dropdown phụ thuộc nhau trong `AppFilterSection` (vì `loadOptionsAsync` của `AppFilterSection` chỉ chạy 1 lần trong `initState()`).
- **Hàng chip lọc nhanh (cuộn ngang, `ChoiceChip` đồng bộ `ListListingScreen`):**
  - `Tất cả`
  - Loại hình: `Phòng trọ` (`rented_room`), `Chung cư mini` (`apartment/mini_house`), `Ký túc xá` (`dormitory`)
  - Nhanh: `Dọn vào ngay` (`availableNow = true`)
  - Được chọn: nền `DefaultColors.primary`, chữ trắng; chưa chọn: nền `DefaultColors.background`, viền `DefaultColors.border`.
- **Ngăn bộ lọc nâng cao (`AppFilterDrawer` + `FilterFieldConfig`):**
  - **Loại hình** (`chips`): `WorkspaceType`
  - **Khoảng giá** (`range`, `formatThousands: true`): `minPrice` – `maxPrice` (đ/tháng)
  - **Diện tích** (`range`, `allowDecimal: true`): `minArea` – `maxArea` (`m²`)
  - **Giới tính ưu tiên** (`chips`): `ListingGenderPreference` (`any`, `male`, `female`)
  - **Số người tối đa tối thiểu** (`chips`): `1`, `2`, `3`, `4+` (param `minOccupants` — tức phòng ở được tối thiểu `N` người)
  - **Thời điểm dọn vào** (`chips`): `Tất cả` / `Có thể dọn vào ngay`
  - Nút `Áp dụng` / `Đặt lại` dùng cơ chế có sẵn của `AppFilterDrawer`.
- **Sắp xếp (popup menu / bottom sheet từ toolbar):**
  - `newest` — Mới đẩy nhất *(mặc định: `pushedAt DESC, createdAt DESC`)*
  - `price_asc` — Giá thấp → cao
  - `price_desc` — Giá cao → thấp
  - `area_desc` — Diện tích lớn nhất

### 3.5 Trạng thái rỗng, lỗi & tải dữ liệu

- **Đang tải lần đầu:** `CircularProgressIndicator(color: DefaultColors.primary)`.
- **Không có kết quả:** `AppEmptyState` (`Icons.search_off_rounded`) kèm nút **"Xoá bộ lọc"** (nếu đang có search/filter).
- **Lỗi mạng / API:** `AppEmptyState` (`Icons.error_outline_rounded`, `DefaultColors.danger`) kèm nút **"Thử lại"**.
- **Tải thêm:** spinner nhỏ cuối danh sách khi cuộn còn `≤ 200px`.

---

## 4. Đặc tả Backend & Database

### 4.1 Database Migration

Thêm partial index trên entity `_backend/src/entities/listing.ts` và sinh migration TypeORM:

```ts
@Index("IDX_listings_status_pushed_active", ["status", "pushedAt"], {
  where: '"deletedAt" IS NULL',
})
```

### 4.2 Module & Route

Tạo module mới `_backend/src/modules/homeListing/` (hoặc đặt tách biệt rõ khỏi module quản lý workspace):

```text
_backend/src/modules/homeListing/
  homeListingSchema.ts       # Zod schema query & params
  homeListingController.ts   # Controller gọi service, trả CustomResponse.success
  homeListingService.ts      # Nghiệp vụ feed & chi tiết công khai cho user đăng nhập
  homeListingRoutes.ts       # Router gắn authMiddleware
```

Đăng ký trong `_backend/src/routes.ts`:
```ts
apiRouter.use("/listings", this.homeListingRoutes.router);
```

| Method | Path | Auth | Mô tả |
|---|---|---|---|
| `GET` | `/api/v1/listings` | `authMiddleware` | Danh sách tin `VISIBLE` có phân trang, search, filter, sort |
| `GET` | `/api/v1/listings/:id` | `authMiddleware` | Chi tiết tin `VISIBLE` (không tồn tại / không `VISIBLE` → `404`) |

### 4.3 Điều kiện SQL `VISIBLE`

Đóng gói thành method tái sử dụng trong `ListingRepository` (`applyVisibleCondition(qb, today)`), khớp quy tắc mục 4.3 của `docs/listing-plan.md`:

```sql
listing."deletedAt" IS NULL
AND listing.status = 'published'
AND workspace."deletedAt" IS NULL
AND workspace.status = 1
AND room."deletedAt" IS NULL
AND room.status != 'inactive'
AND (
  room.status = 'available'
  OR (
    room.status IN ('occupied', 'maintenance')
    AND listing."availableFrom" >= :today
  )
)
```

- `:today` lấy bằng helper `todayInVietnam()` (`Asia/Ho_Chi_Minh`, tách ra `src/utils/` hoặc export từ `listingService.ts` để dùng chung).
- `queryPublicFeed()` join `listing.room` (`innerJoinAndSelect`), `listing.workspace` (`innerJoinAndSelect`), `workspace.province` (`innerJoinAndSelect`), `workspace.ward` (`innerJoinAndSelect`).
- `findPublicById(id)` dùng cùng điều kiện `applyVisibleCondition` + `AND listing.id = :id` và load thêm `room.roomAmenities` → `amenity`. **Tuyệt đối không gọi `roomService.getRoomById`** (tránh bị chặn bởi kiểm tra quyền thành viên workspace).

### 4.4 Zod Query Schema (`homeListingSchema.ts`)

Kế thừa `baseQuerySchema` (`_backend/src/utils/queryHelper.ts`):

```ts
export const homeListingIdParamSchema = z.object({
  id: ruleValidates.uuidRule(),
});

export const homeListingQuerySchema = baseQuerySchema.extend({
  provinceId: z.coerce.number().int().positive().optional(),
  wardId: z.coerce.number().int().positive().optional(),
  workspaceType: z.nativeEnum(WorkspaceType).optional(),
  minPrice: z.coerce.number().int().min(0).max(LISTING_PRICE_MAX).optional(),
  maxPrice: z.coerce.number().int().min(0).max(LISTING_PRICE_MAX).optional(),
  minArea: z.coerce.number().min(0).optional(),
  maxArea: z.coerce.number().min(0).optional(),
  genderPreference: z.nativeEnum(ListingGenderPreference).optional(),
  minOccupants: z.coerce.number().int().min(1).max(20).optional(),
  availableNow: z
    .preprocess(
      (val) => val === "true" || val === true || val === "1" || val === 1,
      z.boolean(),
    )
    .optional(),
  sort: z
    .enum(["newest", "price_asc", "price_desc", "area_desc"])
    .default("newest"),
});
```

- **Search fields (`QueryHelper.applySearch`):** `["listing.title", "workspace.name", "workspace.address"]`.
- **Filter `availableNow = true`:** `room.status = 'available' OR (listing."availableFrom" IS NOT NULL AND listing."availableFrom" <= :today)`.
- **Filter `minOccupants`:** `room.maxOccupants >= :minOccupants`.
- **Sắp xếp (`sort`):**
  - `newest`: `listing.pushedAt DESC NULLS LAST`, `listing.createdAt DESC`
  - `price_asc`: `listing.rentPrice ASC`, `listing.pushedAt DESC NULLS LAST`
  - `price_desc`: `listing.rentPrice DESC`, `listing.pushedAt DESC NULLS LAST`
  - `area_desc`: `room.area DESC NULLS LAST`, `listing.pushedAt DESC NULLS LAST`
- **Validate query:** Nếu project đang dùng `validate(schema)` cho `req.body`, kiểm tra hoặc parse `homeListingQuerySchema.safeParse(req.query)` theo pattern `listingController.ts` / `roomController.ts`.

### 4.5 DTO Response

#### Danh sách (`FeedListingItemDto` — chỉ field công khai)
```ts
export interface FeedListingItemDto {
  id: string;
  title: string | null;
  rentPrice: number;
  availableFrom: string | null;
  genderPreference: ListingGenderPreference;
  pushedAt: Date | null;
  coverImageUrl: string | null;
  imageCount: number;
  room: {
    area: number | null;
    maxOccupants: number;
    floor: number | null;
  };
  workspace: {
    type: WorkspaceType;
    province: AdministrativeUnitDto;
    ward: AdministrativeUnitDto;
  };
}
```
> Không trả `userId`, email, `room.id`, `room.code`, `createdBy`, `updatedBy`, hay `contactPhone` trên danh sách feed.
> `coverImageUrl` & `imageCount` lấy từ `this.imageService.getImagesMap(ImageEntityType.LISTING, ids)` (đã có sẵn, không tốn thêm query N+1).

#### Chi tiết (`GET /api/v1/listings/:id`)
Tái sử dụng **nguyên cấu trúc `ListingDetailDto`** (tách `buildListingDetailDto` / `toUnitDto` từ `listingService.ts` ra helper dùng chung hoặc method public trên `ListingService`):
- Bao gồm: `title`, `description`, `rentPrice`, `deposit`, `availableFrom`, `minLeaseMonths`, `genderPreference`, `pushedAt`, `images`, `room` (`floor`, `area`, `maxOccupants`, `amenities`, `customAmenities`), `serviceFees` (`isActive = true`, không có ghi chú nội bộ), `workspace` (`id`, `name`, `type`, `icon`, `color`, `description`, **`images` (theo D6)**, `address`, `province`, `ward`, `contactName`, `contactPhone`, `contactZalo`).
- Nếu không tìm thấy hoặc tin không thỏa điều kiện `VISIBLE` → `throw AppError.notFound(t("listing.notFound"))`.

---

## 5. Đặc tả Mobile

### 5.1 Cấu trúc thư mục mới (`lib/features/home/`)

```text
lib/features/home/
  data/
    models/
      home_listing_model.dart           # HomeListingModel + ListingViewMode enum
    home_listing_remote_datasource.dart # GET /listings, GET /listings/:id
    home_listing_repository.dart        # IHomeListingRepository + HomeListingRepository
  presentation/
    bloc/
      home_feed_bloc.dart               # Bloc + Event + State (load, loadMore, filter, sort, viewMode)
      home_feed_event.dart
      home_feed_state.dart
    screens/
      home_listing_detail_screen.dart   # Bọc ListingDetailView, xử lý onCall & onZalo
    widgets/
      home_feed_view.dart               # Widget Trang chủ dùng chung cho 3 màn hình
      home_listing_card.dart            # Thẻ tin đăng hỗ trợ 2 mode: vertical & horizontal
      location_picker_sheet.dart        # Bottom sheet chọn Tỉnh/Thành & Phường/Xã
```

### 5.2 Quản lý state & lưu chế độ xem

- **`HomeFeedBloc`:**
  - Nhận `IHomeListingRepository?` (tiện mock cho widget test) và `FlutterSecureStorage?` (hoặc storage helper).
  - State `HomeFeedState` giữ: `items`, `total`, `page`, `totalPages`, `isLoading`, `isLoadingMore`, `errorMessage`, `filters` (`HomeFeedFilters`), `viewMode` (`ListingViewMode`), `hasInitialized`.
  - Khi init: đọc `home_listing_view_mode` từ `FlutterSecureStorage` (mặc định `vertical`); nếu user đang có `province` trong `AuthBloc`, gán mặc định `provinceId` + `province` trước khi gọi load lần đầu.
  - Khi đổi `viewMode`: emit state mới ngay (0ms) và ghi `home_listing_view_mode` xuống `FlutterSecureStorage`.
  - Dùng `CancelToken` hoặc tăng `_requestId` để tránh response cũ ghi đè kết quả lọc/search mới.
- **Vòng đời `BlocProvider<HomeFeedBloc>`:**
  - Tạo cục bộ trong `HomeFeedView` (mỗi màn hình gốc chỉ render 1 `HomeFeedView` và sống trong `IndexedStack`, không bị tạo lại khi chuyển tab).

### 5.3 Tích hợp vào 3 màn hình & Router

- **`lib/core/screens/home_screen.dart`:**
  - Chuyển sang `StatefulWidget` với `IndexedStack` 3 tab:
    0. `HomeFeedView()` (`Trang chủ`)
    1. Placeholder `navMessages` (`Icons.chat_bubble_outline`)
    2. `MenuScreen()` (`Menu` — có nút Hồ sơ, Thông báo, Đăng xuất)
  - `BottomNavigationBar` map từ hằng số mới `guestTenantNavItems` trong `lib/utils/constanst.dart` (3 item: `navHome`, `navMessages`, `navMenu`).
  - Giữ `BlocListener<AuthBloc, AuthState>` chuyển về `AppRoutes.welcome` khi `Unauthenticated`.
- **`lib/core/screens/tenant_screen.dart`:**
  - Khi `_selectedIndex == 0`: `appBar: null` (để `HomeFeedView` tự dựng header trong `SafeArea`).
  - Thay `_buildHomeTab()` bằng `const HomeFeedView()`.
- **`lib/core/screens/landlord_screen.dart`:**
  - Khi `_selectedIndex == 0`: `appBar: null`.
  - Thay `_buildHomeDashboard(context)` bằng `const HomeFeedView()`.
- **`lib/core/router/app_router.dart`:**
  - Thêm `AppRoutes.listingDetail = '/listings/detail'` nhận `extra: {'listingId': String}` (hoặc `'/listings/:id'`), điều hướng tới `HomeListingDetailScreen`.

### 5.4 Package mới & Cấu hình gọi điện / Zalo

- Cài `url_launcher` vào `pubspec.yaml`.
- Android (`android/app/src/main/AndroidManifest.xml`): thêm `<queries>` cho scheme `tel` và `https`.
- iOS (`ios/Runner/Info.plist`): thêm `LSApplicationQueriesSchemes` gồm `tel`.
- Trong `HomeListingDetailScreen`:
  - `onCall`: `launchUrl(Uri(scheme: 'tel', path: phone))`. Nếu không mở được → `AppNotification.showError`.
  - `onZalo`: chuẩn hóa số (chỉ giữ chữ số) → `launchUrl(Uri.parse('https://zalo.me/$cleanPhone'), mode: LaunchMode.externalApplication)`.

### 5.5 Đa ngôn ngữ (i18n)

Bổ sung đủ cả `vi.json` và `en.json`:
- **Backend (`_backend/src/locales/`):** hiện chưa cần thêm nhiều key mới vì tái sử dụng `listing.notFound`, `common.*`. Chỉ thêm nếu có message lỗi query riêng.
- **Mobile (`assets/translations/`):**
  - `homeSearchHint`, `homeAllLocations`, `homeSelectLocationTitle`, `homeAllWards`, `homeResultsCount` (`{count} tin phù hợp`)
  - `homeSortNewest`, `homeSortPriceAsc`, `homeSortPriceDesc`, `homeSortAreaDesc`
  - `homeFilterWorkspaceType`, `homeFilterPriceRange`, `homeFilterAreaRange`, `homeFilterGender`, `homeFilterOccupants`, `homeFilterAvailability`, `homeFilterAvailableNow`, `homeFilterReset`, `homeOccupantsAtLeast` (`{count}+ người`)
  - `homeViewVertical`, `homeViewHorizontal`
  - `homeEmptyTitle`, `homeEmptySubtitle`, `homeClearFilters`
  - `homeAvailableNowShort` (`Dọn ngay` — dùng cho thẻ ngang compact)
  - `homeLaunchPhoneError`, `homeLaunchZaloError`
  - *(Tái sử dụng các key có sẵn: `homeTitle`, `navHome`, `navMessages`, `navMenu`, `listingPricePerMonth`, `listingContactForPrice`, `listingAvailableNow`, `listingAvailableFromDate`, `timeAgoRecent`, `timeAgoHours`, `timeAgoDays`, `filterAll`, `filterTitle`, `retry`.)*

---

## 6. Lộ trình triển khai theo cụm

### Cụm 1: Backend API & Index DB ✅
> **Trạng thái: Đã hoàn thành.**
> - Entity index `IDX_listings_status_pushed_active` trong `_backend/src/entities/listing.ts` + migration `1797610864492-AddListingStatusPushedIndex` đã chạy và verify tồn tại bằng MCP dbhub.
> - Repository: `applyVisibleCondition`, `queryPublicFeed`, `findPublicById`; export dùng chung `todayInVietnam`, `toUnitDto`, `buildListingDetailDto`.
> - Module `_backend/src/modules/homeListing/` (schema, service, controller, routes gắn `authMiddleware`) đăng ký `/listings` tại `_backend/src/routes.ts`.
> - Verify: `npm run typecheck` & `npm run build` pass; không token → `401`; feed/detail/filter/sort/pagination đã kiểm chứng trên dữ liệu thật (tin không `VISIBLE`/không tồn tại → `404`).
- **DB:** Thêm `IDX_listings_status_pushed_active` trong `_backend/src/entities/listing.ts` → chạy `migration:generate` & `migration:run` → verify: kiểm tra index tồn tại bằng MCP dbhub (`SELECT` / `SHOW`).
- **Repository:** Thêm `applyVisibleCondition`, `queryPublicFeed`, `findPublicById` trong `_backend/src/repositories/listingRepository.ts` (và export helper `todayInVietnam`).
- **Module `homeListing`:** Tạo schema, service (tái sử dụng cấu trúc `ListingDetailDto`), controller, routes gắn `authMiddleware`, đăng ký `/listings` tại `_backend/src/routes.ts`.
- **Verify:** `npm run typecheck` pass; gọi thử:
  - Không token → `401`.
  - Có token (tenant chưa có HĐ) → `GET /api/v1/listings` chỉ trả tin `VISIBLE` (không lẫn tin draft/hidden/room inactive/workspace inactive/room occupied quá hạn).
  - Filter theo `provinceId`, `wardId`, `workspaceType`, `minPrice`/`maxPrice`, `minArea`/`maxArea`, `genderPreference`, `minOccupants`, `availableNow`, `search`, và 4 kiểu `sort`.
  - `GET /api/v1/listings/:id` của workspace người khác trả `200` đầy đủ DTO; tin ẩn/nháp trả `404`.

### Cụm 2: Mobile Data, `HomeFeedView` (2 kiểu thẻ) & gắn 3 màn hình ✅
> **Trạng thái: Đã hoàn thành.**
> - Data layer: `HomeListingModel`, `ListingViewMode`, `HomeListingSort`, `HomeListingRemoteDataSource` (`GET /listings`, `GET /listings/:id`), `HomeListingRepository`.
> - `HomeFeedBloc` (event/state, filters/sort/viewMode): tải trang đầu, pull-to-refresh, load more, đổi filter/sort/viewMode; đọc/ghi `home_listing_view_mode` trong `FlutterSecureStorage`; chống race bằng `_requestId` và chống trùng item khi nối trang.
> - `HomeListingCard` hỗ trợ 2 kiểu Dọc (ảnh 16:9) / Ngang (ảnh 104×104); `HomeFeedView` có toolbar tổng số + toggle Dọc/Ngang, pull-to-refresh, infinite scroll (≤ 200px), loading/empty/error và nút xoá bộ lọc.
> - Tích hợp: `HomeScreen` thêm Bottom Nav 3 tab (`guestTenantNavItems`) + `MenuScreen`; `TenantScreen` & `LandlordScreen` ẩn AppBar ở tab 0 và dùng `HomeFeedView`.
> - Đã bổ sung key i18n cần dùng cho Cụm 2 vào cả `vi.json` và `en.json`.
> - Verify: `flutter analyze` không phát sinh lỗi/cảnh báo mới; `flutter test` pass toàn bộ 330 test (đã cập nhật test cũ bị ảnh hưởng); kiểm chứng widget toggle Dọc/Ngang + persist storage, empty/error và pagination.
- Tạo `HomeListingModel`, `HomeListingRemoteDataSource`, `HomeListingRepository`, `HomeFeedBloc` (đọc/ghi `home_listing_view_mode` qua `FlutterSecureStorage`).
- Tạo `HomeListingCard` (Vertical 16:9 + Horizontal 104×104) và `HomeFeedView` (khung cơ bản + toolbar tổng số + nút toggle Dọc/Ngang + pull-to-refresh + pagination + loading/empty/error).
- Gắn vào `HomeScreen` (thêm Bottom Nav 3 tab `guestTenantNavItems`), `TenantScreen` (ẩn AppBar ở tab 0), `LandlordScreen` (ẩn AppBar ở tab 0).
- **Verify:** `flutter analyze` pass; test cả 3 tài khoản seed (`vantoan@roomee.vn`, `minhtuan@roomee.vn`, `huybach2002ct@gmail.com`), chuyển đổi Dọc/Ngang, tắt mở lại app vẫn giữ đúng chế độ xem đã chọn.

### Cụm 3: Header khu vực, Tìm kiếm, Lọc nhanh, Sắp xếp & Bộ lọc nâng cao ✅
> **Trạng thái: Đã hoàn thành.**
> - `LocationPickerSheet`: chọn Tỉnh/Thành → Phường/Xã theo 2 bước qua `/general/provinces*`, có `Toàn quốc` / `Tất cả phường/xã`, mặc định theo `user.province` của `AuthBloc`.
> - Header `HomeFeedView`: nút khu vực + `NotificationBadge` mở `AppRoutes.notifications`, ô search debounce 400ms có nút xoá, nút `tune` kèm badge số bộ lọc đang bật.
> - Hàng `ChoiceChip` lọc nhanh (`Tất cả`, loại hình, `Có thể dọn vào ngay`) đồng bộ với state filter; menu sắp xếp `AppPopupMenu` 4 kiểu (`newest`, `price_asc`, `price_desc`, `area_desc`).
> - `AppFilterDrawer`: loại hình, khoảng giá (`formatThousands: true`), diện tích (`allowDecimal: true`), giới tính ưu tiên, số người tối thiểu (`minOccupants`), thời điểm dọn vào (`availableNow`); `Áp dụng`/`Đặt lại` đồng bộ query và giữ search hiện tại.
> - `HomeFeedFilters.copyWith` hỗ trợ xoá field; xoá bộ lọc từ empty state đồng thời reset ô search; pagination/filter/sort giữ cơ chế chống race và chống trùng item.
> - Đã bổ sung đủ key i18n cho Cụm 3 vào `vi.json` và `en.json`.
> - Verify: `flutter test` pass toàn bộ 330 test; `flutter analyze` không phát sinh lỗi/cảnh báo mới; kiểm chứng widget cho search debounce 400ms, chip, sort, drawer (giá format hàng nghìn + diện tích thập phân), location 2 bước và xoá bộ lọc.
- Tạo `LocationPickerSheet` (Tỉnh/Thành → Phường/Xã, dùng API `/general/provinces*` có sẵn; mặc định theo `user.province` nếu có).
- Hoàn thiện Header `HomeFeedView` (Location button + `NotificationBadge`), ô Search debounce 400ms + nút `tune` có badge số lượng filter.
- Thêm hàng `ChoiceChip` lọc nhanh, menu sắp xếp (`newest`, `price_asc`, `price_desc`, `area_desc`) và `AppFilterDrawer` (giá `formatThousands: true`, diện tích `allowDecimal: true`, loại hình, giới tính, số người, dọn vào ngay).
- **Verify:** thử tổ hợp location + search + chip + drawer filter + sort + xoá bộ lọc + pagination không bị trùng item hoặc lệch response.

### Cụm 4: Màn chi tiết, Gọi/Zalo, i18n & Tests ✅
> **Trạng thái: Đã hoàn thành.**
> - Cài `url_launcher`; cấu hình `<queries>` cho `tel`/`https` trong `android/app/src/main/AndroidManifest.xml` và `LSApplicationQueriesSchemes` (`tel`) trong `ios/Runner/Info.plist`.
> - `HomeListingDetailScreen` bọc `ListingDetailView`, tải chi tiết qua `IHomeListingRepository.getFeedListingDetail`, xử lý **Gọi** (`tel:`) và **Zalo** (`https://zalo.me/<số đã chuẩn hoá>`, `LaunchMode.externalApplication`), báo lỗi bằng `AppNotification.showError`; có loading/error/retry.
> - Nối route `AppRoutes.listingDetail` (`/listings/detail`, `extra: {'listingId': ...}`) và bấm thẻ `HomeListingCard` ở `HomeFeedView` để mở chi tiết.
> - Bổ sung đủ key i18n còn lại cho cả `vi.json` và `en.json` (bao gồm `homeLaunchPhoneError`, `homeLaunchZaloError`, `listingDetailTitle`).
> - Test: thêm `home_listing_card_test.dart` (Dọc/Ngang, badge ngày 1 dòng, giá 0/liên hệ), `home_feed_view_test.dart` (toggle view + persist storage, empty/error/retry) và `home_listing_detail_screen_test.dart` (hiển thị chi tiết, URI tel/Zalo + mode, lỗi mở app, lỗi/retry tải dữ liệu); cập nhật các test cũ bị ảnh hưởng.
> - Verify: `flutter test` pass **338/338**; `flutter analyze` không phát sinh lỗi/cảnh báo mới trong code vừa thêm; `npm run typecheck` backend pass.
- Cài `url_launcher`, cấu hình `AndroidManifest.xml` & `Info.plist`.
- Tạo `HomeListingDetailScreen` bọc `ListingDetailView`, nối route `AppRoutes.listingDetail` và bật `onCall` / `onZalo`.
- Hoàn thiện `vi.json` & `en.json` cho toàn bộ chuỗi mới.
- Cập nhật test cũ bị ảnh hưởng (`test/features/home/home_screen_test.dart`, `test/core/screens/wrapper_screen_test.dart`, `test/features/auth/auth_screens_test.dart`, `test/core/permission/permission_test.dart`, `test/features/workspace/workspace_screen_test.dart`) và thêm test mới cho `HomeListingCard` (Dọc/Ngang), `HomeFeedView` (toggle view, persist storage, empty/error), `HomeListingDetailScreen`.
- **Verify:** `npm run typecheck`, `flutter analyze`, `flutter test` đều pass.

---

## 7. Kịch bản kiểm thử tổng

1. Tenant chưa có HĐ đăng nhập → vào `HomeScreen` có Bottom Nav 3 tab (`Trang chủ`, `Tin nhắn`, `Menu`), thấy feed tin đăng; vào tab `Menu` vẫn đăng xuất / sửa hồ sơ bình thường.
2. Tenant có HĐ và Chủ trọ đăng nhập → tab `Trang chủ` hiển thị cùng `HomeFeedView`, không bị trùng 2 AppBar, các tab khác (`Trọ của tôi`, `Workspace`, `Quản lý trọ`, `Menu`) hoạt động bình thường.
3. Bấm toggle chuyển **Dọc ↔ Ngang**, tắt app mở lại → giữ nguyên kiểu xem cũ.
4. Chọn Tỉnh/Thành rồi chọn Phường/Xã → danh sách cập nhật đúng; đổi về `Toàn quốc` → hiện lại tất cả.
5. Lọc theo khoảng giá (`1.500.000` – `4.000.000`), diện tích (`20` – `35.5`), loại hình, giới tính, `Dọn vào ngay`, kết hợp search & sort → số lượng và thứ tự đúng.
6. Cuộn xuống cuối tải trang tiếp theo; kéo xuống để pull-to-refresh.
7. Bấm vào tin → mở chi tiết bằng `ListingDetailView`, thấy đủ ảnh, tiện nghi, phí dịch vụ, thông tin khu trọ (kể cả ảnh workspace); bấm **Gọi** và **Zalo** mở đúng ứng dụng.
8. Chủ trọ ẩn tin hoặc chuyển phòng sang `inactive` → user khác mở lại/refresh Trang chủ thì tin biến mất; mở lại link chi tiết cũ trả `404` kèm thông báo thân thiện.
9. Đổi ngôn ngữ sang tiếng Anh (`en`) → không còn chuỗi tiếng Việt cứng hoặc key chưa dịch.

---

## 8. Rủi ro, lưu ý & việc để lại

| Rủi ro / Việc để lại | Cách xử lý |
|---|---|
| **Ảnh workspace lộ email trong URL (`workspace.images`)** | Đã chấp nhận giữ ở giai đoạn dev/test (D6). **Bắt buộc làm trước khi mở production:** đổi đường dẫn upload ảnh workspace sang `workspaces/<workspaceId>` + viết script migrate ảnh cũ trên Cloudinary |
| **Ghi nhớ `home_listing_view_mode` theo user hay theo thiết bị** | Lưu chung theo thiết bị trong `FlutterSecureStorage` là đủ gọn; không cần xóa khi đăng xuất |
| **Trang chủ có nhiều `user` đã lưu `province` nhưng khu vực đó chưa có tin** | Hiển thị rõ `AppEmptyState` kèm nút *"Xem toàn quốc"* (gỡ filter `provinceId`) để tránh cảm giác app không có dữ liệu |
| **Sẵn sàng cho Public API sau này** | Đã tách riêng module `homeListing` và route `/api/v1/listings`; khi cần mở public chỉ cần bỏ `authMiddleware` và hoàn tất migrate `workspace.images` |
| **Phòng chưa có tin nhưng `workspace` có `room` khác** | Điều kiện `VISIBLE` luôn lọc từ `listings` nên không bao giờ hiển thị nhầm phòng chưa đăng tin |
| **Định dạng số trên field range** | Bắt buộc dùng `formatThousands: true` cho khoảng giá và `allowDecimal: true` cho khoảng diện tích (đã có sẵn trong `AppFilterSection`) |

---

## 9. Checklist cuối mỗi cụm

### Tiến độ theo cụm

| Cụm | Nội dung | Trạng thái |
|---|---|---|
| Cụm 1 | Backend API & Index DB | ✅ Hoàn thành |
| Cụm 2 | Mobile Data, `HomeFeedView` (2 kiểu thẻ) & gắn 3 màn hình | ✅ Hoàn thành |
| Cụm 3 | Header khu vực, Tìm kiếm, Lọc nhanh, Sắp xếp & Bộ lọc nâng cao | ✅ Hoàn thành |
| Cụm 4 | Màn chi tiết, Gọi/Zalo, i18n & Tests | ✅ Hoàn thành |

**Checklist Cụm 1 (đã đạt):**
- [x] Đúng phạm vi của cụm, không làm trước việc của cụm sau.
- [x] Backend: `npm run typecheck` pass; có migration nếu đổi schema; truy vấn dùng `createQueryBuilder`; response chuẩn `CustomResponse.success`.
- [x] Không làm lộ `userId`, email, `room.code`, `createdBy` / `updatedBy` trên `FeedListingItemDto`.
- [x] Đã test theo các mục kiểm chứng của cụm.
- [ ] Mobile: `flutter analyze` và `flutter test` pass (áp dụng từ Cụm 2).
- [ ] Đủ `vi.json` và `en.json` cho mọi chuỗi mới (Cụm 1 không thêm chuỗi mới, tái sử dụng key sẵn có).

**Checklist Cụm 2 (đã đạt):**
- [x] Đúng phạm vi của cụm, không làm trước việc của cụm sau (chưa làm header khu vực/tìm kiếm/lọc nâng cao của Cụm 3).
- [x] Mobile: `flutter analyze` không phát sinh lỗi/cảnh báo mới; `flutter test` pass; tái sử dụng Design System (`DefaultColors`, `FontSizes`, `AppBadge`, `AppEmptyState`, `AppButton`).
- [x] Đủ key i18n mới sử dụng trong cụm ở cả `vi.json` và `en.json`.
- [x] Không làm lộ `userId`, email, `room.code`, `createdBy` / `updatedBy` trên `FeedListingItemDto` (model mobile chỉ đọc field công khai).
- [x] Kiểm chứng: toggle Dọc/Ngang + persist `home_listing_view_mode`, empty/error/retry, pull-to-refresh, pagination không trùng item.

**Checklist Cụm 3 (đã đạt):**
- [x] Đúng phạm vi của cụm, không làm trước việc của cụm sau (chưa làm màn chi tiết/gọi Zalo của Cụm 4).
- [x] Mobile: `flutter analyze` không phát sinh lỗi/cảnh báo mới; `flutter test` pass; tái sử dụng Design System (`AppFilterDrawer`, `AppFilterSection`, `AppTextField`, `AppPopupMenu`, `ChoiceChip` đồng bộ style, `NotificationBadge`).
- [x] Đủ key i18n mới ở cả `vi.json` và `en.json`.
- [x] Field khoảng giá dùng `formatThousands: true`; khoảng diện tích dùng `allowDecimal: true`; query gửi đúng số đã parse.
- [x] Kiểm chứng: search debounce 400ms, tổ hợp location + chip + drawer filter + sort + xoá bộ lọc + pagination không trùng item/lệch response.

**Checklist Cụm 4 (đã đạt):**
- [x] Đúng phạm vi của cụm, cấu hình đủ AndroidManifest & Info.plist cho `url_launcher`.
- [x] Mobile: `flutter analyze` không phát sinh lỗi/cảnh báo mới; `flutter test` pass toàn bộ 338 test; tái sử dụng `ListingDetailView`, `AppEmptyState`, `AppButton`, `AppNotification`, `DefaultColors`, `FontSizes`.
- [x] i18n: đủ toàn bộ key Trang chủ trong cả `vi.json` và `en.json`.
- [x] Gọi/Zalo: mở đúng `tel:` và `https://zalo.me/...` (external app), lỗi mở ứng dụng hiển thị `AppNotification.showError`.
- [x] Test mới cho `HomeListingCard`, `HomeFeedView`, `HomeListingDetailScreen`; backend `npm run typecheck` pass.

**Checklist mẫu cho các cụm tiếp theo:**
- [ ] Đúng phạm vi của cụm, không làm trước việc của cụm sau.
- [ ] Backend: `npm run typecheck` pass; có migration nếu đổi schema; truy vấn dùng `createQueryBuilder`; response chuẩn `CustomResponse.success`.
- [ ] Mobile: `flutter analyze` và `flutter test` pass; tái sử dụng Design System (`DefaultColors`, `FontSizes`, `AppBadge`, `AppEmptyState`, `AppFilterDrawer`, `NotificationBadge`, `ListingDetailView`).
- [ ] Đủ `vi.json` và `en.json` cho mọi chuỗi mới.
- [ ] Không làm lộ `userId`, email, `room.code`, `createdBy` / `updatedBy` trên `FeedListingItemDto`.
- [ ] Đã test tay theo các mục kiểm chứng của cụm.
