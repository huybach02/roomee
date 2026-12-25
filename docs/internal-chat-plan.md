# Kế hoạch triển khai: Chat nội bộ chủ trọ và nhân sự

> Phạm vi: chủ trọ và nhân sự của một khu trọ (workspace) nhắn tin với nhau, trong **nhóm chung** của khu trọ hoặc **1-1**. Mở rộng module chat ở [chat-plan.md](chat-plan.md), dùng lại bảng `conversations` và `messages`.
>
> Trạng thái: **Đã làm đủ 6 cụm.**
>
> 👉 **Làm việc theo mục 8**: 6 cụm, mỗi cụm kiểm tra được ngay. Mục 1–7 là đặc tả để tra cứu.

---

## 1. Mục tiêu & phạm vi

### 1.1 Làm gì

- Mỗi khu trọ có một nhóm chung, gồm mọi người đang vào được khu trọ.
- Chat 1-1 giữa hai người cùng khu trọ: chủ trọ với nhân sự, nhân sự với nhân sự.
- Tab Nhắn tin có hai mục **Khách thuê | Nội bộ**. Mục Nội bộ liệt kê đủ nhân sự, kể cả người chưa từng nhắn.
- Văn bản, ảnh, emoji, trả lời, thu hồi, xoá phía mình, reaction, ghim tin: như chat với người thuê.
- Mention trong nhóm chung. Realtime, push, badge.

### 1.2 Không làm ở đợt này

| Không làm | Ghi chú |
|---|---|
| Nhóm tự tạo, thêm / bớt thành viên bằng tay | Thành viên nhóm chung tính theo quyền truy cập |
| Ghim cuộc trò chuyện | Danh sách xếp theo người, mục 3.3 |
| Tắt thông báo, gửi file, sửa tin | Để sau, như chat với người thuê |

**Phân biệt với ghi chú nội bộ 🔒:** ghi chú nằm trong cuộc trò chuyện với một người thuê (`visibility = internal`). Chat nội bộ là cuộc trò chuyện riêng, không có người thuê.

---

## 2. Quyết định đã chốt

| # | Quyết định | Lý do |
|---|---|---|
| N1 | Có cả nhóm chung và 1-1 | Phần ghi tin dùng chung |
| N2 | Tin 1-1 chỉ hai người trong cuộc đọc được. **Chủ trọ và admin không đọc được** tin giữa hai nhân sự | Riêng tư |
| N3 | Nhân sự mới thấy toàn bộ tin cũ trong nhóm chung | Tiện bàn giao, không cần lưu mốc tham gia |
| N4 | Người có vai trò tạm từ khu trọ khác được vào nhóm và danh sách khi vai trò còn hiệu lực | Khớp với cách tính quyền truy cập hiện có |
| N5 | Danh sách hiện đủ nhân sự, chia theo khu trọ, không phân trang | Bấm vào ai là nhắn được ngay. Số người mỗi khu trọ nhỏ |
| N6 | Thêm `conversations.type`, không tạo bộ bảng mới | Tin nhắn, ảnh, reaction, ghim, thu hồi, đã đọc dùng lại nguyên vẹn |
| N7 | `workspaceId` luôn bắt buộc, kể cả 1-1 | Quyền, realtime, mention đều dựa vào cột này. Hai người cùng làm ở 2 khu trọ thì có 2 cuộc 1-1 riêng |
| N8 | Không thêm quyền mới. Vào được khu trọ là dùng được, không cần `chat.view` / `chat.reply` | Hai quyền đó dành cho chat với người thuê |
| N9 | Không lưu thành viên nhóm, tính từ `PermissionService` lúc đọc | Nghỉ việc, tạm nghỉ, hết vai trò tạm là mất quyền ngay |
| N10 | Tin nội bộ lưu `visibility = all` | `internal` nghĩa là "giấu người thuê", kéo theo nhãn 🔒 và không push |
| N11 | Có "Đã xem" và "Đang nhập" như chat với người thuê (D25, D26 của [chat-plan.md](chat-plan.md)). Nhóm chung hiện tên người đã xem | Phần lõi dùng chung |

