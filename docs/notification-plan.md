# Kế hoạch triển khai: Thông báo (Notification Center + Push)

> Phạm vi: khung thông báo dùng chung cho mọi module. Mỗi sự kiện nghiệp vụ tạo một thông báo, lưu vào trung tâm thông báo trong app, cập nhật badge realtime, và bắn thông báo hệ thống (push) khi app đang mở, chạy nền hoặc đã đóng.
>
> Trạng thái: **Cụm 1–4 đã code xong (chờ test end-to-end trên máy Android + chạy migration nếu chưa chạy). Cụm 5 (iOS) chờ Apple Developer account.**
>
> 👉 **Làm việc theo mục 7**: 5 cụm, mỗi cụm chạy và kiểm tra được ngay. Cụm 1–3 không cần Firebase. Mục 1–6 là đặc tả để tra cứu.

---

## Mục lục

1. [Mục tiêu & phạm vi](#1-mục-tiêu--phạm-vi)
2. [Quyết định đã chốt](#2-quyết-định-đã-chốt)
3. [Kiến trúc tổng thể](#3-kiến-trúc-tổng-thể)
4. [Mô hình dữ liệu](#4-mô-hình-dữ-liệu)
5. [Đặc tả Backend](#5-đặc-tả-backend)
6. [Đặc tả Mobile](#6-đặc-tả-mobile)
7. [**Lộ trình triển khai theo cụm**](#7-lộ-trình-triển-khai-theo-cụm)
8. [Hướng dẫn: thêm thông báo cho một module](#8-hướng-dẫn-thêm-thông-báo-cho-một-module)
9. [Rủi ro & lưu ý](#9-rủi-ro--lưu-ý)
10. [Checklist cuối mỗi cụm](#10-checklist-cuối-mỗi-cụm)

---

## 1. Mục tiêu & phạm vi

### 1.1 Làm gì

- Một **notification engine** ở backend. Module nghiệp vụ chỉ cần gọi `notificationService.notify(...)` sau khi commit.
- **Trung tâm thông báo** trong app: đặt trong Menu, hiện thông báo của **mọi workspace**, mỗi dòng ghi rõ thuộc workspace nào. Có đánh dấu đã đọc và đọc tất cả.
- **Badge số chưa đọc** trên icon tab Menu và trên dòng "Thông báo" trong Menu, cập nhật realtime.
- **Push qua FCM** ở cả 3 trạng thái: app đóng, chạy nền, đang mở. Bấm vào thông báo thì mở đúng màn hình.
- Tự xoá thông báo cũ hơn **90 ngày**.

### 1.2 Không làm ở đợt này

| Không làm | Ghi chú |
|---|---|
| Cài đặt bật/tắt từng loại thông báo | Để sau. Catalog (mục 5.1) đã đủ chỗ để thêm |
| Thông báo broadcast cho toàn bộ user (thông báo hệ thống chung) | Thiết kế hiện tại tạo 1 dòng cho mỗi người nhận. Broadcast cần bảng riêng |
| Gửi email / SMS song song | Không thuộc phạm vi |
| Outbox pattern bảo đảm không mất thông báo | Xem rủi ro R2 (mục 9) |
| Xoá từng thông báo | Chỉ có đọc / đọc tất cả. Dữ liệu tự dọn sau 90 ngày |

---

## 2. Quyết định đã chốt

| # | Quyết định | Lý do |
|---|---|---|
| D1 | Push dùng **FCM** (Android trực tiếp, iOS qua APNs) | Socket không sống khi app đã đóng |
| D2 | **Socket chỉ để đồng bộ badge và danh sách**, không hiện popup. Popup chỉ đến từ FCM | Tránh hiện trùng 2 lần |
| D3 | FCM token lưu trong `refresh_tokens` (cột `fcmToken`, `locale`) | Một dòng là một phiên thiết bị. Logout / reset mật khẩu / token reuse đã revoke phiên thì tự ngừng nhận push |
| D4 | Bảng `notifications`: **mỗi người nhận một dòng**, lưu `params`, **dịch lúc đọc** | Đổi ngôn ngữ thì thông báo cũ đổi theo. Mobile không cần key dịch cho từng loại |
| D5 | Catalog loại thông báo khai báo tập trung, type sinh từ catalog | Giống `PERMISSION_CATALOG`, thêm loại mới chỉ cần 1 dòng |
| D6 | Engine chạy nền qua BullMQ, 2 job `create` → `push`, chống trùng bằng `eventId` | API trả về ngay. Retry không tạo dòng trùng |
| D7 | Thông tin workspace trên mỗi dòng **join trực tiếp** (tên, mã, icon, màu), lấy cả workspace đã xoá mềm | Workspace đổi tên thì hiện tên mới. Workspace đã xoá vẫn nhận ra được |
| D8 | Vị trí: dòng "Thông báo" ở đầu Menu + badge trên icon tab Menu | Bottom bar chủ trọ đã đủ 5 mục |
| D9 | Danh sách hiện **mọi workspace**. Bấm vào thông báo của workspace khác thì tự chuyển workspace | Push đến bất kể đang chọn workspace nào |
| D10 | Không gửi thông báo cho chính người thao tác (mặc định) | Người thao tác đã biết việc mình vừa làm |
| D11 | Phân trang theo `page` / `limit` | Tái dùng `QueryHelper.paginate` (BE) và `RealtimeListSync<T>` (mobile) |
| D12 | Bundle id chính thức: **`vn.roomee.app`** (Android + iOS) | Firebase và APNs gắn với bundle id |
| D13 | **Android trước**, iOS làm khi có Apple Developer account | Chưa có tài khoản Apple |
| D14 | Giữ thông báo **90 ngày** | Đã chốt |
| D15 | Mobile gặp `type` lạ (app cũ, backend có loại mới) thì mở màn danh sách thông báo | Backend thêm loại mới không làm hỏng app đang chạy |

---

## 3. Kiến trúc tổng thể

```text
Service nghiệp vụ (sau commit DB)
  └─> NotificationService.notify({ type, to, workspaceId?, entityId?, params })
        │  sinh eventId, lấy actorId từ RequestContext, bắt lỗi enqueue (không làm hỏng request)
        └─> NotificationQueue  job "create" (jobId = eventId)
              └─> NotificationWorker.create
                    1. Tìm người nhận: to + permission trong catalog, bỏ actor
                    2. INSERT ... ON CONFLICT (eventId, userId) DO NOTHING
                    3. Đếm số chưa đọc của từng người nhận
                    4. Socket: emit tới user:{id}
                         { entity: "notification", action: "created", id, data: { unreadCount } }
                    5. Enqueue job "push" (jobId = push:{eventId})
              └─> NotificationWorker.push
                    1. Nếu chưa cấu hình Firebase thì bỏ qua (no-op)
                    2. Lấy fcmToken + locale của các phiên còn hiệu lực
                    3. Dịch title/body theo locale từng thiết bị bằng t(key, params, locale)
                    4. firebase-admin sendEachForMulticast
                    5. Token báo không còn hợp lệ thì set fcmToken = NULL

Mobile
  ├─ Socket "notification"   → NotificationBadgeCubit, NotificationBloc (làm mới, không popup)
  ├─ FCM khi app đang mở     → flutter_local_notifications hiện popup + refresh badge
  ├─ FCM khi app chạy nền / đã đóng → OS tự hiện
  └─ Bấm thông báo (3 nguồn) → NotificationNavigator.open()
```

---

## 4. Mô hình dữ liệu

### 4.1 Bảng mới `notifications`

| Cột | Kiểu | Ghi chú |
|---|---|---|
| `id` | uuid, PK | |
| `eventId` | uuid | Mã của một lần gọi `notify()`. Dùng chung cho mọi người nhận của cùng sự kiện |
| `userId` | uuid | Người nhận. FK `users` `ON DELETE CASCADE` |
| `type` | varchar(64) | Key trong `NOTIFICATION_CATALOG` |
| `workspaceId` | uuid, nullable | FK `workspaces` `ON DELETE CASCADE` (workspace xoá mềm thì dòng vẫn còn) |
| `entityId` | varchar(64), nullable | Đối tượng cần mở khi bấm |
| `params` | jsonb, default `'{}'` | Tham số dịch, ví dụ `{ "roleName": "Quản lý" }` |
| `readAt` | timestamptz, nullable | `NULL` = chưa đọc |
| `createdAt`, `updatedAt`, `createdBy`, `updatedBy` | `AuditableTrait` | `createdBy` = actor. Worker không có `RequestContext` nên phải gán tường minh |

Index:

- `UNIQUE (eventId, userId)`: retry job không tạo dòng trùng.
- `(userId, createdAt DESC)`: danh sách.
- `(userId) WHERE "readAt" IS NULL` (partial): đếm số chưa đọc.
- `(createdAt)`: cron dọn dữ liệu 90 ngày.

### 4.2 Bổ sung cho `refresh_tokens`

| Cột | Kiểu | Ghi chú |
|---|---|---|
| `fcmToken` | varchar(255), nullable, index | Token FCM của thiết bị ứng với phiên này |
| `locale` | varchar(5), nullable | `vi` / `en`, dùng để dịch nội dung push |

Phiên **còn hiệu lực để nhận push**: `isRevoked = false AND expiresAt > NOW() AND fcmToken IS NOT NULL`.

### 4.3 Migration

Một migration duy nhất ở cụm 1: `npm run migration:generate -- src/migrations/AddNotifications`. Review kỹ index partial và unique trước khi chạy.

---

## 5. Đặc tả Backend

### 5.1 Catalog: `src/config/notificationCatalog.ts`

```typescript
import { PermissionKey } from "../utils/permission.js";

interface NotificationDefinition {
  /** Gửi theo workspace thì chỉ người có quyền này mới nhận. null = ai truy cập được workspace cũng nhận. */
  permission: PermissionKey | null;
}

export const NOTIFICATION_CATALOG = {
  "roleAssignment.assigned": { permission: null },
  "staff.created": { permission: "staff.view" },
} as const satisfies Record<string, NotificationDefinition>;

export type NotificationType = keyof typeof NOTIFICATION_CATALOG;
```

Nội dung chữ nằm trong `src/locales/vi.json` và `en.json`, theo quy ước key:

```json
{
  "notificationTypes": {
    "roleAssignment": {
      "assigned": {
        "title": "Bạn được gán vai trò mới",
        "body": "Bạn được gán vai trò {roleName} tại {workspaceName}"
      }
    }
  }
}
```

Key = `notificationTypes.<type>.title` / `.body`. Type có dấu chấm nên tự thành key lồng nhau. Thông báo lỗi của module dùng nhóm riêng `notification.*` để không lẫn.

### 5.2 `NotificationService` (`src/modules/notification/notificationService.ts`)

```typescript
export type NotificationRecipients =
  | { users: string[] }        // gửi đích danh
  | { workspace: string; except?: string[] }; // chủ trọ + nhân sự của workspace, lọc theo permission trong catalog

export interface NotifyInput {
  type: NotificationType;
  to: NotificationRecipients;
  workspaceId?: string;
  entityId?: string;
  params?: Record<string, string | number>;
  /** Mặc định false: không gửi cho chính người thao tác. */
  includeActor?: boolean;
}

public async notify(input: NotifyInput): Promise<void>
```

- Sinh `eventId = randomUUID()`, lấy `actorId = RequestContext.getUserId()`, rồi `notificationQueue.addCreateJob(...)`.
- **Bắt và log lỗi, không throw.** `notify()` được gọi sau commit; nếu throw thì request trả 500 dù nghiệp vụ đã thành công.
- Ngoài `notify()`, service còn có các hàm cho API ở mục 5.4: `list`, `getById`, `unreadCount`, `markRead`, `markAllRead`, `registerDeviceToken`.

### 5.3 Tìm người nhận khi `to = { workspace }`

1. Ứng viên = chủ workspace (`workspaces.userId`) + `userId` của nhân sự thuộc workspace. Thêm method `findUserIdsByWorkspace(workspaceId)` vào `WorkspaceStaffRepository` (dùng `createQueryBuilder`).
2. Với mỗi ứng viên: `permissionService.getWorkspacePermissions(userId, workspaceId)`. Kết quả `null` (không truy cập được) thì loại. Nếu catalog có `permission` mà user không có thì loại. Hàm này đọc qua cache `perm:{userId}` nên đủ nhanh ở quy mô một khu trọ.
3. Bỏ những người trong `except` (ví dụ chính nhân sự vừa được thêm), rồi bỏ actor, trừ khi `includeActor = true`.

### 5.4 API (`/api/v1/notifications`, tất cả qua `authMiddleware`)

| Method | Endpoint | Body / Query | Response `data` |
|---|---|---|---|
| GET | `/` | `page`, `limit` (`baseQuerySchema`) | `PaginationResult<NotificationItem>` |
| GET | `/unread-count` | | `{ count }` |
| GET | `/:id` | | `NotificationItem` (cho `RealtimeListSync.fetchById`) |
| PATCH | `/:id/read` | | `{ unreadCount }` |
| PATCH | `/read-all` | | `{ unreadCount: 0 }` |
| PUT | `/device-token` | `{ fcmToken }` | `null` |

Đăng ký route tĩnh (`/unread-count`, `/read-all`, `/device-token`) **trước** `/:id`.

```typescript
interface NotificationItem {
  id: string;
  type: string;
  title: string;      // đã dịch theo Accept-Language
  body: string;
  entityId: string | null;
  workspace: { id: string; name: string; code: string; icon: string | null; color: string | null; isDeleted: boolean } | null;
  isRead: boolean;
  createdAt: string;
}
```

- Chỉ đọc / sửa thông báo có `userId = req.user.sub`. Thông báo của người khác trả `404`, không trả `403`, để không lộ là id đó có tồn tại.
- Danh sách sắp theo `createdAt DESC`, `leftJoin` workspace kèm `.withDeleted()`.
- `markRead` / `markAllRead` emit socket `notification` (`updated` / `bulk_changed`) kèm `data: { unreadCount }` tới `user:{id}`. Thiết bị khác của cùng user sẽ cập nhật badge. Thiết bị đang thao tác đã được loại qua `X-Socket-Id`.
- `PUT /device-token`: lấy `sid` từ access token, `locale` từ `req.locale`. Trong một transaction:
  1. `UPDATE refresh_tokens SET "fcmToken" = NULL WHERE "fcmToken" = :token AND id <> :sid`. Một máy chỉ thuộc một phiên; chặn trường hợp người dùng sau nhận push của người dùng trước.
  2. `UPDATE refresh_tokens SET "fcmToken" = :token, locale = :locale WHERE id = :sid`.

### 5.5 Queue & Worker (`src/queues/notification/`)

- `notificationQueue.ts`: `NotificationQueue extends BaseQueue`, gồm 2 job:
  - `create`: payload `{ eventId, type, to, workspaceId, entityId, params, actorId, includeActor }`, `jobId = eventId`.
  - `push`: payload `{ eventId }`, `jobId = push:{eventId}`. BullMQ tự bỏ job trùng `jobId`.
- `notificationWorker.ts`: `NotificationWorker extends BaseWorker`, xử lý theo luồng ở mục 3.
  - Job `push` **không throw khi chỉ một số token lỗi**. Kết quả từng token đọc từ `sendEachForMulticast`. Token có mã `messaging/registration-token-not-registered` hoặc `messaging/invalid-registration-token` thì set `NULL`. Chỉ throw khi cả lời gọi Firebase lỗi (mạng, auth) để BullMQ retry.
- Đăng ký trong `src/queues/index.ts` (`startQueueWorkers`, `stopQueueWorkers`, `closeAllQueues`). Worker là `@singleton()` để `stopQueueWorkers()` dừng đúng instance đã start.

### 5.6 Gửi FCM (`src/services/pushService.ts`)

- Cài `firebase-admin`. Khởi tạo lazy từ `FIREBASE_SERVICE_ACCOUNT_BASE64`. **Biến này trống thì `isEnabled() = false`**, job push bỏ qua và log một lần.
- Payload gửi:

```typescript
{
  tokens,
  notification: { title, body },
  data: { notificationId, type, workspaceId: workspaceId ?? "", entityId: entityId ?? "" },
  android: { priority: "high", notification: { channelId: "roomee_default" } },
  apns: { payload: { aps: { sound: "default", badge: unreadCount } } },
}
```

- Mỗi người nhận có `notificationId` và `unreadCount` riêng, nên gửi theo nhóm token của từng user. Một user có nhiều locale thì chia nhóm theo locale.
- **Không đưa dữ liệu nhạy cảm vào `title` / `body`**, vì chúng hiện trên màn hình khóa.

### 5.7 Realtime

- Thêm `NOTIFICATION: "notification"` vào `RealtimeEntity` (`src/realtime/realtimeTypes.ts`).
- Envelope có `data: { unreadCount }`. Đây là ngoại lệ "bộ đếm" đã thống nhất ở mục 3.11 `roomee.md`.
- Event `created` được emit **riêng cho từng người nhận** với `id` là id dòng của người đó.

### 5.8 Cron dọn dữ liệu

- `src/cron/cleanOldNotificationsCron.ts`, cùng pattern với `cleanExpiredRedisCron.ts`: `noOverlap: true`, biểu thức đọc từ `CLEAN_NOTIFICATIONS_CRON` (mặc định `"30 0 * * *"`).
- Xoá `createdAt < NOW() - NOTIFICATION_RETENTION_DAYS` (hằng số `90` trong `src/utils/constanst.ts`), xoá theo lô 5.000 dòng mỗi lần để không khoá bảng lâu.
- Đăng ký trong `src/cron/index.ts`.

### 5.9 Biến môi trường (bổ sung vào `_backend/.env.example`)

```bash
FIREBASE_SERVICE_ACCOUNT_BASE64=   # base64 của file service account JSON; để trống = tắt push
CLEAN_NOTIFICATIONS_CRON="30 0 * * *"
```

---

## 6. Đặc tả Mobile

### 6.1 Cấu trúc file

```text
lib/
  core/
    models/notification_model.dart            # NotificationModel + NotificationWorkspaceModel, export qua models.dart
    push/push_service.dart                    # IPushService + PushService (cụm 4)
    realtime/realtime_event.dart              # + RealtimeEntity.notification
  features/notification/
    data/notification_remote_datasource.dart
    data/notification_repository.dart
    presentation/bloc/notification_bloc.dart          # + _event, _state; dùng RealtimeListSync<NotificationModel>
    presentation/bloc/notification_badge_cubit.dart   # global, state = int unreadCount
    presentation/screens/notification_list_screen.dart
    presentation/widgets/notification_tile.dart
    notification_navigator.dart               # map type → điều hướng + open()
```

### 6.2 `NotificationBadgeCubit` (global)

- Tạo ở `main.dart`, nhận `realtimeClient` giống `PermissionCubit`.
- `load()` khi `Authenticated`, `clear()` khi `Unauthenticated`, `refresh()` khi app resume.
- Nghe socket `entity == notification`: nếu có `data.unreadCount` thì emit thẳng, không gọi API. Nghe `onResync` để gọi lại API.
- Widget đọc cubit qua `notificationBadgeCubitOf(context)` (không có provider thì trả `null`), nên **widget test không bắt buộc cung cấp cubit này**: thiếu thì `NotificationBadge` chỉ hiện icon gốc.

### 6.3 Badge và lối vào

- **Tab Menu:** index 4 ở `LandlordScreen`, index 3 ở `TenantScreen`. Bọc `icon` / `activeIcon` bằng `Badge(isLabelVisible: count > 0, label: Text(count > 99 ? '99+' : '$count'))` trong `BlocBuilder<NotificationBadgeCubit, int>`.
- **Menu:** thêm group đầu tiên, gồm một `_MenuTile` "Thông báo" (icon `Icons.notifications_none_rounded`). Thêm vào `_MenuTile` tham số tùy chọn `badgeCount` để hiện số ở phía phải.
- Route mới: `AppRoutes.notifications = '/notifications'` → `NotificationListScreen`.

### 6.4 Màn danh sách

- AppBar: tiêu đề "Thông báo" + nút "Đọc tất cả" (ẩn khi `count == 0`).
- Mỗi dòng (`NotificationTile`):
  - Trái: `AppAvatar` lấy `iconKey` + màu của workspace. Thông báo không có workspace thì dùng icon chuông.
  - Giữa: `title` (đậm nếu chưa đọc), `body` (tối đa 2 dòng), dòng phụ gồm **`AppBadge` mã workspace + tên workspace** và thời gian (`FunctionHelper.formatDateTime`, giờ địa phương).
  - Chưa đọc: nền nhạt `DefaultColors.primary` + chấm tròn bên phải.
  - Workspace đã xoá: vẫn hiện tên, mờ đi.
- Phân trang vô hạn và kéo để làm mới. Danh sách trống dùng chuỗi `notificationEmpty`.
- `RealtimeListSync`: `entity = RealtimeEntity.notification`, **không truyền `shouldHandle` theo workspace**, vì danh sách gồm mọi workspace.

### 6.5 `NotificationNavigator.open(context, NotificationModel)` khi bấm thông báo

Màn danh sách gửi `NotificationMarkReadEvent` (cập nhật lạc quan cả bloc lẫn badge) rồi gọi `open()`:

1. Tra `notificationRoutes[type]`. **Không có target thì dừng**: bấm chỉ để đánh dấu đã đọc.
2. Nếu thông báo có workspace:
   - Workspace đã xoá, hoặc `PermissionCubit` không còn workspace này: `AppNotification.showWarning(t('notificationWorkspaceNoAccess'))` rồi dừng.
   - Khác workspace đang chọn: `ActiveWorkspaceCubit.state.findById(id)` rồi `selectWorkspace(model)`.
3. `context.push(target.location, extra: target.extra)`. Route cần quyền truyền `extra: {'workspaceId': ...}` để `permissionRedirect` kiểm tra như các màn khác.

Builder là hàm `async`, được tải dữ liệu trước khi mở (trong lúc tải có `LoadingScreen`, lỗi API thì `AppNotification.showError`). Thứ tự trong `open()`: kiểm tra quyền vào workspace → tải target → chuyển workspace → `push`.

```dart
final Map<String, Future<NotificationTarget?> Function(NotificationModel n)>
notificationRoutes = {
  'staff.created': (n) async {
    final staff = await StaffRepository().getStaffById(workspaceId, staffId);
    return NotificationTarget(
      AppRoutes.staffDetail,
      extra: {'workspaceId': workspaceId, 'staff': staff},
    );
  },
};
```

> `roleAssignment.assigned` **chưa có route**. Màn hợp lý nhất là tab "Quản lý trọ" của `LandlordScreen`, nhưng tab đang chọn là state nội bộ (`_selectedIndex`, chỉ đọc `initialTabIndex` ở `initState`). `go(AppRoutes.landlord, extra: 2)` sẽ dùng lại State cũ nên không đổi được tab. Muốn hỗ trợ thì phải bổ sung cơ chế yêu cầu đổi tab cho `LandlordScreen`.
>
> D15 (gặp type lạ thì mở màn danh sách) chỉ áp dụng cho bấm push ở cụm 4. Bấm trong danh sách thì đã ở đúng màn rồi.

### 6.6 `PushService` (cụm 4)

- Interface `IPushService`, truyền vào `MyApp` dưới dạng **optional**. Widget test không truyền nên không cần Firebase.
- `main()`: `await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)`, sau đó `pushService.init()`.
- `init()`:
  - Khởi tạo `flutter_local_notifications` với channel `roomee_default` (`Importance.high`) và icon `@drawable/ic_notification`.
  - `FirebaseMessaging.onMessage` (app đang mở): hiện local notification với payload là `data`, đồng thời `badgeCubit.refresh()`.
  - `FirebaseMessaging.onMessageOpenedApp` (từ nền): chuyển cho navigator.
  - `getInitialMessage()` (từ trạng thái đóng): lưu `pendingOpen`.
  - Bấm local notification (`onDidReceiveNotificationResponse`): chuyển cho navigator.
  - iOS: `setForegroundNotificationPresentationOptions(alert: false, badge: true, sound: false)`. Popup do local notification hiện để đồng nhất với Android.
- `register()` khi `Authenticated`: `requestPermission()` → `getToken()` → `PUT /notifications/device-token`, đồng thời nghe `onTokenRefresh`.
- `unregister()` khi `Unauthenticated`: `deleteToken()`, huỷ subscription.
- **Đổi ngôn ngữ** (`LocaleCubit` đổi): gọi lại `PUT /device-token` để push đổi ngôn ngữ theo.
- **Pending open:** `MyApp` nghe `PermissionCubit`. Lần đầu `isLoaded` thì `pushService.consumePending()` → `NotificationNavigator.open(...)`. Lúc đó auth, workspace và quyền đều đã sẵn sàng.

### 6.7 i18n Mobile (thêm vào `vi.json` / `en.json`)

`notificationTitle`, `menuNotifications`, `menuNotificationsSubtitle`, `notificationMarkAllRead`, `notificationEmpty`, `notificationWorkspaceNoAccess`, `notificationWorkspaceDeleted`, `notificationChannelName`.

Mobile **không** cần key cho từng loại thông báo, vì backend trả chuỗi đã dịch.

---

## 7. Lộ trình triển khai theo cụm

### Cụm 1: Backend engine + API + sự kiện pilot (chưa cần Firebase)

| Bước | Việc | Verify |
|---|---|---|
| 1.1 | Entity `Notification`, thêm cột vào `RefreshToken`, migration | `migration:run` chạy được. Bảng có đủ index |
| 1.2 | `notificationCatalog.ts`, key i18n `notificationTypes.*`, `RealtimeEntity.NOTIFICATION` | `npm run typecheck` |
| 1.3 | `NotificationRepository` (list, getById, countUnread theo nhiều user, markRead, markAllRead), `WorkspaceStaffRepository.findUserIdsByWorkspace` | typecheck |
| 1.4 | `NotificationQueue` + `NotificationWorker` (job `create`; job `push` thêm ở cụm 4), đăng ký vào `queues/index.ts` | Server khởi động, log có worker |
| 1.5 | `NotificationService.notify()` + module API (Controller, Routes, Schema) | Postman: đủ 6 endpoint |
| 1.6 | **Pilot:** gọi `notify({ type: "roleAssignment.assigned", to: { users: [saved.userId] }, ... })` trong `createRoleAssignment` (`roleAssignmentService.ts`), sau `notifyPermissionChanged` | Chủ trọ gán vai trò tạm → `GET /notifications` của nhân sự có 1 dòng, `unread-count = 1`, chủ trọ không nhận |
| 1.7 | Retry an toàn | Cho job `create` throw sau bước INSERT, để BullMQ retry → vẫn chỉ có 1 dòng |

### Cụm 2: Mobile trung tâm thông báo + badge (chưa cần Firebase)

| Bước | Việc | Verify |
|---|---|---|
| 2.1 | `NotificationModel`, datasource, repository, `RealtimeEntity.notification` | `flutter analyze` |
| 2.2 | `NotificationBadgeCubit` global, nối vào `main.dart` (load / clear / resume) | Đăng nhập nhân sự → badge đúng số |
| 2.3 | Badge tab Menu (Landlord + Tenant), dòng "Thông báo" trong Menu | Thấy số trên tab và trên dòng |
| 2.4 | `NotificationListScreen` + `NotificationBloc` (RealtimeListSync), route `/notifications` | Danh sách có chip workspace, phân trang, kéo để làm mới |
| 2.5 | Đọc / đọc tất cả, `NotificationNavigator.open()` | Bấm vào thì badge giảm, chuyển workspace nếu khác, mở đúng màn |
| 2.6 | Realtime | 2 máy: máy A gán vai trò → badge máy B (nhân sự) tăng ngay. Máy B đọc trên thiết bị 1 → thiết bị 2 cùng tài khoản giảm badge |
| 2.7 | i18n + widget test | `flutter test` pass (đã cung cấp `NotificationBadgeCubit` trong test) |

### Cụm 3: Gửi theo workspace + sự kiện thứ 2 + cron 90 ngày

| Bước | Việc | Verify |
|---|---|---|
| 3.1 | Tìm người nhận cho `{ workspace }` (mục 5.3) | Unit check thủ công: chủ trọ + nhân sự có `staff.view`, bỏ actor |
| 3.2 | Sự kiện `staff.created` trong `createStaff` (`staffService.ts`), sau commit | Quản lý A thêm nhân sự → chủ trọ và nhân sự khác có `staff.view` nhận; người không có quyền không nhận |
| 3.3 | `cleanOldNotificationsCron.ts` + hằng số `NOTIFICATION_RETENTION_DAYS` | Sửa tạm `createdAt` của một dòng về 91 ngày trước, chạy cron → dòng bị xoá |

### Cụm 4: Bundle id + Firebase Android + Push

**Chuẩn bị (anh tự làm, cần tài khoản Google):**

1. Tạo project trên Firebase Console (ví dụ `roomee`). Có thể tắt Google Analytics.
2. `dart pub global activate flutterfire_cli`, `firebase login` (cần Firebase CLI), rồi tại root: `flutterfire configure --project=<id> --platforms=android`. Lệnh sinh `lib/firebase_options.dart` + `android/app/google-services.json`. Hai file này không phải secret, commit được.
3. Project settings → Service accounts → *Generate new private key* → `base64 -i key.json | pbcopy` → dán vào `FIREBASE_SERVICE_ACCOUNT_BASE64` trong `_backend/.env`. **Không commit file JSON.**

| Bước | Việc | Verify |
|---|---|---|
| 4.1 | Đổi `applicationId` + `namespace` thành `vn.roomee.app` (`android/app/build.gradle.kts`), chuyển `MainActivity.kt` sang `kotlin/vn/roomee/app/` và sửa dòng `package` | `flutter run` Android chạy bình thường |
| 4.2 | Làm bước chuẩn bị 2. Thêm `firebase_core`, `firebase_messaging`, `flutter_local_notifications` | `flutter pub get`, build được |
| 4.3 | Android native: quyền `POST_NOTIFICATIONS`, meta-data `default_notification_channel_id = roomee_default`, icon `ic_notification` (trắng đơn sắc), bật `isCoreLibraryDesugaringEnabled` + `desugar_jdk_libs` (bắt buộc với `flutter_local_notifications`) | Build release được |
| 4.4 | `PushService` (mục 6.6), nối vào `main.dart` | Đăng nhập → `refresh_tokens.fcmToken` có giá trị, `locale` đúng |
| 4.5 | Backend `pushService.ts` + bật job `push` | Firebase Console → *Send test message* tới token → nhận được |
| 4.6 | End-to-end ở 3 trạng thái | Gán vai trò khi app nhân sự: **đang mở** (popup + badge), **chạy nền**, **đã vuốt tắt** → đều hiện. Bấm vào mở đúng màn |
| 4.7 | Thu hồi | Logout → không nhận push nữa. Đăng nhập tài khoản khác trên cùng máy → chỉ tài khoản mới nhận. Đổi ngôn ngữ → push đổi ngôn ngữ |

### Cụm 5: iOS (khi đã có Apple Developer Program, 99 USD/năm)

| Bước | Việc | Verify |
|---|---|---|
| 5.1 | Đổi `PRODUCT_BUNDLE_IDENTIFIER` thành `vn.roomee.app` (RunnerTests: `vn.roomee.app.RunnerTests`) trong Xcode | Chạy được trên iPhone thật |
| 5.2 | Tạo App ID có Push Notifications, tạo **APNs Auth Key (.p8)**, upload lên Firebase (Project settings → Cloud Messaging) | |
| 5.3 | `flutterfire configure --platforms=android,ios` → `GoogleService-Info.plist`. Xcode: capability *Push Notifications* + *Background Modes › Remote notifications* | Build được |
| 5.4 | `AppDelegate.swift`: gán `UNUserNotificationCenter.current().delegate` theo hướng dẫn `flutter_local_notifications` | |
| 5.5 | Lặp lại verify 4.6–4.7 trên iPhone thật (simulator không nhận push từ APNs) | Badge trên icon app đúng `unreadCount` |

---

## 8. Hướng dẫn: thêm thông báo cho một module

Làm sau khi hoàn tất cụm 1–3. Mỗi loại thông báo mới chỉ cần:

| # | Việc | File |
|---|---|---|
| 1 | Thêm `"<module>.<event>": { permission: ... }` | `_backend/src/config/notificationCatalog.ts` |
| 2 | Thêm `notificationTypes.<module>.<event>.title/body` | `_backend/src/locales/vi.json`, `en.json` |
| 3 | Gọi `notify(...)` **sau commit**, cùng chỗ với `realtimeService.emit` | Service của module |
| 4 | (Tùy chọn) map type → route | `lib/features/notification/notification_navigator.dart` |

Ví dụ:

```typescript
await this.notificationService.notify({
  type: "room.contractExpiring",
  to: { workspace: workspaceId },          // hoặc { users: [tenantId] }
  workspaceId,
  entityId: room.id,
  params: { roomName: room.name, days: 7 },
});
```

Không cần migration, không cần sửa API, không cần key dịch phía mobile.

Quy tắc khi thêm:

- `params` chỉ chứa giá trị cần hiện lên. Không chứa email, số điện thoại hay ghi chú nội bộ (sẽ hiện trên màn hình khóa).
- Thông báo trong workspace phải có `workspaceId`, để mobile hiện chip và chuyển workspace khi bấm.
- Thao tác hàng loạt chỉ gọi `notify` **một lần** với nội dung tổng hợp (ví dụ "Đã thêm 12 phòng"), không gọi theo từng bản ghi.
- Sự kiện theo lịch (hợp đồng sắp hết hạn…) gọi `notify` từ cron. Không có request context nên `actorId = null`.

---

## 9. Rủi ro & lưu ý

| # | Rủi ro | Cách xử lý |
|---|---|---|
| R1 | Job `push` retry khi một số token đã gửi xong → trùng push | Chỉ throw khi cả lời gọi Firebase lỗi. Lỗi từng token thì log, không retry. Chấp nhận trùng trong trường hợp hiếm |
| R2 | Redis/BullMQ sập đúng lúc enqueue sau commit → mất thông báo | Chấp nhận ở giai đoạn này. Nếu cần chắc chắn tuyệt đối thì làm outbox pattern sau |
| R3 | Quyền thay đổi giữa lúc tạo và lúc bấm | Kiểm tra `PermissionCubit` khi bấm (mục 6.5 bước 2) |
| R4 | Một máy, nhiều tài khoản lần lượt đăng nhập | Bước 1 của `PUT /device-token` gỡ token khỏi phiên khác. Logout thì `deleteToken()` |
| R5 | Android 13+ / iOS người dùng từ chối quyền | Trung tâm thông báo và badge vẫn chạy qua socket. Không chặn luồng chính |
| R6 | Một số hãng Android (Xiaomi, Oppo…) chặn app chạy nền nên push khi app đã đóng tới chậm hoặc mất | Do hệ điều hành, không xử lý được ở code. Ghi chú khi test |
| R7 | Đổi bundle id → mất dữ liệu cài đặt cũ trên máy dev (Android xem là app khác) | Gỡ bản `com.example.roomee` cũ. Chưa phát hành nên không ảnh hưởng người dùng |
| R8 | Bảng `notifications` tăng nhanh khi gửi theo workspace | Index ở mục 4.1 + cron 90 ngày. Theo dõi lại khi có module tần suất cao (chat) |
| R9 | Widget test vỡ vì Firebase / thiếu provider | `IPushService` optional. Cung cấp `NotificationBadgeCubit` trong test |

---

## 10. Checklist cuối mỗi cụm

- [ ] Đúng phạm vi cụm, không thêm ngoài plan.
- [ ] Backend: `npm run typecheck` pass. Có migration nếu đổi schema.
- [ ] Query mới dùng `createQueryBuilder` (trừ tra cứu cực đơn giản).
- [ ] Response qua `CustomResponse`, lỗi qua `AppError`. Input validate bằng Zod.
- [ ] `notify` / `emit` đặt **sau commit**.
- [ ] i18n đủ `vi.json` + `en.json` cho cả backend lẫn mobile.
- [ ] Mobile: `flutter analyze` + `flutter test` pass. Dùng widget Design System (`AppAvatar`, `AppBadge`, `AppNotification`…).
- [ ] Bloc tạo theo route truyền `realtimeClient: realtimeClientOf(context)`. Huỷ subscription trong `close()`.
- [ ] Không commit service account Firebase hay `.env`.
- [ ] Cập nhật `roomee.md` (cấu trúc thư mục, package đã cài) khi xong cụm 4.
