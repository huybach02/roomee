# Quy chuẩn Flow JSON (`docs/flows/*.flow.json`)

Mỗi file `docs/flows/<tên-luồng>.flow.json` mô tả **một luồng nghiệp vụ** (hoặc nhóm kịch bản liên quan của một module) để mở xem trực quan bằng `tools/flow-viewer`.

Mục tiêu cốt lõi: **giúp người đọc hiểu bức tranh tổng thể (đồ thị 2D phân tầng, rẽ nhánh, song song) đồng thời soi rõ dữ liệu biến đổi ra sao trước → trong → sau từng method**, gắn liền với dòng code thật trong repo.

---

## 1. Cách chạy Viewer & kiểm tra

```bash
# Mở giao diện xem luồng (mặc định http://127.0.0.1:4310)
node tools/flow-viewer/server.mjs

# Kiểm tra tất cả file docs/flows/*.flow.json (cú pháp, liên kết node/edge, khớp dòng code thật)
node tools/flow-viewer/server.mjs --check
```

---

## 2. Cấu trúc file `*.flow.json`

```json
{
  "version": "1.0",
  "id": "chat-send",
  "category": "feature",
  "title": "Luồng gửi tin nhắn Chat",
  "subtitle": "Từ nút Gửi trên Flutter qua Backend, Postgres, Socket.io tới BullMQ/FCM",
  "module": "chat",
  "cast": [
    { "id": "toan", "name": "Toàn", "role": "Khách thuê phòng", "theme": "sender" },
    { "id": "lan", "name": "Lan", "role": "Nhân sự Nhà trọ A", "theme": "receiver" }
  ],
  "lanes": [
    { "id": "mobile-ui", "title": "Mobile UI", "subtitle": "Flutter Screen", "theme": "sender" },
    { "id": "mobile-logic", "title": "Mobile Logic", "subtitle": "BLoC / Repo / Dio", "theme": "sender" },
    { "id": "backend-entry", "title": "Backend Entry", "subtitle": "Middleware / Controller", "theme": "server" },
    { "id": "backend-core", "title": "Backend Core", "subtitle": "Service / Transaction", "theme": "server" },
    { "id": "infra", "title": "Storage & Async", "subtitle": "Postgres / Socket / Queue", "theme": "infra" },
    { "id": "receiver", "title": "Máy người nhận", "subtitle": "Socket / BLoC / FCM", "theme": "receiver" }
  ],
  "nodes": [ /* danh sách node */ ],
  "edges": [ /* danh sách đường nối */ ],
  "scenarios": [ /* danh sách kịch bản chạy từng bước */ ]
}
```

### 2.1 `lanes` (Các tầng kiến trúc)
- Mỗi lane là một dải ngang (swimlane) theo thứ tự từ trên xuống dưới.
- `theme`: `"sender"` | `"server"` | `"infra"` | `"receiver"` | `"accent"` | `"error"`.

### 2.2 `nodes` (Mỗi method hoặc bước xử lý)
```json
{
  "id": "svc-send-tx",
  "lane": "backend-core",
  "col": 1,
  "row": 0,
  "title": "Giao dịch lưu tin & cập nhật bìa",
  "symbol": "ChatMessageService.sendMessage",
  "kind": "service",
  "summary": "Tóm tắt 1–2 câu dễ hiểu về mục đích của bước này.",
  "analogy": "Ví dụ đời thực ngắn gọn (không bắt buộc).",
  "miniIO": { "in": "dto + actor", "out": "savedMsg + rooms" },
  "codeRef": {
    "file": "_backend/src/modules/chat/chatMessageService.ts",
    "startLine": 120,
    "endLine": 165,
    "anchor": "AppDataSource.transaction"
  },
  "dataFlow": {
    "before": {
      "label": "Dữ liệu trước khi vào method",
      "data": { "content": "Phòng còn không ạ?", "clientId": "d1..." }
    },
    "steps": [
      {
        "title": "Khóa hàng conversation & cấp số seq",
        "detail": "Khóa row cuộc trò chuyện để 2 tin nhắn song song không bị trùng số thứ tự seq.",
        "lines": [128, 136],
        "diff": [
          { "op": "add", "path": "message.seq", "value": "102" },
          { "op": "change", "path": "conversation.awaitingReply", "from": false, "to": true },
          { "op": "remove", "path": "draft.tempId", "value": "tmp-1" }
        ]
      }
    ],
    "after": {
      "label": "Kết quả sau khi method hoàn thành",
      "data": { "id": "msg-102", "seq": "102", "visibility": "all" },
      "sideEffects": [
        "DB: INSERT messages (seq=102)",
        "DB: UPDATE conversations.lastMessageSeq = 102"
      ]
    }
  },
  "scenarioOverrides": {
    "internal-note": {
      "summary": "Mô tả riêng cho kịch bản ghi chú nội bộ...",
      "dataFlow": { /* có thể ghi đè before / steps / after cho kịch bản này */ }
    }
  }
}
```

- `col` (0, 1, 2...): vị trí theo chiều ngang trong cùng `lane` (dùng để đặt các nhánh song song hoặc nhánh rẽ cạnh nhau).
- `row` (mặc định `0`): hàng phụ bên trong cùng `lane` nếu lane đó có nhiều tầng con.
- `kind`: `"ui"` | `"bloc"` | `"api"` | `"middleware"` | `"controller"` | `"service"` | `"db"` | `"realtime"` | `"queue"` | `"receiver"` | `"decision"` | `"error"`.
- `codeRef`: **trỏ trực tiếp file thật trong repo**, không copy cứng code vào JSON. `anchor` là một chuỗi đặc trưng có thật trong khoảng `[startLine, endLine]` để server tự kiểm tra xem code có bị sửa lệch dòng hay không.
- `configItems` (không bắt buộc — rất hữu ích cho flow `category: "setup"`): mảng `{ key, default?, required?, desc }` mô tả các biến `.env` hoặc hằng số cấu hình tác động tới node đó.
- `diff[].op`: `"add"` (xanh), `"change"` (vàng), `"remove"` (đỏ), `"keep"` (xám trung tính).