---

## 3. Luật nghiệp vụ

### 3.1 Ai làm được gì

"Vào được khu trọ" = `PermissionService.getWorkspacePermissions(userId, workspaceId)` khác `null`: chủ trọ, nhân sự thử việc hoặc đang làm, người có vai trò tạm còn hiệu lực.

| Hành động | Nhóm chung | 1-1 |
|---|---|---|
| Thấy, đọc tin, xoá phía mình, đánh dấu đã đọc | Vào được khu trọ | Là một trong hai người **và** còn vào được khu trọ |
| Gửi, thu hồi, reaction, ghim tin | Như trên | Như trên, **và** người kia có trạng thái `active` (mục 3.2) |
| Mention | Mọi người vào được khu trọ, trừ chính mình | Không có |

- Không đủ điều kiện đọc → `404 chat.notFound`, không lộ cuộc trò chuyện có tồn tại.
- Đọc được nhưng không gửi được → `409 chat.internalReadOnly`.
- Không có ngoại lệ cho `ADMIN`. Không dùng `requireWorkspaceAccess()` vì middleware này cho `ADMIN` đi qua.

### 3.2 Trạng thái của người trong danh sách

Xét từ trên xuống, dừng ở dòng khớp đầu tiên:

| `state` | Điều kiện | Hiển thị |
|---|---|---|
| `left` | Không còn là chủ trọ, nhân sự hay người có vai trò tạm của khu trọ | Chỉ hiện nếu cuộc 1-1 với mình đã có tin. Cuối danh sách, làm mờ, nhãn "Đã nghỉ" |
| `locked` | `users.isActive = false` | Làm mờ, nhãn "Đã khoá" |
| `on_leave` | `workspace_staffs.employeeStatus = on_leave` | Làm mờ, nhãn "Tạm nghỉ" |
| `active` | Còn lại | Bình thường, nhắn được |

Vai trò tạm: thêm nhãn "Tạm thời" (`isTemporary`), áp dụng cho người không có dòng `workspace_staffs` tại khu trọ và không phải chủ trọ.

### 3.3 Danh sách

- Khu trọ xếp theo tên. Có từ 2 khu trở lên thì mỗi khu là một mục expand (accordion) thu gọn mặc định; chỉ có một khu trọ thì bỏ header, giữ danh sách phẳng.
- Trong khu trọ: nhóm chung → người đã có tin (mới nhất trước) → người chưa có tin (theo tên) → người `left`.
- Không hiện chính mình. Chủ trọ có nhãn "Chủ trọ", nhân sự hiện tên vai trò chính nếu có.
- Khu trọ không có ai khác và nhóm chưa có tin thì ẩn.
- Mọi nhân sự đều thấy danh sách, kể cả khi không có `staff.view`. API **không trả** email, số điện thoại, ghi chú, ngày vào làm.

### 3.4 Chưa đọc và badge

- Quy tắc như chat với người thuê: tin văn bản hoặc ảnh, chưa thu hồi, `seq > lastReadSeq`.
- Nhóm chung thêm điều kiện `message.createdAt >= users.createdAt` của người xem. Tài khoản nhân sự được tạo lúc thêm nhân sự, nên người mới không bị báo hàng trăm tin cũ chưa đọc.
- Badge tab Nhắn tin = tổng "Cần chú ý" hiện tại + số cuộc nội bộ có tin chưa đọc. `GET /chat/badge` trả `{ count, internalCount }`, `count` là tổng. Hai mục Khách thuê và Nội bộ hiện số riêng.

### 3.5 Push

| Sự kiện | Ai nhận | Ghi trung tâm thông báo |
|---|---|---|
| Tin trong nhóm chung | Mọi người vào được khu trọ, trừ người gửi và người được mention | Không |
| Được mention trong nhóm | Người được nhắc | **Có**, `chat.internalMention` |
| Tin 1-1 | Người kia | Không |
| Tin hệ thống, reaction | Không ai | Không |

