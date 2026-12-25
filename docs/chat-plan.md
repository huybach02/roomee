# Kế hoạch triển khai: Nhắn tin giữa người thuê và khu trọ (Chat)

> Phạm vi: người thuê (TENANT) nhắn tin với một khu trọ (workspace). Mỗi cặp người thuê ↔ workspace có đúng một cuộc trò chuyện (conversation), hoạt động như một group chat: phía khu trọ có chủ trọ và các nhân sự cùng tham gia trả lời.
>
> Trạng thái: **Đã làm đủ 6 cụm.**
>
> 👉 **Làm việc theo mục 8**: 6 cụm, mỗi cụm chạy và kiểm tra được ngay. Mục 1–7 là đặc tả để tra cứu.

---

## Mục lục

1. [Mục tiêu & phạm vi](#1-mục-tiêu--phạm-vi)
2. [Quyết định đã chốt](#2-quyết-định-đã-chốt)
3. [Luật nghiệp vụ](#3-luật-nghiệp-vụ)
4. [Mô hình dữ liệu](#4-mô-hình-dữ-liệu)
5. [Đặc tả Backend](#5-đặc-tả-backend)
6. [Đặc tả Mobile](#6-đặc-tả-mobile)
7. [Dữ liệu mẫu xuyên suốt](#7-dữ-liệu-mẫu-xuyên-suốt)
8. [**Lộ trình triển khai theo cụm**](#8-lộ-trình-triển-khai-theo-cụm)
9. [Rủi ro & lưu ý](#9-rủi-ro--lưu-ý)
10. [Để sau](#10-để-sau)
11. [Checklist cuối mỗi cụm](#11-checklist-cuối-mỗi-cụm)

---

## 1. Mục tiêu & phạm vi

### 1.1 Làm gì

- Người thuê nhắn tin với khu trọ từ **chi tiết tin đăng** (nút "Tin nhắn" đang báo "đang phát triển") và từ tab **Nhắn tin**.
- Phía khu trọ (chủ trọ, nhân sự, nhân sự có vai trò tạm từ workspace khác) thấy conversation theo quyền `chat.view`, trả lời theo quyền `chat.reply`.
- Nhân sự bấm **Tham gia** để nhận phụ trách. Chủ trọ **mention** một nhân sự để giao việc, nhân sự đó được thêm thẳng vào conversation.
- Mention `@chutro` và mention nhân sự, kèm thông báo cho người được nhắc.
- Tab Nhắn tin phía khu trọ: danh sách card workspace kèm tin cuối, thời gian và số cuộc cần chú ý; có tìm kiếm theo tên/mã và lọc nhanh theo bộ đếm. Bấm vào ra danh sách conversation của workspace đó.
- Đính kèm **thẻ tin đăng** như một tin nhắn.
- Realtime, push FCM theo chính sách ở mục 3.8, badge trên tab Nhắn tin.
- Workspace bị xoá: phía người thuê chuyển sang chỉ đọc.

### 1.2 Không làm ở đợt này

| Không làm | Ghi chú |
|---|---|
| Hậu tố phòng trong tên conversation ("Nguyễn Văn A - Phòng 1A") | Chưa có module hợp đồng. `users.hasContract` chỉ là boolean, không gắn phòng hay workspace |
| Sửa tin nhắn | Để sau |
| Gửi file | Để sau. Gửi ảnh và chọn emoji đã làm |
| Tắt thông báo theo conversation / chỉ nhận khi bị mention | Để sau |
| Chat nội bộ (chủ trọ ↔ nhân sự, nhân sự ↔ nhân sự) | Tính năng riêng, xem [internal-chat-plan.md](internal-chat-plan.md) |

---

## 2. Quyết định đã chốt

| # | Quyết định | Lý do |
|---|---|---|
| D1 | Mỗi cặp (người thuê, workspace) có **đúng 1 conversation**. Tạo khi người thuê **gửi tin đầu tiên**, không tạo khi chỉ mở màn chat | Không sinh conversation rỗng trong danh sách của chủ trọ |
| D2 | Chỉ tài khoản role `tenant` được mở conversation với workspace | Chủ trọ / nhân sự khu khác không nhắn như người thuê |
| D3 | "Workspace" là phía còn lại của conversation, xác định qua `workspaceId`, **không phải một user** | Không cần user ảo |
| D4 | Thêm module quyền `chat: ["view", "reply"]`. `view` = thấy và đọc. `reply` = tham gia và gửi tin. Bật `reply` thì tự bật `view` (`normalize()` sẵn có) | Tái dùng toàn bộ hệ phân quyền, gồm cả quyền tạm |
| D5 | Chủ trọ có toàn quyền, **không cần Tham gia**. Gửi tin đầu tiên thì thành thành viên. **Không được rời**, nhận push đầy đủ như thành viên | Chủ trọ vào lúc nào cũng được |
| D6 | Nhân sự tự Tham gia → thành viên `self`, **được rời**. Chủ trọ mention → thành viên `assigned`, **không được rời**. Chỉ chủ trọ gỡ được thành viên | Tự nguyện vào thì tự nguyện ra, chủ trọ giao thì chủ trọ thu lại |
| D7 | **Thành viên thực tế** = có bản ghi thành viên **và** hiện còn `chat.reply` (chủ trọ luôn đạt). Tính lúc đọc | Mất quyền thì mất tư cách ngay, không cần móc vào các luồng thu hồi quyền |
| D8 | Mention: `@chutro` + thành viên thực tế. Chủ trọ mention được **mọi** nhân sự có `chat.reply`. Người thuê không mention. Người thuê **thấy** tin có mention | Đơn giản, tự nhiên kiểu "để em hỏi chủ trọ" |
| D9 | Tin có `visibility = all | internal`. Tin rời / gỡ / "chủ trọ đã thêm" là `internal`, người thuê không thấy | Phân công nội bộ không lộ ra ngoài |
| D10 | "Chờ phản hồi" = tin cuối cùng (không tính tin hệ thống) là của người thuê | Phản ánh đúng việc khu trọ còn nợ câu trả lời |
| D11 | Push theo mục 3.8. Tin nhắn thường **không** ghi vào trung tâm thông báo, chỉ mention mới ghi (`chat.mention`) | Bảng `notifications` không phình theo số tin nhắn |
| D12 | Thứ tự tin dựa trên cột `seq` (bigint identity), **không** dựa trên `createdAt`. Mọi transaction ghi tin khoá dòng conversation `FOR UPDATE` trước | `now()` của Postgres trả về giờ bắt đầu transaction, các tin sinh trong cùng transaction trùng `createdAt`. Khoá để thứ tự `seq` trùng thứ tự commit (R11) |
| D13 | Danh sách tin nhắn phân trang bằng **cursor** `before=<seq>`. Danh sách conversation dùng `page/limit` + `RealtimeListSync` như các module khác | Tin mới đến liên tục làm lệch trang nếu dùng `page` |
| D14 | Gửi tin có `clientId` (uuid do mobile sinh) để chống gửi trùng | Mạng chập chờn, timeout rồi gửi lại không tạo 2 tin |
| D15 | Thẻ tin đăng lưu **bản chụp** field công khai lúc gửi, kèm `listingId` | Tin đăng bị sửa / ẩn / xoá thì thẻ vẫn hiện đúng thứ người thuê đã hỏi |
| D16 | Tên người gửi phía khu trọ: "Lan · Nhà trọ A", **cả hai phía đều thấy**. Avatar chung là icon + màu của workspace. Chủ trọ hiện tên kèm nhãn "Chủ trọ" | Người thuê cảm nhận đang nói chuyện với khu trọ |
| D17 | Workspace bị xoá mềm: phía người thuê chỉ đọc, banner "Khu trọ đã ngưng hoạt động". Backend chặn gửi bằng `409` | Giữ lịch sử cho người thuê |
| D18 | Tab Nhắn tin phía khu trọ: mỗi card workspace kèm `lastMessage` (tin cuối phía khu trọ) + thời gian. Backend sắp `attention DESC → tin cuối DESC → tên ASC`. Mobile có ô tìm theo tên/mã (bỏ dấu, từ 5 khu trọ) và chip lọc nhanh (từ 2 khu trọ), lọc tại client. Số đỏ trên card là `attention`, cộng lại khớp badge tab Nhắn tin | Chủ trọ thấy ngay khu trọ mới có tin; danh sách sạch, không rối |
| D19 | **Ghi chú nội bộ** = tin `text` / `image` có `visibility = internal`, gửi bằng cờ `isInternal` (chỉ API phía khu trọ). Quyền viết như quyền trả lời. Không push, không đổi `awaitingReply`, không thêm thành viên; mention chỉ tạo thông báo `chat.mention`, không giao việc | Người thuê không được thấy nội dung lẫn dấu hiệu có ghi chú |
| D20 | **Thu hồi**: chỉ người gửi, tin `text` / `image`, trong 15 phút theo giờ DB. Đặt `recalledAt`, xoá hẳn `content`, ảnh, mention, phần trích; tính lại `awaitingReply`; không tính là chưa đọc, không trả lời được. File ảnh xoá qua `ImageCleanupQueue`, lỗi thì thử lại, hết lượt thì cron dọn ảnh tạm xoá tiếp | Thường do gửi nhầm giấy tờ hoặc thông tin riêng |
| D21 | **Xoá** chỉ ở phía người xoá (bảng `message_hides`), không giới hạn thời gian | Giữ bằng chứng thoả thuận cho phía còn lại |
| D22 | **Reaction**: 6 emoji cố định, mỗi người một reaction cho mỗi tin (bảng `message_reactions`). Quyền như gửi tin. Không push, không tính chưa đọc, không đổi thứ tự cuộc trò chuyện; chỉ phát `chat_message` / `updated` | Tương tác nhẹ, không được gây ồn |
| D23 | **Ghim**: cột `pinnedAt`, tối đa 3 tin công khai và 3 ghi chú nội bộ (tính riêng để người thuê không đoán được có ghi chú). Quyền như gửi tin, hai phía đều bỏ ghim được. Mỗi lần ghim / bỏ ghim sinh một tin hệ thống `pinned` / `unpinned`, cùng `visibility` với tin được ghim, trỏ tới tin đó qua `replyToId` nên thu hồi là mất nội dung. Thu hồi thì tự gỡ ghim | Hai phía cùng thấy tin ghim nên phải biết ai đã ghim |
| D24 | **Ghim cuộc trò chuyện**: riêng từng người, cột `conversation_reads.pinnedAt`, tối đa 5 cuộc (phía khu trọ tính riêng từng khu trọ). Chỉ cần xem được cuộc trò chuyện. Nhóm ghim đứng đầu danh sách, trong nhóm vẫn xếp theo tin mới nhất. Không đổi badge, chưa đọc, push | Mỗi nhân sự phụ trách khách khác nhau, ghim chung sẽ làm rối danh sách của nhau |

| D25 | **Đã xem**: dùng `conversation_reads`, không thêm bảng. Người thuê thấy "Đã xem" khi chủ trọ hoặc nhân sự **có `chat.reply`** đã đọc, không biết là ai. Phía khu trọ thấy khi người thuê đã đọc. Vị trí báo ra luôn dừng ở `lastPublicMessageSeq`; không có gì mới thì không phát. Hiện ở tin mới nhất của mình mà bên kia đã đọc, không hiện ở ghi chú nội bộ | Người thuê không được đoán ra có ghi chú |
| D26 | **Đang nhập**: `POST …/typing`, app gửi tối đa 3 giây một lần, bên nhận tự ẩn sau 6 giây hoặc khi tin tới. Quyền như gửi tin. Không lưu DB, không push. Viết ghi chú nội bộ thì không gửi. Người thuê thấy tên như D16, đồng nghiệp cũng thấy | Dùng HTTP để đi chung phần kiểm tra quyền, không mở thêm chiều gửi lên qua socket |

---

## 3. Luật nghiệp vụ

### 3.1 Thuật ngữ

| Thuật ngữ | Nghĩa |
|---|---|
| Phía người thuê | User `tenant` của conversation (`conversations.tenantId`) |
| Phía khu trọ | Chủ workspace + mọi user truy cập được workspace (nhân sự, vai trò tạm) |
| Người xem | User phía khu trọ có `chat.view` tại workspace |
| Thành viên | Có dòng trong `conversation_members` |
| Thành viên thực tế | Thành viên và hiện còn `chat.reply` (D7) |

### 3.2 Ai làm được gì (phía khu trọ)

| Hành động | Điều kiện |
|---|---|
| Thấy workspace trong tab Nhắn tin, xem danh sách, đọc tin | `chat.view` tại workspace |
| Bấm Tham gia | `chat.reply`, chưa là thành viên, không phải chủ trọ |
| Gửi tin | Chủ trọ; hoặc nhân sự là **thành viên thực tế** |
| Rời | Thành viên `joinedVia = self`, không phải chủ trọ |
| Gỡ thành viên | Chỉ chủ trọ. Không gỡ được chính chủ trọ |
| Mention | Chủ trọ: mọi nhân sự có `chat.reply` tại workspace. Nhân sự: `@chutro` + thành viên thực tế |

Nhân sự có `chat.reply` nhưng chưa tham gia thì ô nhập được thay bằng nút **Tham gia**. Nhân sự chỉ có `chat.view` thì thấy dòng "Bạn chỉ có quyền xem cuộc trò chuyện này".

### 3.3 Vào và rời

| Tình huống | Kết quả |
|---|---|
| Nhân sự bấm Tham gia | Thêm `joinedVia = self`. Tin hệ thống `joined` (`all`) |
| Chủ trọ gửi tin đầu tiên | Thêm thành viên `self` cho chủ trọ. **Không** sinh tin hệ thống |
| Chủ trọ mention nhân sự chưa là thành viên | Thêm `joinedVia = assigned`. Hai tin hệ thống: `added` (`internal`) và `joined` (`all`) |
| Chủ trọ mention thành viên `self` | Đổi thành `assigned`. Không sinh tin hệ thống |
| Chủ trọ mention thành viên `assigned` | Không đổi gì, chỉ gửi thông báo mention |
| Thành viên `self` rời | Xoá dòng thành viên. Tin hệ thống `left` (`internal`) |
| Chủ trọ gỡ thành viên | Xoá dòng thành viên. Tin hệ thống `removed` (`internal`). Người bị gỡ vẫn tự Tham gia lại được |
| Mất `chat.reply` (bị xoá, hết vai trò tạm, bị thu hồi quyền) | Không đụng dữ liệu. Không còn là thành viên thực tế. Có lại quyền thì tự là thành viên thực tế trở lại |

Bấm Tham gia khi đã là thành viên trả `200` (idempotent), không báo lỗi.

### 3.4 Mention

- Nội dung lưu token `@[<userId>]`. Backend tự tách token bằng regex, **không** dò theo tên.
- Mobile thay token bằng tên lúc hiển thị: chủ trọ → `@Chủ trọ`, nhân sự → `@<fullName>`. Token không có trong `mentions` của tin (ví dụ người thuê tự gõ) hiện nguyên văn.
- Tin của người thuê: backend **không** tách mention.
- Token trỏ tới người không được phép nhắc (mục 3.2) → `400 chat.invalidMention`. Mobile chỉ gợi ý người hợp lệ nên lỗi này chỉ xảy ra khi danh sách gợi ý đã cũ.
- Tự mention chính mình: bỏ qua, không lỗi.

### 3.5 Hiển thị

| Chỗ | Phía khu trọ | Phía người thuê |
|---|---|---|
| Tên conversation | Tên người thuê (`fullName`; trống thì "Người thuê") | Tên workspace |
| Avatar conversation | Avatar người thuê (`avatarUrl` → chữ cái đầu) | Icon + màu workspace |
| Người gửi là nhân sự | "Lan · Nhà trọ A", avatar workspace | Như phía khu trọ |
| Người gửi là chủ trọ | Tên + nhãn "Chủ trọ", avatar workspace | Như phía khu trọ |
| Người gửi là người thuê | Tên người thuê | Bong bóng của mình |
| Tin `internal` | Có | **Không** |

### 3.6 Tin hệ thống

| Sự kiện (`payload.event`) | `visibility` | Phía khu trọ thấy | Người thuê thấy |
|---|---|---|---|
| `joined` | `all` | "Lan đã tham gia hỗ trợ" | "Lan · Nhà trọ A đã tham gia hỗ trợ" |
| `added` | `internal` | "Chủ trọ đã thêm Lan" | Không |
| `left` | `internal` | "Lan đã rời cuộc trò chuyện" | Không |
| `removed` | `internal` | "Chủ trọ đã gỡ Lan" | Không |

Tin hệ thống **không** đổi `awaitingReply`, **không** push.

### 3.7 Bộ đếm và badge

Card workspace (phía khu trọ), tính cho user `U` tại workspace `W`:

| Bộ đếm | Định nghĩa |
|---|---|
| Tổng | Số conversation của `W` (chỉ dùng nội bộ / dữ liệu API; UI không còn hiện cột "Tổng") |
| Chờ phản hồi | `awaitingReply = true` |
| Nhắc đến tôi | Có `message_mentions.userId = U` với `seq` lớn hơn `lastReadSeq` của `U` |
| Chưa đọc | Có tin văn bản với `seq > lastReadSeq` của `U` (không tính tin hệ thống) |
| Tin cuối (`lastMessage`) | `MessageDto` của conversation có `lastMessageSeq` lớn nhất trong `W` (lấy `conversations.lastMessageId` theo `distinctOn(workspaceId)`) |
| Cần chú ý (dùng cho badge) | Chưa đọc **và** thuộc một trong: `U` là thành viên thực tế; có mention `U` chưa đọc; chưa có thành viên thực tế nào, `awaitingReply = true`, `U` có `chat.reply` và không phải chủ trọ (chủ trọ chỉ tính khi khu trọ không có nhân sự nào có `chat.reply`) |

"Cần chú ý" khớp đúng với những gì đã push cho `U` (mục 3.8): **badge = số conversation đã báo cho bạn mà bạn chưa đọc**. Người chỉ xem không bị badge làm phiền.

Sắp xếp danh sách workspace (`GET /chat/workspaces`, D18): `attention` (số cần chú ý) giảm dần → thời gian tin cuối (`lastMessage.createdAt`) giảm dần → tên workspace tăng dần. Workspace chưa có tin nào nằm cuối, theo tên.

Badge tab Nhắn tin:

- Phía khu trọ: tổng "Cần chú ý" của mọi workspace.
- Phía người thuê: số conversation có tin văn bản với `seq > lastReadSeq`.

Người gửi tin được cập nhật `lastReadSeq` ngay khi gửi, nên tin của chính mình không làm conversation thành chưa đọc.

### 3.8 Push

| Sự kiện | Ai nhận push | Ghi vào trung tâm thông báo |
|---|---|---|
| Người thuê gửi tin, **chưa có** thành viên thực tế nào | Mọi người có `chat.reply` tại `W`, **trừ chủ trọ**. Không có ai thì gửi cho chủ trọ | Không |
| Người thuê gửi tin, **đã có** thành viên thực tế | Các thành viên thực tế (gồm chủ trọ nếu đã là thành viên) | Không |
| Phía khu trọ gửi tin | Người thuê | Không |
| Phía khu trọ gửi tin | Đồng nghiệp **không** nhận push, chỉ thấy qua realtime | — |
| Được mention | Người được nhắc (gồm chủ trọ khi bị `@chutro`) | **Có**, `chat.mention` |
| Tin hệ thống | Không ai | Không |

- Không bao giờ push cho chính người gửi.
- Push cùng conversation dùng chung `tag` = `conversationId`: tin sau thay tin trước trên thanh thông báo.
- App đang mở đúng conversation đó thì không hiện popup.

### 3.9 Workspace bị xoá

- Phía khu trọ: workspace biến mất khỏi danh sách (quyền đã loại workspace xoá mềm), không làm gì thêm.
- Phía người thuê: conversation vẫn hiện trong danh sách, workspace đọc kèm `withDeleted()`. Màn chat có `AppBanner` loại `warning`: "Khu trọ đã ngưng hoạt động", ẩn ô nhập.
- `POST` gửi tin vào conversation của workspace đã xoá → `409 chat.workspaceInactive`.

---

## 4. Mô hình dữ liệu

Mọi entity dùng `Mixin(AuditableTrait)`. Không dùng xoá mềm cho các bảng chat.

### 4.1 `conversations`

| Cột | Kiểu | Ghi chú |
|---|---|---|
| `id` | uuid, PK | |
| `workspaceId` | uuid | FK `workspaces` `ON DELETE CASCADE` (xoá mềm thì vẫn còn) |
| `tenantId` | uuid | FK `users` `ON DELETE CASCADE` |
| `lastMessageId` | uuid, nullable | Tin cuối phía khu trọ thấy (gồm cả `internal`) |
| `lastMessageSeq` | bigint, default 0 | Dùng để sắp xếp + tính chưa đọc phía khu trọ |
| `lastPublicMessageId` | uuid, nullable | Tin `all` cuối cùng |
| `lastPublicMessageSeq` | bigint, default 0 | Sắp xếp + chưa đọc phía người thuê |
| `awaitingReply` | boolean, default false | D10 |

Index:

- `UNIQUE (workspaceId, tenantId)`: D1, đồng thời dùng cho upsert.
- `(workspaceId, lastMessageSeq DESC)`: danh sách phía khu trọ.
- `(tenantId, lastPublicMessageSeq DESC)`: danh sách phía người thuê.
- `(workspaceId) WHERE "awaitingReply" = true` (partial): đếm chờ phản hồi.

### 4.2 `messages`

| Cột | Kiểu | Ghi chú |
|---|---|---|
| `id` | uuid, PK | |
| `seq` | bigint, `GENERATED ALWAYS AS IDENTITY`, unique | D12. TypeORM trả bigint dạng `string` |
| `conversationId` | uuid | FK `conversations` `ON DELETE CASCADE` |
| `senderId` | uuid, nullable | FK `users`. `NULL` với tin hệ thống |
| `senderRole` | enum `tenant | staff | landlord | system` | Chốt lúc gửi (chủ workspace = `landlord`) |
| `type` | enum `text | image | listing | system` | `image`: 1–10 ảnh, lưu trong bảng `images` (`entityType = message`) |
| `visibility` | enum `all | internal`, default `all` | D9 |
| `content` | text, nullable | Bắt buộc với `text`, tùy chọn với `image`, `NULL` với loại khác |
| `payload` | jsonb, nullable | `listing`: `{ listingId, title, rentPrice, coverImageUrl, area }`. `system`: `{ event, targetUserId }` |
| `clientId` | uuid, nullable | D14 |
| `replyToId` | uuid, nullable | FK `messages` `ON DELETE SET NULL`. Tin được trả lời: cùng conversation, không phải tin hệ thống, sai thì 400. Tin công khai chỉ trích được tin công khai |
| `recalledAt` | timestamptz, nullable | D20. Khác `NULL` thì tin không còn nội dung |

Index:

- `(conversationId, seq DESC)`: phân trang tin.
- `UNIQUE (conversationId, clientId) WHERE "clientId" IS NOT NULL` (partial).

### 4.3 `conversation_members`

| Cột | Kiểu | Ghi chú |
|---|---|---|
| `id` | uuid, PK | |
| `conversationId` | uuid | FK `ON DELETE CASCADE` |
| `userId` | uuid | FK `users` `ON DELETE CASCADE` |
| `joinedVia` | enum `self | assigned` | D6 |

Thời điểm tham gia dùng `createdAt` của `AuditableTrait`, không thêm cột riêng.

Index: `UNIQUE (conversationId, userId)`, `(userId)`.

### 4.4 `conversation_reads`

| Cột | Kiểu | Ghi chú |
|---|---|---|
| `conversationId` | uuid, PK (1/2) | FK `ON DELETE CASCADE` |
| `userId` | uuid, PK (2/2) | FK `ON DELETE CASCADE`. Gồm cả người thuê và người chỉ xem |
| `lastReadSeq` | bigint, default 0 | Chỉ tăng, không giảm: `GREATEST("lastReadSeq", :seq)` |
| `pinnedAt` | timestamptz, nullable | D24. Khác `NULL` là người này đã ghim |

Tách khỏi `conversation_members` vì người chưa tham gia cũng cần biết tin nào chưa đọc.

### 4.5 `message_mentions`

| Cột | Kiểu | Ghi chú |
|---|---|---|
| `messageId` | uuid, PK (1/2) | FK `ON DELETE CASCADE` |
| `userId` | uuid, PK (2/2) | Người được nhắc |
| `conversationId` | uuid | Lặp lại để đếm không cần join `messages` |
| `seq` | bigint | Lặp lại `messages.seq` để so với `lastReadSeq` |

Index: `(userId, conversationId, seq)`.

### 4.6 Migration

Một migration ở cụm 1: `src/migrations/1797835402000-AddChat.ts`. Viết tay theo đúng cách TypeORM sinh (tên PK/FK tính bằng `DefaultNamingStrategy`), vì máy dev chưa có DB để chạy `migration:generate`. Review kỹ cột identity, các index partial và unique trước khi chạy.

---

## 5. Đặc tả Backend

### 5.1 Quyền, catalog, i18n

- `src/config/permissionCatalog.ts`: thêm `chat: ["view", "reply"]`. Form vai trò render theo catalog nên tự có module "Nhắn tin".
- `src/locales/vi.json`, `en.json`:
  - `permission.modules.chat`: "Nhắn tin" / "Messages".
  - `permission.actions.reply`: "Trả lời" / "Reply".
  - Nhóm `chat.*` cho lỗi (mục 5.5).
  - `notificationTypes.chat.mention.title/body` (mục 5.9).
  - `chatPush.*` cho nội dung push (mục 5.8).
- `src/config/notificationCatalog.ts`: thêm `"chat.mention": { permission: null }`.
- `src/utils/constanst.ts`:

```typescript
export const CHAT_MESSAGE_MAX_LENGTH = 2000;
export const CHAT_MESSAGES_PAGE_SIZE = 30;     // tối đa 100
export const CHAT_PUSH_PREVIEW_LENGTH = 100;
```

### 5.2 Cấu trúc file

```text
_backend/src/
  entities/conversation.ts, message.ts, conversationMember.ts, conversationRead.ts, messageMention.ts
  repositories/conversationRepository.ts      # danh sách, bộ đếm, upsert, cập nhật last*, tin cuối theo workspace (distinctOn)
  repositories/messageRepository.ts           # phân trang cursor, tìm theo clientId, thẻ tin đăng gần nhất
  repositories/conversationMemberRepository.ts
  repositories/roleAssignmentRepository.ts    # + findActiveUserIdsByWorkspace (mục 5.8)
  modules/chat/
    chatSchema.ts
    chatService.ts            # luật nghiệp vụ dùng chung 2 phía
    chatController.ts         # API phía người thuê + API chung (/chat)
    chatRoutes.ts
    conversationController.ts # API phía khu trọ (/workspaces/:workspaceId/conversations)
    conversationRoutes.ts
  queues/chat/chatQueue.ts, chatWorker.ts
```

- `ChatRoutes` đăng ký trong `src/routes.ts` tại `/chat`.
- `ConversationRoutes` mount trong `WorkspaceRoutes` tại `/:workspaceId/conversations` (`mergeParams: true`) để dùng `requirePermission`.

### 5.3 API phía người thuê và API chung (`/api/v1/chat`, qua `authMiddleware`)

| Method | Endpoint | Body / Query | Response `data` | Ghi chú |
|---|---|---|---|---|
| GET | `/badge` | | `{ count }` | Cả hai phía (mục 3.7) |
| GET | `/workspaces` | | `ChatWorkspaceSummary[]` | Phía khu trọ: card + bộ đếm + `lastMessage`. Chỉ workspace có `chat.view`. Sắp `attention ↓ → tin cuối ↓ → tên ↑` (D18) |
| GET | `/conversations` | `page`, `limit` | `PaginationResult<TenantConversationDto>` | Người thuê |
| GET | `/conversations/:id` | | `TenantConversationDto` | |
| GET | `/conversations/:id/messages` | `before?`, `limit?` | `MessageDto[]` (seq giảm dần) | Chỉ tin `all` |
| POST | `/conversations/:id/messages` | `{ content, clientId, listingId? }` | `SendMessageResult` | |
| POST | `/conversations/:id/read` | `{ seq }` | `null` | |
| GET | `/conversations/:id/reads` | | `ReadReceiptDto[]` | Khu trọ đã xem tới đâu (D25) |
| POST | `/conversations/:id/typing` | | `null` | Báo đang nhập (D26) |
| PUT / DELETE | `/conversations/:id/pin` | | `null` | Ghim / bỏ ghim ở phía mình (D24). Quá 5 cuộc → `409 chat.conversationPinLimit` |
| GET | `/listings/:listingId/conversation` | | `ListingChatContext` | Mở màn chat từ tin đăng |
| POST | `/listings/:listingId/messages` | `{ content, clientId }` | `SendMessageResult` | Tin đầu tiên: upsert conversation + thẻ tin đăng + tin văn bản |

- Mọi endpoint người thuê: conversation phải có `tenantId = req.user.sub`, nếu không trả `404` (không lộ id tồn tại).
- `/listings/*`: user không phải `tenant` → `403 chat.tenantOnly`. Tin đăng không còn công khai (`listingRepository.findPublicById(id, todayInVietnam())` trả `null`) → `409 chat.listingUnavailable`.
- Đăng ký route tĩnh (`/badge`, `/workspaces`, `/listings/...`) **trước** `/conversations/:id`.
- `POST .../messages` gắn rate limiter mới `chatSendRateLimiter` (30 tin/phút/người) trong `rateLimitMiddleware.ts`.

```typescript
interface ListingChatContext {
  workspace: { id: string; name: string; icon: string | null; color: string | null };
  conversation: TenantConversationDto | null;  // null = chưa từng nhắn
  listingCard: ListingCardPayload;             // thẻ chờ phía trên ô nhập
  attachListing: boolean;                      // false nếu thẻ tin đăng gần nhất đã là tin này
}
```

### 5.4 API phía khu trọ (`/api/v1/workspaces/:workspaceId/conversations`)

| Method | Endpoint | Middleware | Body / Query | Response `data` |
|---|---|---|---|---|
| GET | `/` | `requirePermission("chat.view")` | `page`, `limit`, `filter=all|awaiting|mentioned|unread`, `search` | `PaginationResult<WorkspaceConversationDto>` |
| GET | `/:id` | `chat.view` | | `WorkspaceConversationDetailDto` |
| GET | `/:id/messages` | `chat.view` | `before?`, `limit?` | `MessageDto[]` (gồm `internal`) |
| POST | `/:id/messages` | `chat.reply` + rate limiter | `{ content, clientId }` | `SendMessageResult` |
| POST | `/:id/join` | `chat.reply` | | `WorkspaceConversationDetailDto` |
| POST | `/:id/leave` | `chat.view` | | `null` |
| DELETE | `/:id/members/:userId` | `requireWorkspaceOwner()` | | `WorkspaceConversationDetailDto` |
| GET | `/:id/mentionables` | `chat.reply` | | `Mentionable[]` |
| GET | `/:id/reads` | `chat.view` | | `ReadReceiptDto[]` (D25) |
| POST | `/:id/typing` | `chat.reply` + rate limiter | | `null` (D26) |
| POST | `/:id/read` | `chat.view` | `{ seq }` | `null` |
| PUT / DELETE | `/:id/pin` | `chat.view` | | `null` |

- Conversation phải thuộc `:workspaceId`, nếu không trả `404`.
- `search` lọc theo `tenant.fullName` (`QueryHelper.applySearch`). Cuộc đã ghim đứng trước, rồi tới `lastMessageSeq DESC`.
- `requireWorkspaceOwner` hiện đọc `req.params.workspaceId ?? req.params.id`: route lồng có `:workspaceId` nên đọc đúng.

### 5.5 Lỗi (`chat.*`)

| Key | HTTP | Khi nào |
|---|---|---|
| `chat.notFound` | 404 | Conversation không tồn tại hoặc không thuộc người gọi / workspace |
| `chat.tenantOnly` | 403 | Không phải `tenant` mà gọi `/listings/*` |
| `chat.listingUnavailable` | 409 | Tin đăng không còn công khai, hoặc khác workspace của conversation |
| `chat.workspaceInactive` | 409 | Workspace đã xoá mềm |
| `chat.notMember` | 403 | Nhân sự chưa là thành viên thực tế mà gửi tin |
| `chat.cannotLeave` | 403 | Rời khi là chủ trọ hoặc `joinedVia = assigned` |
| `chat.cannotRemoveOwner` | 400 | Gỡ chủ trọ |
| `chat.memberNotFound` | 404 | Gỡ người không phải thành viên |
| `chat.invalidMention` | 400 | Mục 3.4 |
| `chat.conversationPinLimit` | 409 | Đã ghim đủ 5 cuộc trò chuyện (D24) |

Lỗi validate nội dung (trống, quá `CHAT_MESSAGE_MAX_LENGTH`) đi qua Zod như mọi module.

### 5.6 DTO

```typescript
interface MessageDto {
  id: string;
  seq: string;                       // bigint
  conversationId: string;
  type: "text" | "listing" | "system";
  visibility: "all" | "internal";
  senderRole: "tenant" | "staff" | "landlord" | "system";
  sender: { id: string; name: string | null } | null;
  content: string | null;
  mentions: { userId: string; name: string | null; isOwner: boolean }[];
  listing: ListingCardPayload | null;
  system: { event: "joined" | "added" | "left" | "removed"; targetName: string | null } | null;
  clientId: string | null;
  createdAt: string;
}

interface ListingCardPayload {
  listingId: string;
  title: string | null;
  rentPrice: number;
  coverImageUrl: string | null;
  area: number | null;
}

interface SendMessageResult {
  conversationId: string;
  messages: MessageDto[];            // thẻ tin đăng + tin văn bản + tin hệ thống sinh ra, theo seq tăng dần
}

interface TenantConversationDto {
  id: string;
  workspace: { id: string; name: string; code: string; icon: string | null; color: string | null; isDeleted: boolean };
  lastMessage: MessageDto | null;    // lastPublicMessage
  unreadCount: number;
  isPinned: boolean;                 // người đang xem đã ghim
}

interface WorkspaceConversationDto {
  id: string;
  workspaceId: string;
  tenant: { id: string; name: string | null; avatarUrl: string | null };
  lastMessage: MessageDto | null;
  awaitingReply: boolean;
  unreadCount: number;
  mentionedMe: boolean;
  isPinned: boolean;                 // người đang xem đã ghim
  isMember: boolean;                 // thành viên thực tế
  memberCount: number;               // thành viên thực tế
}

interface WorkspaceConversationDetailDto extends WorkspaceConversationDto {
  workspace: { id: string; name: string; code: string; icon: string | null; color: string | null }; // tên "Lan · Nhà trọ A" (D16)
  members: { userId: string; name: string | null; joinedVia: "self" | "assigned"; isOwner: boolean }[];
  canLeave: boolean;
}

interface ChatWorkspaceSummary {
  workspace: { id: string; name: string; code: string; icon: string | null; color: string | null };
  total: number;
  awaiting: number;
  mentioned: number;
  unread: number;
  lastMessage: MessageDto | null;   // tin cuối phía khu trọ của conversation mới nhất trong workspace
  attention: number;
}

interface Mentionable { userId: string; name: string | null; isOwner: boolean }
```

- Tên người (`sender.name`, `targetName`, `mentions[].name`) lấy bằng **một** truy vấn `users` cho cả trang tin, không lưu bản sao trong tin.
- `unreadCount` chỉ tính cho các conversation trong trang hiện tại (subquery theo danh sách id).
- `MessageDto` không chứa field riêng theo người xem (không có `isMine`). Mobile tự so `sender.id` với user hiện tại. Nhờ vậy realtime gửi một bản cho cả room.

### 5.7 Luồng gửi tin (`ChatService.sendMessage`)

```text
1. Xác định conversation và kiểm tra quyền
   - Người thuê: conversation.tenantId = me; workspace còn hoạt động, không thì 409.
     Từ /listings/:listingId: tin đăng công khai → workspaceId (conversation có thể chưa tồn tại).
   - Phía khu trọ: không phải chủ trọ thì phải là thành viên thực tế, không thì 403 chat.notMember.
2. Phía khu trọ: tách mention, kiểm tra theo mục 3.2, sai thì 400.
3. Transaction:
   a. Người thuê gửi lần đầu: INSERT conversation ON CONFLICT (workspaceId, tenantId) DO NOTHING.
   a1. Khoá dòng conversation (mọi trường hợp, kể cả ngay sau bước a):
       SELECT id FROM conversations WHERE id = :id FOR UPDATE
       Mọi lần ghi tin vào cùng conversation chạy lần lượt từ đây tới commit (R11).
   a2. Chống trùng: đã có tin (conversationId, clientId) → trả lại các tin của lần gửi trước, dừng.
       Kiểm tra sau khi khoá, nên hai lần gửi lại cùng lúc không đụng unique index (không 500).
   b. Có listingId và thẻ tin đăng gần nhất của conversation khác listingId → INSERT tin `listing` (payload = bản chụp).
   c. INSERT tin `text`, hoặc `image` khi có `imagePaths` (clientId gắn vào tin này).
   c1. Gắn các ảnh tạm do chính người gửi tải lên (`scope = message`) vào tin; ảnh không hợp lệ thì 400 và rollback.
   d. INSERT message_mentions.
   e. Chủ trọ gửi lần đầu → INSERT thành viên `self` cho chủ trọ (không tin hệ thống).
   f. Chủ trọ mention người chưa là thành viên → upsert `assigned` + tin hệ thống `added` (internal) + `joined` (all).
      Mention thành viên `self` → UPDATE joinedVia = 'assigned'.
   g. UPDATE conversation: last* theo tin cuối; lastPublic* theo tin `all` cuối;
      awaitingReply = (senderRole = tenant) — chỉ đổi khi có tin text/listing.
   h. Upsert conversation_reads của người gửi: lastReadSeq = GREATEST(lastReadSeq, seq tin cuối).
4. Sau commit:
   - Emit realtime (mục 5.10).
   - chatQueue.addPushJob({ messageId: <id tin text> }).
   - notificationService.notify({ type: "chat.mention", ... }) nếu có mention.
```

- Thứ tự tin trong một lần gửi: thẻ tin đăng → tin văn bản → tin hệ thống. Thứ tự INSERT quyết định `seq`.
- Join / leave / remove dùng cùng khuôn: transaction (**khoá dòng conversation như bước a1** + sửa thành viên + tin hệ thống + cập nhật `last*`) → commit → emit. **Không** đổi `awaitingReply`.
- `ON CONFLICT DO NOTHING` ở bước a **không** khoá dòng đã có, nên bước a1 luôn chạy. Hai thiết bị của cùng người thuê gửi tin đầu tiên cùng lúc: một bên INSERT, bên kia chờ unique index tới khi bên đầu commit rồi mới qua a1.
- Bước 1 kiểm tra quyền ngoài transaction để trả lỗi nhanh. Thành viên bị gỡ đúng lúc đang gửi thì tin vẫn vào; chấp nhận được.

### 5.8 Push (`src/queues/chat/`)

- `ChatQueue extends BaseQueue`, job `push`, payload `{ messageId }`, `jobId = chat-push:{messageId}`.
- `ChatWorker extends BaseWorker`, `@singleton()`, đăng ký trong `src/queues/index.ts`.
- Worker:
  1. Nạp tin + conversation + workspace (`withDeleted`) + người gửi.
  2. Tìm người nhận theo mục 3.8, bỏ người gửi.
  3. Lấy FCM token + locale của các phiên còn hiệu lực (tái dùng hàm của `RefreshTokenRepository` mà `NotificationWorker` đang dùng), chia nhóm theo locale.
  4. Gửi qua `PushService.sendMulticast`, token lỗi thì set `NULL` như `NotificationWorker`.
- **Ứng viên phía khu trọ** = chủ workspace + `WorkspaceStaffRepository.findUserIdsByWorkspace(W)` + user có vai trò tạm còn hiệu lực ở `W` (method mới `RoleAssignmentRepository.findActiveUserIdsByWorkspace(W)`, dùng `createQueryBuilder`, điều kiện hiệu lực theo mục 4.4 `role-permission-plan.md`). Sau đó lọc `chat.reply` bằng `permissionService.getWorkspacePermissions(userId, W)`.
- Thành viên thực tế: đọc `conversation_members` rồi lọc `chat.reply` cùng cách.
- `PushService`: thêm tham số tùy chọn `tag` → `android.notification.tag` và `apns.payload.aps["thread-id"]`. Kiểm tra lại kiểu `unreadCount` của `PushMulticastInput`; push chat không cần badge iOS ở đợt này.
- Nội dung (`chatPush.*`, nội dung xem trước thay token mention bằng tên, cắt `CHAT_PUSH_PREVIEW_LENGTH` ký tự):

| Người nhận | title | body |
|---|---|---|
| Người thuê | Tên workspace | `{senderName}: {preview}` |
| Thành viên thực tế | Tên người thuê | `{preview}`; thẻ tin đăng: "Đã gửi một tin đăng" |
| Ứng viên khi chưa ai tham gia | Tên workspace | "Có tin nhắn mới từ {tenantName}" |

- `data`: `{ type: "chat.message", entityId: <conversationId>, workspaceId }`, cùng dạng với push thông báo. Gửi cho người thuê thì `workspaceId` trống.

### 5.9 Thông báo mention

```typescript
await this.notificationService.notify({
  type: "chat.mention",
  to: { users: mentionedUserIds },
  workspaceId: conversation.workspaceId,
  entityId: conversation.id,
  params: { senderName, tenantName },
});
```

- `title`: "Bạn được nhắc đến". `body`: "{senderName} nhắc đến bạn trong cuộc trò chuyện với {tenantName}".
- **Không** đưa nội dung tin vào `params`: dữ liệu này lưu 90 ngày và hiện trên màn hình khóa.
- `notify()` tự bỏ actor, nên tự mention mình không sinh thông báo.

### 5.10 Realtime

- `src/realtime/realtimeTypes.ts`: thêm `CONVERSATION: "conversation"`, `CHAT_MESSAGE: "chat_message"`.
- `RealtimeService.resolveRooms`: với mỗi workspace có `chat.view` trong `permissionMap`, thêm `Rooms.workspaceModule(workspaceId, "chat")`. Quyền đổi thì `notifyPermissionChanged` → `syncRooms` đã tự vào/ra room.

| Sự kiện | Envelope | Room |
|---|---|---|
| Tin `all` mới | `chat_message` / `created`, `id`, `workspaceId`, `data: MessageDto` | `ws:{W}:chat` + `user:{tenantId}` |
| Tin `internal` mới | như trên | `ws:{W}:chat` |
| Conversation đổi (tin mới, tạo mới, thành viên đổi) | `conversation` / `created` hoặc `updated`, `id`, `workspaceId`, không `data` | `ws:{W}:chat`, thêm `user:{tenantId}` nếu có tin `all` |
| Đánh dấu đã đọc, ghim cuộc trò chuyện | `conversation` / `updated`, không `data` | `user:{me}` (thiết bị khác của cùng user) |
| Đã xem | `chat_read` / `updated`, `data: ReadReceiptDto` | Người thuê đọc: `ws:{W}:chat`. Khu trọ đọc: `user:{tenantId}`, bỏ trống `actorId`, `userId`, `name` |
| Đang nhập | `chat_typing` / `updated`, `data: TypingDto` | Người thuê nhập: `ws:{W}:chat`. Khu trọ nhập: `ws:{W}:chat` + `user:{tenantId}` |

- `chat_message` gửi kèm `data` là ngoại lệ "chat" đã thống nhất ở mục 3.11 `roomee.md`.
- Một lần gửi sinh nhiều tin thì emit từng `chat_message` theo `seq` tăng dần, rồi **một** event `conversation`.
- `emit()` đã tự `.except(X-Socket-Id)`: thiết bị đang gửi dùng `SendMessageResult`, không nhận lại tin của chính mình.

---

## 6. Đặc tả Mobile

### 6.1 Cấu trúc file

```text
lib/
  core/models/conversation_model.dart         # ChatWorkspaceModel, TenantConversationModel, WorkspaceConversationModel, ChatWorkspaceSummaryModel, ConversationFilter
  core/models/chat_message_model.dart         # ChatMessageModel, ListingCardModel, ChatMentionModel, ChatSystemEvent
  core/permission/permission_keys.dart        # + Perm.chatView, Perm.chatReply
  core/realtime/realtime_event.dart           # + RealtimeEntity.conversation, chatMessage
  core/validation/app_validators.dart         # + ValidationConfig.chatMessageMax = 2000
  features/chat/
    data/chat_remote_datasource.dart
    data/chat_repository.dart
    presentation/bloc/chat_badge_cubit.dart                # global, state = int
    presentation/bloc/chat_workspace_summary_cubit.dart    # card workspace
    presentation/bloc/conversation_list_bloc.dart          # + event/state, RealtimeListSync
    presentation/bloc/conversation_bloc.dart               # + event/state, tin nhắn của 1 conversation
    presentation/screens/chat_workspace_list_screen.dart   # tab Nhắn tin phía khu trọ
    presentation/screens/conversation_list_screen.dart     # danh sách conversation của 1 workspace
    presentation/screens/tenant_conversation_list_screen.dart
    presentation/screens/conversation_screen.dart          # dùng chung 2 phía
    presentation/widgets/chat_workspace_card.dart
    presentation/widgets/conversation_tile.dart
    presentation/widgets/message_bubble.dart
    presentation/widgets/listing_card_bubble.dart
    presentation/widgets/system_message_tile.dart
    presentation/widgets/chat_composer.dart                # ô nhập + gợi ý mention + thẻ tin chờ gửi
    presentation/widgets/conversation_members_sheet.dart
    chat_navigator.dart                                    # mở conversation từ push / thông báo
```

### 6.2 Lối vào

| Màn | Vị trí | Thay bằng |
|---|---|---|
| `LandlordScreen` (chủ trọ + nhân sự) | Tab index 3, đang là `_buildPlaceholderTab('navMessages', ...)` | `ChatWorkspaceListScreen` |
| `TenantScreen` | Tab index 2, placeholder | `TenantConversationListScreen` |
| `HomeScreen` (người thuê chưa có hợp đồng) | Tab index 1, placeholder | `TenantConversationListScreen` |
| `HomeListingDetailScreen._handleMessage` | Đang `showInfo(listingMessageComingSoon)` | Mở `ConversationScreen` với `listingId` |

Route mới trong `AppRoutes`: `chatWorkspaceConversations` (extra `{'workspaceId', 'workspaceName'?, 'filter'?}`) và `conversation` (extra `{'conversationId'?, 'workspaceId'?, 'listingId'?}`). Route phía khu trọ truyền `workspaceId` để `permissionRedirect` kiểm tra như các màn khác.

### 6.3 Phía khu trọ

**`ChatWorkspaceListScreen`**

- `ChatWorkspaceSummaryCubit` gọi `GET /chat/workspaces`. Nghe socket `conversation` / `chat_message` qua `RefreshCoalescer` để làm mới.
- **Ô tìm kiếm** (`AppTextField`) + **chip lọc nhanh** (`ChoiceChip` cuộn ngang: Tất cả / Chờ phản hồi / Nhắc đến tôi / Chưa đọc). Tìm theo tên hoặc mã workspace, bỏ dấu (`FunctionHelper.stripDiacritics`), không phân biệt hoa thường. Lọc hoàn toàn ở client trên danh sách đã tải. Không có kết quả → `AppEmptyState` với `chatSearchEmpty`. Phần này cố định khi cuộn; ô tìm kiếm hiện khi có từ 5 khu trọ, chip hiện khi có từ 2.
- Mỗi `ChatWorkspaceCard` (D18): `AppAvatar` (icon + màu workspace), tên (in đậm khi có chưa đọc) kèm mã chữ xám, thời gian tin cuối (`formatTimeOrDate`), dòng xem trước tin cuối có tên người gửi kể cả người thuê (`ChatFormatter.workspaceCardPreview`). Bên phải là số đỏ `attention`; có chưa đọc nhưng `attention = 0` thì chỉ hiện chấm. Dòng dưới "3 chờ phản hồi · 1 nhắc đến bạn" chỉ hiện khi > 0, không bấm riêng. Chưa có tin → `chatWorkspaceNoMessage`. Bấm vào card → danh sách, giữ chip lọc đang chọn.
- Không có workspace nào có `chat.view` → trạng thái trống.

**`ConversationListScreen`**

- Bộ lọc `ChoiceChip` cuộn ngang (4 nhãn dài không vừa một hàng cố định của `AppSegmentedSelect`): Tất cả / Chờ phản hồi / Nhắc đến tôi / Chưa đọc. Ô tìm theo tên người thuê.
- `RealtimeListSync<WorkspaceConversationModel>`, `shouldHandle: (e) => e.workspaceId == workspaceId`.
- `ConversationTile`: avatar người thuê, tên, xem trước tin cuối, thời gian, chấm chưa đọc, nhãn "Chờ phản hồi", biểu tượng `@` khi `mentionedMe`, biểu tượng ghim khi `isPinned`. Nhấn giữ mở menu Ghim / Bỏ ghim (dùng chung với phía người thuê).

### 6.4 Phía người thuê

- `TenantConversationListScreen`: `RealtimeListSync<TenantConversationModel>`. Mỗi dòng có avatar workspace, tên workspace, xem trước, thời gian, chấm chưa đọc. Workspace đã xoá thì làm mờ. Ghim như phía khu trọ (mục 6.3).
- Mở từ tin đăng: `GET /chat/listings/:listingId/conversation`.
  - Có conversation → tải tin như bình thường.
  - Chưa có → màn trống kèm tên workspace.
  - `attachListing = true` → hiện thẻ tin chờ phía trên ô nhập, có nút bỏ.
  - Gửi tin đầu tiên của lượt này: chưa có conversation thì gọi `POST /chat/listings/:listingId/messages`. Đã có thì gọi `POST /chat/conversations/:id/messages` kèm `listingId` nếu thẻ còn đó.

### 6.5 `ConversationScreen` (dùng chung)

- Tham số: `side` (`tenant` / `workspace`), `conversationId?`, `workspaceId?`, `listingId?`.
- `ConversationBloc`:
  - Tải trang đầu, cuộn lên thì tải thêm bằng `before = seq` nhỏ nhất. `ListView(reverse: true)`.
  - Gửi: sinh `clientId` (uuid), thêm tin tạm trạng thái "đang gửi", thay bằng `SendMessageResult.messages` khi xong. Lỗi thì đánh dấu "gửi lỗi", bấm vào để gửi lại **cùng `clientId`**.
  - Nghe socket `chat_message` có `data.conversationId` trùng: thêm nếu chưa có `id`, **chèn đúng vị trí theo `seq`** (không mặc định thêm cuối). Commit đã tuần tự nhờ khoá, nhưng emit sau commit vẫn có thể tới lệch thứ tự vài mili giây. Nghe `conversation` trùng `id`: tải lại header (thành viên). `onResync`: tải lại trang mới nhất rồi gộp theo `id`.
  - Đánh dấu đã đọc: khi mở màn, khi có tin mới lúc đang mở, khi app resume. Gộp trong 1 giây, gửi `seq` lớn nhất đang có.
  - Hủy subscription trong `close()`.
- Hiển thị theo mục 3.5 và 3.6. `MessageBubble` thay token mention bằng `@Chủ trọ` / `@<tên>` (màu nhấn), token không có trong `mentions` thì giữ nguyên.
- `ListingCardBubble`: ảnh, tiêu đề, giá (`FunctionHelper.formatCurrency`), diện tích. Bấm → `GET` chi tiết tin công khai. Lỗi `404` thì `AppNotification.showWarning(t('chatListingUnavailable'))`.
- Thanh dưới cùng (phía khu trọ, đọc `PermissionCubit`):
  - Chủ trọ, hoặc thành viên thực tế → `ChatComposer`.
  - Có `chat.reply`, chưa tham gia → `AppButton` "Tham gia" (`POST /join`, khoá màn bằng `LoadingScreen`).
  - Chỉ `chat.view` → dòng chữ "Bạn chỉ có quyền xem cuộc trò chuyện này".
- Phía người thuê: workspace đã xoá → `AppBanner(type: warning)` "Khu trọ đã ngưng hoạt động", ẩn composer.
- AppBar phía khu trọ có nút mở `ConversationMembersSheet`: danh sách thành viên, nhãn "Chủ trọ" / "Được giao". Chủ trọ thấy nút gỡ (có hộp xác nhận). Thành viên `self` thấy "Rời cuộc trò chuyện" (`canLeave`).

### 6.6 `ChatComposer` và mention

- Validate bằng `Validators.compose([Validators.required(), Validators.maxLength(ValidationConfig.chatMessageMax)])`. Nút gửi tắt khi trống.
- Gõ `@` → bảng gợi ý từ `GET /:id/mentionables` (tải 1 lần khi mở màn, tải lại khi nhận event `conversation`). Lọc theo chữ gõ sau `@`, bỏ dấu bằng `stripDiacritics`.
- Chọn một người → chèn `@<tên>` thành **một khối nguyên tử**: xoá lùi là xoá cả khối. Composer giữ danh sách `(start, end, userId)` và dịch vị trí khi văn bản đổi. Lúc gửi thì thay từng khối bằng `@[userId]`.
- Phía người thuê không có gợi ý mention.

### 6.7 Badge, push, mở từ thông báo

- `ChatBadgeCubit` global trong `main.dart`, cùng khuôn `NotificationBadgeCubit`: `load()` khi `Authenticated`, `clear()` khi `Unauthenticated`, `refresh()` khi resume, nghe socket `conversation` / `chat_message` qua `RefreshCoalescer`, nghe `onResync`.
- Widget đọc qua `chatBadgeCubitOf(context)` (thiếu provider thì `null`), nên **widget test không bắt buộc cung cấp cubit này**.
- Badge trên tab Nhắn tin của cả 3 màn ở mục 6.2, dùng `Badge(...)` như badge tab Menu.
- `PushService`:
  - `onMessage` với `data.type == "chat.message"`: nếu `ConversationScreen` đang mở đúng `conversationId` thì **không** hiện local notification. Lưu id conversation đang mở ở một biến tĩnh, gán trong `initState`, xoá trong `dispose`.
  - Bấm push `chat.message` → `ChatNavigator.openConversation(conversationId, workspaceId)`: phía khu trọ thì kiểm tra quyền và chuyển workspace giống `NotificationNavigator.open` rồi `push` màn chat.
- `notification_navigator.dart`: thêm `'chat.mention'` vào `notificationRoutes`, mở `ConversationScreen` với `entityId` là `conversationId`.

### 6.8 i18n Mobile (thêm vào `vi.json` / `en.json`)

`chatTitle`, `chatEmpty`, `chatWorkspaceEmpty`, `chatWorkspaceSearchHint`, `chatWorkspaceNoMessage`, `chatCounterTotal`, `chatSummaryAwaiting`, `chatSummaryMentioned`, `chatFilterAll`, `chatFilterAwaiting`, `chatFilterMentioned`, `chatFilterUnread`, `chatSearchHint`, `chatSearchEmpty`, `chatInputHint`, `chatJoin`, `chatJoinSuccess`, `chatViewOnly`, `chatLeave`, `chatLeaveConfirm`, `chatRemoveMember`, `chatRemoveMemberConfirm`, `chatMembers`, `chatOwnerBadge`, `chatAssignedBadge`, `chatMentionOwner`, `chatUnnamedTenant`, `chatSystemJoined`, `chatSystemJoinedTenant`, `chatSystemAdded`, `chatSystemLeft`, `chatSystemRemoved`, `chatSendFailed`, `chatRetry`, `chatListingCard`, `chatListingUnavailable`, `chatWorkspaceInactive`, `chatAwaitingLabel`, `chatPinConversation`, `chatUnpinConversation`.

`listingMessageComingSoon` thôi dùng sau cụm 3: xoá key này cùng lúc với đoạn code gọi nó.

---

## 7. Dữ liệu mẫu xuyên suốt

### 7.1 Bối cảnh

| User | Vai trò | Quyền chat tại Nhà trọ A (`NTA`) |
|---|---|---|
| Hùng | Chủ trọ, sở hữu Nhà trọ A và Nhà trọ B | Toàn quyền |
| Lan | Nhân sự Nhà trọ A, vai trò "CSKH" | `chat.view`, `chat.reply` |
| Minh | Nhân sự Nhà trọ A, vai trò "Kế toán" | `chat.view` |
| Tuấn | Nhân sự Nhà trọ B, vai trò tạm "CSKH" tại A đến 31/12 | `chat.view`, `chat.reply` |
| Toàn | Người thuê | — |

### 7.2 Diễn biến

| # | Sự kiện | Thành viên thực tế | `awaitingReply` | Push |
|---|---|---|---|---|
| 1 | Toàn mở tin đăng phòng 101 của Nhà trọ A, bấm "Tin nhắn", gửi "Phòng còn không ạ?" | — | true | Lan, Tuấn ("Có tin nhắn mới từ Toàn"). Hùng không, Minh không |
| 2 | Lan bấm Tham gia | Lan (`self`) | true | — |
| 3 | Lan gửi "Còn bạn nhé" | Lan | false | Toàn |
| 4 | Toàn hỏi "Giảm giá được không?" | Lan | true | Lan |
| 5 | Lan gửi "@chutro anh duyệt giúp em" | Lan | false | Toàn (tin nhắn), Hùng (thông báo mention) |
| 6 | Hùng gửi "Giảm 200k nhé. @Tuấn theo dõi giúp anh" | Lan, Hùng, Tuấn (`assigned`) | false | Toàn (tin nhắn), Tuấn (thông báo mention) |
| 7 | Lan rời | Hùng, Tuấn | false | — |
| 8 | Toàn gửi "Cảm ơn ạ" | Hùng, Tuấn | true | Hùng, Tuấn |
| 9 | Tuấn bấm Rời | Bị chặn `403 chat.cannotLeave` (`assigned`) | — | — |
| 10 | Vai trò tạm của Tuấn hết hạn | Hùng | true | — |

Người thuê Toàn thấy: thẻ tin đăng, các tin văn bản, "Lan · Nhà trọ A đã tham gia hỗ trợ" (bước 2), "Tuấn · Nhà trọ A đã tham gia hỗ trợ" (bước 6). Toàn **không** thấy "Chủ trọ đã thêm Tuấn" và "Lan đã rời cuộc trò chuyện".

Card Nhà trọ A của Minh (chỉ xem) sau bước 8: Tổng 1, Chờ phản hồi 1, Nhắc đến tôi 0, Chưa đọc 1, Cần chú ý 0 → **không có badge**.

---

## 8. Lộ trình triển khai theo cụm

### Cụm 1: Dữ liệu + quyền + room realtime

| Bước | Việc | Verify |
|---|---|---|
| 1.1 | 5 entity, migration `AddChat` | `migration:run` chạy được, có đủ index và cột identity |
| 1.2 | `chat` vào `PERMISSION_CATALOG`, key `permission.modules.chat`, `permission.actions.reply`, `Perm.chatView/chatReply` phía mobile | Form vai trò trên app có module "Nhắn tin" với "Xem", "Trả lời" |
| 1.3 | `RealtimeEntity` 2 phía, `resolveRooms` thêm `ws:{W}:chat` | Lan đăng nhập → socket vào `ws:{A}:chat`. Thu hồi `chat.view` → socket tự rời room |
| 1.4 | Repository + `RoleAssignmentRepository.findActiveUserIdsByWorkspace` | `npm run typecheck` |

### Cụm 2: API gửi / đọc 2 phía + thành viên + realtime

| Bước | Việc | Verify |
|---|---|---|
| 2.1 | `ChatService.sendMessage` (mục 5.7, chưa có mention), API người thuê (mục 5.3) | Postman: bước 1 mục 7.2 tạo đúng 1 conversation, thẻ tin đăng + tin văn bản, `seq` tăng dần |
| 2.2 | Chống trùng `clientId` + khoá `FOR UPDATE` (bước a1, a2) | Gửi lại cùng `clientId` → trả đúng tin cũ, không thêm dòng. Bắn song song 2 request cùng `clientId` → 1 dòng, không có `500`. Bắn song song 20 tin từ 2 tài khoản vào 1 conversation → trên DB, mỗi transaction chỉ bắt đầu INSERT sau khi transaction trước của cùng conversation đã commit (log thời điểm lấy khoá và commit) |
| 2.3 | API phía khu trọ (mục 5.4): danh sách + 4 bộ lọc, chi tiết, tin nhắn, gửi, read | Lan chưa tham gia gửi → `403 chat.notMember`. Minh gọi `POST /join` → `403` |
| 2.4 | Join / leave / remove + tin hệ thống | Chạy bước 2, 7, 9 mục 7.2. API người thuê không trả tin `internal` |
| 2.5 | `GET /chat/workspaces`, `GET /chat/badge` | Số liệu khớp đoạn cuối mục 7.2 |
| 2.6 | Emit realtime (mục 5.10) | 2 socket: Toàn nhận tin `all`, không nhận tin `internal`. Người gửi không nhận lại tin của mình |
| 2.7 | Workspace xoá mềm | Toàn vẫn `GET` được, `POST` → `409 chat.workspaceInactive` |

### Cụm 3: Mobile phía người thuê

| Bước | Việc | Verify |
|---|---|---|
| 3.1 | Model, datasource, repository | `flutter analyze` |
| 3.2 | `ConversationScreen` (side `tenant`), `ConversationBloc`, gửi / gửi lại / tải thêm | Gửi được; tắt mạng rồi gửi → "gửi lỗi" → bật mạng bấm gửi lại → không trùng |
| 3.3 | Mở từ tin đăng + thẻ tin chờ (`_handleMessage`) | Lần đầu có thẻ; vào lại từ cùng tin đăng → không có thẻ; từ tin khác → có thẻ |
| 3.4 | `TenantConversationListScreen` thay placeholder ở `TenantScreen`, `HomeScreen` | Danh sách cập nhật realtime khi khu trọ trả lời |
| 3.5 | Banner workspace đã xoá | Ẩn ô nhập, hiện banner |

### Cụm 4: Mobile phía khu trọ

| Bước | Việc | Verify |
|---|---|---|
| 4.1 | `ChatWorkspaceListScreen` + `ChatWorkspaceSummaryCubit` thay placeholder tab 3 `LandlordScreen` | Hùng thấy A và B. Tuấn thấy A (vai trò tạm) và B. Minh thấy A |
| 4.2 | `ConversationListScreen` + bộ lọc + tìm kiếm | Chọn chip "Chờ phản hồi" rồi bấm card → danh sách đã lọc |
| 4.2a | Tab khu trọ: tìm theo tên/mã, chip lọc nhanh, card kèm tin cuối + số cần chú ý, sắp theo mức chú ý | Gõ "binh dan" ra đúng khu trọ; chọn chip "Chờ phản hồi" chỉ còn khu trọ còn nợ phản hồi |
| 4.3 | `ConversationScreen` side `workspace`: 3 trạng thái thanh dưới, tên "Lan · Nhà trọ A", tin hệ thống | Lan / Minh / Hùng thấy đúng thanh dưới theo mục 6.5 |
| 4.4 | `ConversationMembersSheet`: gỡ, rời | Hùng gỡ Lan → Lan quay về nút Tham gia ngay (realtime) |
| 4.5 | Widget test | `flutter test` pass |

### Cụm 5: Mention

| Bước | Việc | Verify |
|---|---|---|
| 5.1 | Backend: tách token, kiểm tra theo mục 3.2, `message_mentions`, tự thêm `assigned`, `GET /mentionables` | Bước 5, 6 mục 7.2. Lan mention Minh → `400 chat.invalidMention` |
| 5.2 | `chat.mention` vào catalog + locale, gọi `notify()` sau commit | Hùng nhận 1 dòng trong trung tâm thông báo, bấm vào mở đúng conversation |
| 5.3 | Mobile: gợi ý mention, khối nguyên tử, hiển thị token | Xoá lùi xoá cả khối; tên người được nhắc đổi thì tin cũ hiện tên mới |
| 5.4 | Bộ đếm "Nhắc đến tôi" | Hùng mở conversation → bộ đếm về 0 |

### Cụm 6: Push chat + badge tab

| Bước | Việc | Verify |
|---|---|---|
| 6.1 | `ChatQueue` + `ChatWorker`, `PushService` thêm `tag` | Bước 1 mục 7.2: chỉ Lan, Tuấn nhận push |
| 6.2 | Người nhận theo mục 3.8 | Chạy lại bước 3, 4, 8 mục 7.2 |
| 6.3 | Mobile: bỏ popup khi đang mở đúng conversation, bấm push mở đúng màn (3 trạng thái app) | Gửi 5 tin liền → thanh thông báo chỉ có 1 dòng |
| 6.4 | `ChatBadgeCubit` + badge 3 màn | Minh không có badge, Lan có badge sau bước 4 |

---

## 9. Rủi ro & lưu ý

| # | Rủi ro | Cách xử lý |
|---|---|---|
| R1 | Các tin trong cùng transaction trùng `createdAt` → sai thứ tự | Sắp và phân trang theo `seq` (D12) |
| R2 | `NotificationWorker.resolveWorkspaceUsers` hiện chỉ lấy chủ trọ + `workspace_staffs`, **bỏ sót** người có vai trò tạm từ workspace khác. Thông báo `staff.created` đang không tới những người này | Push chat dùng ứng viên đầy đủ (mục 5.8). Lỗ hổng của notification là việc riêng, **chưa sửa trong plan này** |
| R3 | Bộ đếm và "Cần chú ý" tính lúc đọc, có lọc quyền theo từng người | Đủ nhanh ở quy mô một khu trọ (quyền đọc qua cache `perm:{userId}`). Chậm thì cache `GET /chat/workspaces` theo user, xoá khi có event |
| R3a | `GET /chat/workspaces` chạy thêm 1 query `distinctOn` (tin cuối mỗi workspace) + 1 `findByIds` để dựng `lastMessage` | Chỉ 1 dòng mỗi workspace; chậm nữa thì gộp vào phiên bản cache `GET /chat/workspaces` ở R3 |
| R4 | Ô nhập mention trong Flutter dễ lỗi vị trí khi sửa văn bản | Khối nguyên tử (mục 6.6). Có widget test riêng cho composer |
| R5 | Nội dung tin hiện trên màn hình khóa | Chấp nhận với chat. Push "chưa ai tham gia" chỉ có tên người thuê. Tuỳ chọn ẩn nội dung để sau |
| R6 | Redis/BullMQ sập đúng lúc enqueue push → mất push | Như R2 của notification: chấp nhận. Tin vẫn còn, realtime và badge vẫn đúng |
| R7 | Người thuê spam tin | `chatSendRateLimiter` 30 tin/phút. Chặn người thuê để sau |
| R8 | Tin của người dùng đã bị khoá (`isActive = false`) | Vẫn hiện tên (join `users`), không ảnh hưởng |
| R9 | Mobile cũ nhận entity realtime lạ | `RealtimeListSync` bỏ qua entity không đăng ký |
| R10 | Widget test vỡ vì thiếu provider | `chatBadgeCubitOf(context)` trả `null` khi thiếu. Test `LandlordScreen` vẫn cung cấp `ActiveWorkspaceCubit` như cũ |
| R11 | Identity cấp `seq` lúc INSERT, không phải lúc commit. Hai người gửi cùng lúc vào một conversation: tin `seq` 10 commit sau tin 11 → người đã đọc tới 11 bị tính là đã đọc tin 10 dù chưa thấy, tin 10 chen lên trên tin 11 | Khoá dòng conversation `FOR UPDATE` ở đầu mọi transaction ghi tin (mục 5.7 bước a1). Trong một conversation, thứ tự `seq` trùng thứ tự commit. Các conversation khác không chờ nhau |

---

## 10. Để sau

| Hạng mục | Điểm nối sẵn có |
|---|---|
| Hậu tố "Phòng 1A" | Thêm join hợp đồng khi dựng `WorkspaceConversationDto.tenant`. Không sửa dữ liệu chat |
| Sửa tin | Thêm `editedAt` cho `messages` + event `chat_message` / `updated` (đã dùng cho thu hồi) |
| Tắt thông báo theo conversation | Cột `mutedAt` trong `conversation_reads` (hoặc bảng riêng), worker lọc khi tìm người nhận |
| Chat nội bộ | Xem [internal-chat-plan.md](internal-chat-plan.md) |

---

## 11. Checklist cuối mỗi cụm

- [ ] Đúng phạm vi cụm, không thêm ngoài plan.
- [ ] Backend: `npm run typecheck` pass. Query dùng `createQueryBuilder` (trừ `findOneBy` đơn giản). Response qua `CustomResponse`. Lỗi nghiệp vụ dùng `AppError` + key `chat.*` đủ 2 file locale.
- [ ] Emit realtime và enqueue **sau commit**.
- [ ] Mobile: `flutter analyze` và `flutter test` pass. Dùng widget Design System (`AppAvatar`, `AppBadge`, `AppBanner`, `AppButton`, `AppSegmentedSelect`, `AppNotification`, `LoadingScreen`). Chuỗi hiển thị qua `t(...)`, đủ `vi.json` và `en.json`.
- [ ] Bloc tạo cục bộ truyền `realtimeClient: realtimeClientOf(context)`, hủy subscription trong `close()`.
- [ ] Model dùng chung đặt tại `lib/core/models/`; mọi chuỗi hiển thị thêm mới có đủ `vi.json` và `en.json` (ví dụ `chatWorkspaceSearchHint`, `chatWorkspaceNoMessage`).
- [ ] Có migration khi đổi schema.
- [ ] Verify theo bảng của cụm, đối chiếu với mục 7.2.