### 2.3 `edges` (Đường truyền dữ liệu & Cầu nối Reference giữa 2 node)
```json
{
  "id": "e-http-post",
  "from": "bloc-deliver",
  "to": "be-gate",
  "label": "HTTP POST",
  "kind": "sync",
  "description": "Gửi yêu cầu HTTP kèm access token và header X-Socket-Id.",
  "payload": {
    "headers": { "Authorization": "Bearer ...", "X-Socket-Id": "sock-toan-1" },
    "body": { "content": "Phòng còn không ạ?", "clientId": "d1..." }
  },
  "ref": {
    "mechanism": "http",
    "mechanismLabel": "HTTP POST Route",
    "callSite": {
      "file": "lib/features/chat/presentation/bloc/conversation_bloc.dart",
      "line": 712,
      "code": "await _repository.sendFromListing(_listingId!, ...)",
      "anchor": "_repository.sendFromListing("
    },
    "via": "POST /api/v1/chat/listings/:listingId/messages → chatRoutes.ts:40",
    "target": {
      "file": "_backend/src/modules/chat/chatController.ts",
      "line": 318,
      "symbol": "ChatController.sendFromListing",
      "anchor": "public sendFromListing = async"
    },
    "bindings": [
      { "arg": "_listingId!", "param": "req.params.listingId", "sample": "\"1500...0101\"" },
      { "arg": "message.content", "param": "req.body.content", "sample": "\"Phòng còn không ạ?\"" }
    ]
  }
}
```
- `kind`: `"sync"` (gọi đồng bộ / HTTP) | `"async"` (socket / queue nền) | `"parallel"` (tách nhánh song song) | `"branch"` (rẽ nhánh điều kiện) | `"error"` (nhánh lỗi / retry) | `"return"` (phản hồi ngược lại).
- `ref` (khuyến nghị mạnh): mô tả chính xác **hàm A reference sang hàm B bằng cơ chế nào**, tại dòng code nào (`callSite.line` → dây nối trên Canvas mọc ra từ đúng dòng đó!), đi qua cầu nối gì (`via`), chữ ký hàm đích (`target`), và **ánh xạ tham số** (`bindings`: đối số bên gọi → tham số bên nhận).
  - `ref.mechanism`: `"direct"` | `"di"` | `"callback"` | `"bloc_event"` | `"http"` | `"socket"` | `"queue"` | `"sql"`.

### 2.4 `scenarios` (Kịch bản chạy từng bước)
```json
{
  "id": "happy-path",
  "title": "Gửi tin mới thành công",
  "description": "Toàn mở chat từ tin đăng P.101 và gửi câu hỏi đầu tiên.",
  "steps": [
    { "nodeId": "ui-send", "note": "Toàn bấm nút gửi" },
    { "nodeId": "bloc-optimistic", "viaEdge": "e-ui-bloc", "note": "BLoC hiện ngay bong bóng chờ" }
  ]
}
```
- `viaEdge` (không bắt buộc): ID cạnh nối đi vào `nodeId` ở bước này (hoặc mảng cạnh `viaEdges` nếu bước đó đi qua nhiều cạnh).

---

## 3. Quy tắc cho AI Agent khi sinh file `*.flow.json`

1. **Đọc code thật trước khi viết:** mọi `codeRef.file`, `startLine`, `endLine`, `anchor` và `steps[].lines` phải lấy chính xác từ file hiện có trong repo (không đoán số dòng).
2. **Dữ liệu minh họa nhất quán:** chọn 1 bộ nhân vật/dữ liệu cụ thể (ví dụ Toàn, Lan, Hùng, Nhà trọ A) xuyên suốt tất cả các node để người đọc thấy rõ *cùng một cục data đó* biến đổi từng bước qua các hàm như thế nào.
3. **Làm rõ rẽ nhánh & song song:** tách riêng các nhánh song song (ví dụ DB / Socket / BullMQ) sang các `col` cạnh nhau trong cùng `lane` thay vì xếp dọc thành một hàng thẳng.
4. **Quy tắc tổ chức Config & Setup (không trộn Wire-time với Run-time):**
   - **Hạ tầng dùng chung toàn hệ thống** (Postgres, Redis, Auth, Permission chung, Realtime chung) đặt ở các file `setup-*.flow.json` riêng với `"category": "setup"`.
   - **Mọi module nghiệp vụ (bắt buộc):** luôn gắn `configItems` trực tiếp vào đúng các node chịu ảnh hưởng bởi hằng số / rate-limit / validation / env (ví dụ `chatSendRateLimiter`, `chatImagesMax`, `CHAT_PUSH_PREVIEW_LENGTH`).
   - **Module đơn giản** (chỉ CRUD REST + 1–2 màn hình): chỉ cần flow nghiệp vụ + `configItems`, không tạo file setup thừa.
   - **Module lớn có hạ tầng riêng** (có Queue/Worker riêng, Socket room riêng, nhiều bảng DB, Global Cubit như `chat`, `notification`, `listing`): tách riêng 1 file `setup-<module>.flow.json` (`"category": "setup"`) để mô tả toàn bộ điểm cắm của module đó, không nhồi node setup vào canvas luồng runtime.
5. **Kiểm chứng bắt buộc:** sau khi tạo/cập nhật file `*.flow.json`, luôn chạy `node tools/flow-viewer/server.mjs --check` và đảm bảo kết quả `0 errors`, `0 warnings`.