Tiêu đề và nội dung: nhóm là `<tên khu trọ> · Nhóm chung` / `Lan: <nội dung>`; 1-1 là `Lan · <tên khu trọ>` / `<nội dung>`. Cùng cuộc trò chuyện dùng chung `tag`.

---

## 4. Mô hình dữ liệu

### 4.1 `conversations`

| Cột | Thay đổi |
|---|---|
| `type` | Mới. Enum `tenant` / `internal_group` / `internal_direct`, mặc định `tenant` |
| `tenantId` | Cho phép `NULL` |
| `directUserLowId`, `directUserHighId` | Mới, uuid, nullable, FK `users` `ON DELETE CASCADE`. `low < high` để A–B và B–A là một |

```sql
CREATE UNIQUE INDEX "UQ_conversations_internal_group"
  ON "conversations" ("workspaceId") WHERE "type" = 'internal_group';

CREATE UNIQUE INDEX "UQ_conversations_internal_direct"
  ON "conversations" ("workspaceId", "directUserLowId", "directUserHighId")
  WHERE "type" = 'internal_direct';

ALTER TABLE "conversations" ADD CONSTRAINT "CHK_conversations_type" CHECK (
  ("type" = 'tenant' AND "tenantId" IS NOT NULL
    AND "directUserLowId" IS NULL AND "directUserHighId" IS NULL)
  OR ("type" = 'internal_group' AND "tenantId" IS NULL
    AND "directUserLowId" IS NULL AND "directUserHighId" IS NULL)
  OR ("type" = 'internal_direct' AND "tenantId" IS NULL
    AND "directUserLowId" IS NOT NULL AND "directUserHighId" IS NOT NULL
    AND "directUserLowId" < "directUserHighId")
);
```

- `UQ_conversations_workspace_tenant` giữ nguyên: Postgres coi các `NULL` là khác nhau.
- So sánh uuid ở backend dùng chuỗi chữ thường, cùng thứ tự với Postgres.
- `awaitingReply` luôn `false`. Không ghi `conversation_members`.

### 4.2 Các bảng khác

`messages`, `message_*`, `conversation_reads` không đổi. `senderRole` là `landlord` hoặc `staff`.

### 4.3 Migration

Một migration. `down()` phải xoá các cuộc trò chuyện nội bộ trước khi đặt lại `tenantId NOT NULL`, nên **revert làm mất tin nội bộ**.

---

## 5. Đặc tả Backend

### 5.1 Chống lộ tin (làm trước mọi thứ khác)

Code hiện có ngầm hiểu mọi conversation đều có người thuê. Thêm điều kiện `type = tenant` vào:

| Chỗ | Nếu bỏ sót |
|---|---|
| `ConversationRepository.findLatestMessageIdsByWorkspaces` | Tin 1-1 hiện trên thẻ khu trọ của mọi người có `chat.view` |
| `ConversationRepository.countByWorkspaces`, `countAttention` | Sai bộ đếm và badge |
| `ConversationRepository.queryByWorkspace` | Đang an toàn nhờ `innerJoin` người thuê, vẫn thêm điều kiện cho tường minh |
| `roomsFor` | Phát nội dung tin tới mọi người có `chat.view` |
| `MessageRepository.findForPush` | `innerJoin` người thuê nên không tìm thấy tin nội bộ, không push. Đổi sang `leftJoin` |

### 5.2 Cấu trúc file

```text
_backend/src/
  entities/conversation.ts                    # + type, directUserLowId, directUserHighId
  repositories/conversationRepository.ts      # lọc type + truy vấn nội bộ
  modules/chat/
    chatMessageService.ts        # MỚI: phần ghi tin và dựng DTO, tách từ ChatService
    chatService.ts               # người thuê ↔ khu trọ, gọi ChatMessageService
    internalChatService.ts       # MỚI
    internalChatController.ts    # MỚI
    internalChatRoutes.ts        # MỚI, mount trong ChatRoutes tại /internal
  queues/chat/chatWorker.ts                   # + nhánh nội bộ
```

Chuyển sang `ChatMessageService`, giữ nguyên logic: `sendMessage`, `recall`, `setPinned`, `react`, `hide`, `saveMessages`, `lockOrFail`, `markRead`, các hàm `emit*`, `roomsFor`, `toMessageDtos`, `buildMessageDtos`, `findUserNames`, `findLastMessageMap`.

### 5.3 API (`/api/v1/chat/internal`, qua `authMiddleware`)

| Method | Endpoint | Body / Query | Response `data` |
|---|---|---|---|
| GET | `/` | | `InternalChatWorkspaceDto[]` |
| PUT | `/workspaces/:workspaceId/group` | | `InternalConversationDto` |
| PUT | `/workspaces/:workspaceId/direct/:userId` | | `InternalConversationDto` |
| GET | `/conversations/:id` | | `InternalConversationDto` |
| GET | `/conversations/:id/messages` | `before?`, `limit?` | `MessageDto[]` |
| POST | `/conversations/:id/messages` | `sendMessageSchema` | `SendMessageResult` |
| POST | `/conversations/:id/read` | `{ seq }` | `null` |
| GET | `/conversations/:id/pins` | | `MessageDto[]` |
| GET | `/conversations/:id/mentionables` | | `MentionDto[]` (1-1 trả mảng rỗng) |
| GET | `/conversations/:id/reads` | | `ReadReceiptDto[]` |
| POST | `/conversations/:id/typing` | | `null` |
| POST | `/conversations/:id/messages/:messageId/recall` | | `MessageDto` |
| PUT / DELETE | `/conversations/:id/messages/:messageId/pin` | | `MessageDto[]` |
| PUT | `/conversations/:id/messages/:messageId/reaction` | `{ emoji }` | `MessageDto` |
| DELETE | `/conversations/:id/messages/:messageId` | | `null` |

- Hai API `PUT` lấy cuộc trò chuyện, chưa có thì tạo bằng `INSERT ... ON CONFLICT DO NOTHING` rồi đọc lại. Gọi nhiều lần cho cùng kết quả.
- Tạo 1-1: người gọi vào được khu trọ, người kia có trạng thái `active`, và không phải chính mình. Sai thì `404 chat.internalUserNotFound`. Cuộc đã có thì vẫn trả về dù người kia không còn `active`.
- Gửi tin và ghim tin gắn `chatSendRateLimiter`.
- Mọi API theo `:id` đi qua một hàm `getInternalConversationOrFail(userId, id)` duy nhất để kiểm tra theo mục 3.1.

### 5.4 DTO

```typescript
type InternalUserState = "active" | "on_leave" | "locked" | "left";

interface InternalUserDto {
  userId: string;
  name: string | null;
  avatarUrl: string | null;
  isOwner: boolean;
  roleName: string | null;
  isTemporary: boolean;
  state: InternalUserState;
}

interface InternalThreadDto {
  conversationId: string | null;   // null = chưa mở lần nào
  lastMessage: MessageDto | null;
  unreadCount: number;
}

interface InternalChatWorkspaceDto {
  workspace: ChatWorkspaceDto;
  group: InternalThreadDto;
  people: (InternalUserDto & InternalThreadDto)[];
}

interface InternalConversationDto {
  id: string;
  type: "internal_group" | "internal_direct";
  workspace: ChatWorkspaceDto;
  /** Nhóm: mọi người của khu trọ, gồm cả người tạm nghỉ hoặc bị khoá. 1-1: hai người. Dùng để lấy avatar. */
  members: InternalUserDto[];
  canSend: boolean;
}
```

Người gửi đã rời nhóm không có trong `members`: tên lấy từ `MessageDto.sender`, avatar dùng chữ cái đầu.

### 5.5 Nguồn danh sách người

Chủ trọ + `workspace_staffs` chưa xoá + `RoleAssignmentRepository.findActiveUserIdsByWorkspace` + người trong các cuộc 1-1 đã có tin của mình. Gom theo `userId`, rồi tính `state` theo mục 3.2. Truy vấn theo danh sách `workspaceIds`; riêng quyền truy cập đọc theo từng người qua cache `perm:{userId}`.

### 5.6 Realtime

Thêm entity `internal_conversation`. Dùng entity riêng để danh sách khách và thẻ khu trọ không tải lại thừa.

| Sự kiện | Envelope | Room |
|---|---|---|
| Tin mới hoặc tin đổi trong nhóm | `chat_message`, `data: MessageDto` | `ws:{W}` |
| Tin mới hoặc tin đổi trong 1-1 | `chat_message`, `data: MessageDto` | `user:{A}` + `user:{B}`. Chỉ ghi được khi cả hai còn vào được khu trọ, nên không cần lọc thêm |
| Cuộc trò chuyện có tin mới | `internal_conversation` / `created` (tin đầu tiên) hoặc `updated`, không `data` | Như dòng tin tương ứng |
| Đã đọc, xoá phía mình | `internal_conversation` / `updated`, không `data` | `user:{me}` |
| Đã xem, đang nhập | `chat_read` / `chat_typing`, có `data` | Như dòng tin tương ứng |

Người mất quyền tự rời room `ws:{W}` nhờ `notifyPermissionChanged` → `syncRooms`. Vai trò tạm bắt đầu hoặc hết hạn đã có `PermissionWorker` gọi hàm này. Gán, sửa thời hạn hoặc thu hồi vai trò tạm còn phát `role` / `updated` tới `ws:{W}` để danh sách của người khác cập nhật.

### 5.7 Push và mention

- `ChatWorker` rẽ nhánh theo `conversation.type` trước khi xét `senderRole`. Người nhận theo mục 3.5, lọc lại quyền truy cập lúc gửi.
- Push `data`: `type: "chat.internal"`, `workspaceId`, `entityId: conversationId`.
- `notificationCatalog.ts`: thêm `"chat.internalMention": { permission: null }`. `params`: `senderName`, `workspaceName`.
- Mention người không vào được khu trọ, hoặc mention trong 1-1 → `400 chat.invalidMention`.

### 5.8 i18n (`vi.json`, `en.json`)

| Key | Nội dung tiếng Việt |
|---|---|
| `chat.internalReadOnly` | Người này hiện không nhận được tin nhắn. |
| `chat.internalUserNotFound` | Không tìm thấy người này trong khu trọ. |
| `chatPush.internalGroup` | {workspaceName} · Nhóm chung |
| `notificationTypes.chat.internalMention.title` | Bạn được nhắc đến |
| `notificationTypes.chat.internalMention.body` | {senderName} nhắc đến bạn trong nhóm chung {workspaceName}. |

---

## 6. Đặc tả Mobile

### 6.1 Danh sách

```text
[ Khách thuê ]  [ Nội bộ ]
🔍 Tìm nhân sự

▸ [icon] NHÀ TRỌ A            5 nhân sự   •3   ▾
▸ [icon] NHÀ TRỌ B            4 nhân sự       ▾
```

Mở một khu trọ:

```text
▾ [icon] NHÀ TRỌ A            5 nhân sự   •3   ▴
  👥 Nhóm chung        Lan: Phòng 3 đã sửa xong   10:24  •
  👤 Lan · Quản lý     Bạn: Ok em                 09:10
  👤 Minh · Kế toán    Chưa có tin nhắn
  👤 Hoa · Bảo vệ      Tạm nghỉ
```

- `ChatHomeScreen` thay `ChatWorkspaceListScreen` ở tab Nhắn tin của `LandlordScreen`: `AppSegmentedSelect` phía trên, bên dưới là `ChatWorkspaceListScreen` hoặc `InternalChatListScreen`.
- Mặc định mở mục Khách thuê. Không có `chat.view` ở khu trọ nào thì mở mục Nội bộ.
- Mục Nội bộ tải khi hiện ra, và tải lại mỗi lần hiện lại, vì server không gửi realtime về chính máy vừa thao tác.
- `InternalChatCubit` cùng khuôn `ChatWorkspaceSummaryCubit`. Tải lại qua `RefreshCoalescer` khi có `internal_conversation`, `staff`, `role`, `permission`, `onLocalChange` hoặc `onResync`.
- Tìm kiếm theo tên, bỏ dấu, lọc tại máy. Ô tìm kiếm hiện khi có từ 5 người.
- Bấm một dòng: có `conversationId` thì mở luôn, chưa có thì gọi `PUT` (khoá màn bằng `LoadingScreen`) rồi mở.

**Expand theo khu trọ** (từ khi có nhiều khu trọ):

- Chỉ có 1 khu trọ: giữ danh sách phẳng như cũ, không header (quy tắc ẩn tiêu đề ở mục 3.3).
- Có từ 2 khu trở lên: mỗi khu một header expand gồm avatar khu trọ, tên, số nhân sự (`chatInternalMemberCount`), badge số chưa đọc (tổng chưa đọc nhóm chung + mọi nhân sự của khu) và mũi tên xoay. Nội dung bọc trong `AnimatedSize`.
- Mặc định thu gọn. Trạng thái mở/thu lưu tại `_expandedWorkspaceIds` trong state của `InternalChatListScreen`, nên giữ nguyên khi tab bị ẩn/hiện (IndexedStack) và khi dữ liệu tải lại; mất khi rời màn.
- Khi đang gõ tìm kiếm: xổ phẳng giống cách cũ (nhãn tên khu trọ + kết quả lọc), bỏ header expand.

### 6.2 Màn chat

- `ConversationBloc` nhận thêm `internalRepository`. `InternalChatRepository` kế thừa `ChatRepository` và chỉ đổi đường dẫn API, nên các thao tác trên tin dùng lại nguyên vẹn. Thông tin cuộc trò chuyện nằm ở `ConversationState.internal`.
- Tiêu đề: nhóm là "Nhóm chung" kèm tên khu trọ; 1-1 là tên người kia kèm vai trò.
- Bong bóng tin hiện **tên và avatar thật** của người gửi. 1-1 không cần hiện tên trên từng tin.
- Không có ghi chú 🔒, nút Tham gia / Rời, màn quản lý thành viên. Chỉ nhóm chung có gợi ý mention.
- `canSend = false` → ẩn ô nhập, hiện `AppBanner(type: warning)`.
- Nghe `staff`, `role`, `permission` để tải lại phần đầu màn. API trả `404` thì ẩn nội dung, thay bằng thông báo lỗi.

### 6.3 Route, push, badge

- Route mới `AppRoutes.internalConversation`, extra `{'conversationId'}`. Không đặt trong `_routePermissions`, vì route `conversation` hiện tại đòi `chat.view`.
- `notificationRoutes`: thêm `chat.internal` và `chat.internalMention`.
- `PushService`: coi `chat.internal` như `chat.message` khi tính `tag` và khi bỏ qua thông báo của cuộc đang mở.
- `ChatBadgeCubit`: nghe thêm `internal_conversation`.

### 6.4 i18n

Thêm vào cả `vi.json` và `en.json`: nhãn hai mục, "Nhóm chung", "Chưa có tin nhắn", "Tìm nhân sự", "Tạm thời", "Tạm nghỉ", "Đã khoá", "Đã nghỉ", nội dung banner chỉ đọc, số nhân sự trên header khu trọ (`chatInternalMemberCount`).

---

## 7. Dữ liệu mẫu để kiểm tra

| Người | Nhà trọ A |
|---|---|
| Toàn | Chủ trọ |
| Lan | Nhân sự, có `chat.view` + `chat.reply` |
| Minh | Nhân sự, không có quyền chat |
| Tuấn | Nhân sự nhà trọ B, vai trò tạm tại A tới 18:00 |

| Bước | Kết quả đúng |
|---|---|
| 1. Minh mở tab Nhắn tin | Mở mục Nội bộ, thấy nhóm chung, Toàn, Lan, Tuấn |
| 2. Lan nhắn 1-1 cho Minh | Chỉ Minh nhận realtime, push và badge. Toàn không thấy ở bất kỳ API nào, thẻ Nhà trọ A không đổi |
| 3. Toàn gọi API bằng id cuộc Lan–Minh | `404` |
| 4. Toàn nhắn nhóm, nhắc Lan | Lan nhận 1 thông báo mention, Minh và Tuấn nhận push thường |
| 5. Sau 18:00 | Tuấn mất nhóm A và không nhận tin mới. Ai đã nhắn với Tuấn thấy nhãn "Đã nghỉ" |
| 6. Toàn đặt Minh "Tạm nghỉ" | Minh không vào được A. Lan đọc được lịch sử, không gửi được |
| 7. Toàn thêm nhân sự mới Hoa | Hoa đọc được tin cũ trong nhóm, số chưa đọc là 0 |

---

## 8. Lộ trình triển khai theo cụm

| Cụm | Việc | Verify |
|---|---|---|
| 1. Dữ liệu + chống lộ tin | Entity, migration, mục 5.1 | Migration chạy và revert được trên DB dev. Chèn thử cuộc 1-1: các API chat khách trả kết quả như cũ |
| 2. Tách `ChatMessageService` | Chỉ chuyển code, không đổi hành vi | `npm run typecheck` pass. Gửi, thu hồi, ghim, reaction phía khách chạy như cũ |
| 3. API nội bộ + realtime | Mục 5.2–5.6 | Bước 2, 3, 5, 6, 7 ở mục 7 (chưa tính push và badge) |
| 4. Mobile danh sách + màn chat | Mục 6.1, 6.2, route | `flutter analyze`, `flutter test` pass. Bước 1. Hai máy nhắn qua lại được |
| 5. Push + badge | Mục 3.4, 3.5, 6.3 | Bước 2. Bấm push mở đúng màn ở cả 3 trạng thái app |
| 6. Mention trong nhóm | Mục 5.7 | Bước 4 |

---

## 9. Rủi ro & lưu ý

| # | Rủi ro | Cách xử lý |
|---|---|---|
| R1 | Truy vấn mới sau này quên lọc `type`, làm lộ tin 1-1 | Mục 5.1. Mọi truy vấn trên `conversations` phải nêu rõ `type` |
| R2 | Tách `ChatService` (hơn 1.800 dòng) làm hỏng chat khách | Làm thành cụm riêng, chỉ chuyển code |
| R3 | Nhóm đông người gây nhiều push | Cùng `tag` nên chỉ có một dòng thông báo. Tắt thông báo để sau |
| R4 | App bản cũ nhận push `chat.internal` | Loại lạ thì mở danh sách thông báo |
| R5 | Người có vai trò tạm được tính chưa đọc cả tin cũ trong nhóm, vì tài khoản có từ trước | Chấp nhận. Mở nhóm một lần là hết |
| R6 | Nội dung 1-1 hiện trên màn hình khoá | Chấp nhận, như chat với người thuê |

---

## 10. Checklist cuối mỗi cụm

- [ ] Đúng phạm vi cụm. `npm run typecheck` / `flutter analyze` / `flutter test` pass.
- [ ] Emit realtime và đưa vào hàng đợi **sau commit**.
- [ ] Không API hay room nào đưa tin 1-1 tới người thứ ba.
- [ ] Chuỗi hiển thị có đủ `vi.json` và `en.json`.
- [ ] Cubit và Bloc tạo cục bộ truyền `realtimeClient: realtimeClientOf(context)`.
