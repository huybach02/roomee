import type { Algorithm } from "jsonwebtoken";

export const DEFAULT_PORT = 5000;
export const NODE_ENV = process.env.NODE_ENV || "development";
export const API_PREFIX = process.env.API_PREFIX || "/api/v1";
export const TTL_OTP_SECONDS = 600; // 10 phút
export const OTP_EXPIRES_IN_MINUTES = Math.floor(TTL_OTP_SECONDS / 60);
export const MAX_OTP_ATTEMPTS = 5; // Tối đa 5 lần thử sai mã OTP
export const MAX_LOGIN_ATTEMPTS = 5; // Tối đa 5 lần đăng nhập sai
export const LOGIN_LOCKOUT_SECONDS = 900; // Khóa tạm thời 15 phút
export const LOGIN_LOCKOUT_MINUTES = Math.floor(LOGIN_LOCKOUT_SECONDS / 60);

export const ACCESS_TOKEN_EXPIRES_IN = "15m";
export const TTL_ACCESS_TOKEN_SECONDS = 900; // 15 phút
export const REFRESH_TOKEN_EXPIRES_IN_DAYS = 7;
export const TTL_REFRESH_TOKEN_SECONDS = 7 * 24 * 3600; // 7 ngày
export const REFRESH_TOKEN_GRACE_PERIOD_MS = 15000; // 15 giây Grace Period cho xoay vòng Refresh Token (chống rớt mạng mobile)
export const PASSWORD_RESET_TOKEN_TTL_SECONDS = 900; // 15 phút cho token đặt lại / thiết lập mật khẩu

export const JWT_ALGORITHM: Algorithm = "HS256";
export const JWT_ALLOWED_ALGORITHMS: Algorithm[] = [JWT_ALGORITHM];

export enum UserRole {
  LANDLORD = "landlord", // Chủ trọ
  STAFF = "staff", // Nhân viên
  TENANT = "tenant", // Người thuê
  ADMIN = "admin", // Quản trị viên
}

export enum WorkspaceType {
  RENTED_ROOM = "rented_room", // Phòng trọ
  APARTMENT_MINI_HOUSE = "apartment/mini_house", // Căn hộ / Nhà nguyên căn / Chung cư mini
  DORMITORY = "dormitory", // Ký túc xá
}

export enum StaffEmploymentStatus {
  PROBATION = "probation", // Thử việc
  ACTIVE = "active", // Đang làm việc
  ON_LEAVE = "on_leave", // Tạm nghỉ
}

export enum RoomStatus {
  AVAILABLE = "available", // Phòng trống
  OCCUPIED = "occupied", // Đang có người thuê
  MAINTENANCE = "maintenance", // Đang sửa chữa
  INACTIVE = "inactive", // Ngưng sử dụng
}

export enum ServiceFeeChargeType {
  BY_METER = "by_meter", // Theo chỉ số đồng hồ (kWh, m³…)
  BY_QUANTITY = "by_quantity", // Theo số lượng (xe, bình, lượt…)
  PER_PERSON = "per_person", // Theo đầu người (người/tháng)
  PER_ROOM = "per_room", // Theo phòng (phòng/tháng)
}

export enum AmenityCategory {
  IN_ROOM = "in_room", // Trong phòng
  BUILDING = "building", // Tòa nhà / khu trọ
  SURROUNDING = "surrounding", // Xung quanh
}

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

export enum ListingDisplayState {
  VISIBLE = "visible", // Đang hiển thị
  DRAFT = "draft", // Nháp
  HIDDEN = "hidden", // Đã ẩn
  ROOM_UNAVAILABLE = "room_unavailable", // Phòng chưa trống và không có ngày trống hợp lệ
  ROOM_INACTIVE = "room_inactive", // Phòng ngưng sử dụng
  WORKSPACE_INACTIVE = "workspace_inactive", // Khu trọ ngưng hoạt động
}

export enum ConversationType {
  TENANT = "tenant", // Người thuê với khu trọ
  INTERNAL_GROUP = "internal_group", // Nhóm chung của khu trọ
  INTERNAL_DIRECT = "internal_direct", // 1-1 giữa hai người trong khu trọ
}

export enum MessageSenderRole {
  TENANT = "tenant", // Người thuê
  STAFF = "staff", // Nhân sự
  LANDLORD = "landlord", // Chủ trọ
  SYSTEM = "system", // Tin hệ thống
}

export enum MessageType {
  TEXT = "text", // Văn bản
  IMAGE = "image", // Ảnh, có thể kèm văn bản
  LISTING = "listing", // Thẻ tin đăng
  SYSTEM = "system", // Tin hệ thống
}

export enum MessageVisibility {
  ALL = "all", // Cả hai phía đều thấy
  INTERNAL = "internal", // Chỉ phía khu trọ thấy
}

export enum ConversationJoinedVia {
  SELF = "self", // Tự tham gia, được rời
  ASSIGNED = "assigned", // Chủ trọ giao, không được rời
}

export const CHAT_MESSAGE_MAX_LENGTH = 2000;
/** Số tin ghim tối đa; tin công khai và ghi chú nội bộ tính riêng, để người thuê không đoán được có ghi chú. */
export const CHAT_MAX_PINS = 3;
/** Số cuộc trò chuyện mỗi người ghim được; phía khu trọ tính riêng từng khu trọ. */
export const CHAT_MAX_PINNED_CONVERSATIONS = 5;
/** Các reaction được phép, khớp với danh sách trên app. */
export const CHAT_REACTIONS = ["👍", "❤️", "😂", "😮", "😢", "🙏"] as const;
/** Quá thời gian này kể từ lúc gửi thì không thu hồi được. */
export const CHAT_RECALL_WINDOW_MINUTES = 15;
/** Loại tin tính vào số tin chưa đọc. */
export const UNREAD_MESSAGE_TYPES = [MessageType.TEXT, MessageType.IMAGE];
export const CHAT_MESSAGES_PAGE_SIZE = 30;
/** Số ký tự nội dung tin hiện trong push. */
export const CHAT_PUSH_PREVIEW_LENGTH = 100;

export const LISTING_TITLE_MAX_LENGTH = 150;
export const LISTING_DESCRIPTION_MAX_LENGTH = 2000;
export const LISTING_PRICE_MAX = 1_000_000_000;
export const LISTING_MIN_LEASE_MONTHS_MAX = 60;
/** Khoảng cách tối thiểu giữa 2 lần đẩy tin. */
export const LISTING_PUSH_COOLDOWN_HOURS = 24;

/**
 * Nguồn sự thật duy nhất: kiểu tính nào cần đơn vị.
 * Hợp đồng dữ liệu với module hóa đơn (số lượng lấy từ đâu):
 * by_meter    → quantity = chỉ số cuối kỳ − đầu kỳ   (bảng meter_readings)
 * by_quantity → quantity = nhập tay mỗi kỳ            (không cộng dồn)
 * per_person  → quantity = số người đang ở của phòng
 * per_room    → quantity = 1
 */
export function serviceFeeRequiresUnit(type: ServiceFeeChargeType): boolean {
  return (
    type === ServiceFeeChargeType.BY_METER ||
    type === ServiceFeeChargeType.BY_QUANTITY
  );
}

/** 4 phí mặc định — seed khi tạo workspace & backfill cho workspace cũ. */
export const DEFAULT_SERVICE_FEES = [
  {
    code: "electricity",
    name: "Tiền điện",
    chargeType: ServiceFeeChargeType.BY_METER,
    unit: "kWh",
  },
  {
    code: "water",
    name: "Tiền nước",
    chargeType: ServiceFeeChargeType.BY_METER,
    unit: "m³",
  },
  {
    code: "wifi",
    name: "Wifi",
    chargeType: ServiceFeeChargeType.PER_ROOM,
    unit: null,
  },
  {
    code: "garbage",
    name: "Phí đổ rác",
    chargeType: ServiceFeeChargeType.PER_ROOM,
    unit: null,
  },
] as const;

/** Giới hạn dữ liệu phí dịch vụ — đồng bộ với `ValidationConfig` phía mobile. */
export const SERVICE_FEE_NAME_MAX_LENGTH = 100;
export const SERVICE_FEE_UNIT_MAX_LENGTH = 20;
export const SERVICE_FEE_NOTE_MAX_LENGTH = 500;
export const SERVICE_FEE_PRICE_MAX = 1_000_000_000;
/** Số phí tối đa của 1 workspace trong 1 lần lưu batch. */
export const SERVICE_FEE_BATCH_MAX_ITEMS = 50;
/** Dung sai so khớp `updatedAt` khi chống ghi đè (timestamptz ↔ ISO ms). */
export const SERVICE_FEE_UPDATED_AT_TOLERANCE_MS = 1000;

/** Giới hạn "Tiện nghi khác" của 1 phòng — đồng bộ với `ValidationConfig` phía mobile. */
export const AMENITY_CUSTOM_NAME_MAX_LENGTH = 100;
export const AMENITY_CUSTOM_MAX_ITEMS = 10;

export const DEFAULT_AMENITIES = [
  // Trong phòng
  {
    code: "wifi",
    name: "WiFi miễn phí",
    nameEn: "Free Wi-Fi",
    icon: "wifi",
    category: AmenityCategory.IN_ROOM,
    sortOrder: 1,
  },
  {
    code: "air_conditioner",
    name: "Điều hòa",
    nameEn: "Air conditioner",
    icon: "snowflake",
    category: AmenityCategory.IN_ROOM,
    sortOrder: 2,
  },
  {
    code: "water_heater",
    name: "Bình nóng lạnh",
    nameEn: "Water heater",
    icon: "fire",
    category: AmenityCategory.IN_ROOM,
    sortOrder: 3,
  },
  {
    code: "washing_machine",
    name: "Máy giặt",
    nameEn: "Washing machine",
    icon: "waves",
    category: AmenityCategory.IN_ROOM,
    sortOrder: 4,
  },
  {
    code: "refrigerator",
    name: "Tủ lạnh",
    nameEn: "Refrigerator",
    icon: "kitchen",
    category: AmenityCategory.IN_ROOM,
    sortOrder: 5,
  },
  {
    code: "cooking_area",
    name: "Khu bếp nấu ăn",
    nameEn: "Cooking area",
    icon: "restaurant",
    category: AmenityCategory.IN_ROOM,
    sortOrder: 6,
  },
  {
    code: "private_toilet",
    name: "Nhà vệ sinh riêng",
    nameEn: "Private bathroom",
    icon: "bathtub",
    category: AmenityCategory.IN_ROOM,
    sortOrder: 7,
  },
  {
    code: "bed",
    name: "Giường nệm",
    nameEn: "Bed & mattress",
    icon: "bed",
    category: AmenityCategory.IN_ROOM,
    sortOrder: 8,
  },
  {
    code: "wardrobe",
    name: "Tủ quần áo",
    nameEn: "Wardrobe",
    icon: "bookmark",
    category: AmenityCategory.IN_ROOM,
    sortOrder: 9,
  },
  {
    code: "table_chairs",
    name: "Bàn ghế",
    nameEn: "Table & chairs",
    icon: "chair",
    category: AmenityCategory.IN_ROOM,
    sortOrder: 10,
  },
  {
    code: "sofa",
    name: "Sofa",
    nameEn: "Sofa",
    icon: "weekend",
    category: AmenityCategory.IN_ROOM,
    sortOrder: 11,
  },
  {
    code: "work_desk",
    name: "Góc làm việc",
    nameEn: "Work desk",
    icon: "work",
    category: AmenityCategory.IN_ROOM,
    sortOrder: 12,
  },
  {
    code: "balcony",
    name: "Ban công",
    nameEn: "Balcony",
    icon: "balcony",
    category: AmenityCategory.IN_ROOM,
    sortOrder: 13,
  },
  {
    code: "window_light",
    name: "Cửa sổ thoáng",
    nameEn: "Natural light",
    icon: "sunny",
    category: AmenityCategory.IN_ROOM,
    sortOrder: 14,
  },
  // Tòa nhà / khu trọ
  {
    code: "elevator",
    name: "Thang máy",
    nameEn: "Elevator",
    icon: "elevator",
    category: AmenityCategory.BUILDING,
    sortOrder: 15,
  },
  {
    code: "motorbike_parking",
    name: "Chỗ để xe máy",
    nameEn: "Motorbike parking",
    icon: "motorbike",
    category: AmenityCategory.BUILDING,
    sortOrder: 16,
  },
  {
    code: "car_parking",
    name: "Chỗ đậu ô tô",
    nameEn: "Car parking",
    icon: "car",
    category: AmenityCategory.BUILDING,
    sortOrder: 17,
  },
  {
    code: "security_camera",
    name: "Camera an ninh",
    nameEn: "Security camera",
    icon: "camera",
    category: AmenityCategory.BUILDING,
    sortOrder: 18,
  },
  {
    code: "security_guard",
    name: "Bảo vệ 24/7",
    nameEn: "24/7 security",
    icon: "shield",
    category: AmenityCategory.BUILDING,
    sortOrder: 19,
  },
  {
    code: "smart_lock",
    name: "Khóa vân tay",
    nameEn: "Smart lock",
    icon: "lock",
    category: AmenityCategory.BUILDING,
    sortOrder: 20,
  },
  {
    code: "flexible_hours",
    name: "Giờ giấc tự do",
    nameEn: "Flexible access hours",
    icon: "key",
    category: AmenityCategory.BUILDING,
    sortOrder: 21,
  },
  {
    code: "housekeeping",
    name: "Dịch vụ dọn phòng",
    nameEn: "Housekeeping",
    icon: "hotel",
    category: AmenityCategory.BUILDING,
    sortOrder: 22,
  },
  {
    code: "clean_water",
    name: "Nước sạch",
    nameEn: "Clean water supply",
    icon: "water",
    category: AmenityCategory.BUILDING,
    sortOrder: 23,
  },
  {
    code: "shared_space",
    name: "Không gian sinh hoạt chung",
    nameEn: "Shared living space",
    icon: "groups",
    category: AmenityCategory.BUILDING,
    sortOrder: 24,
  },
  // Xung quanh
  {
    code: "pet_allowed",
    name: "Cho nuôi thú cưng",
    nameEn: "Pet-friendly",
    icon: "pets",
    category: AmenityCategory.SURROUNDING,
    sortOrder: 25,
  },
  {
    code: "near_market",
    name: "Gần chợ / siêu thị",
    nameEn: "Near market",
    icon: "shopping",
    category: AmenityCategory.SURROUNDING,
    sortOrder: 26,
  },
  {
    code: "near_school",
    name: "Gần trường học",
    nameEn: "Near school",
    icon: "school",
    category: AmenityCategory.SURROUNDING,
    sortOrder: 27,
  },
  {
    code: "near_park",
    name: "Gần công viên",
    nameEn: "Near park",
    icon: "park",
    category: AmenityCategory.SURROUNDING,
    sortOrder: 28,
  },
  {
    code: "green_space",
    name: "Không gian xanh",
    nameEn: "Green space",
    icon: "eco",
    category: AmenityCategory.SURROUNDING,
    sortOrder: 29,
  },
  {
    code: "soundproof",
    name: "Cách âm tốt",
    nameEn: "Soundproof",
    icon: "headphones",
    category: AmenityCategory.SURROUNDING,
    sortOrder: 30,
  },
] as const;

export enum Gender {
  MALE = "male",
  FEMALE = "female",
  OTHER = "other",
}

export const CODE_RESPONSE = {
  NEED_VERIFY_EMAIL: "NEED_VERIFY_EMAIL",
  NEED_SET_PASSWORD: "NEED_SET_PASSWORD",
};

export const WORKSPACE_CODE_MAX_LENGTH = 6;
export const WORKSPACE_CODE_REGEX = /^[A-Z0-9]{1,6}$/;
export const ROOM_CODE_MAX_LENGTH = 20;
export const ROOM_CODE_REGEX = /^[A-Z0-9_-]{1,20}$/;
export const HEX_COLOR_REGEX = /^#[0-9A-Fa-f]{6}$/;

export const WORKSPACE_COLORS = [
  "#092E5D",
  "#ED6B25",
  "#28A745",
  "#17A2B8",
  "#DC3545",
  "#6F42C1",
  "#E83E8C",
  "#FD7E14",
  "#20C997",
  "#0D6EFD",
  "#6610F2",
  "#795548",
  "#009688",
  "#495057",
] as const;

export const WORKSPACE_ICONS = [
  // Nhà ở & Kiến trúc
  "apartment",
  "home",
  "house",
  "domain",
  "business",
  "villa",
  "cottage",
  "holiday_village",
  "cabin",
  "bungalow",
  "chalet",
  "meeting_room",
  "hotel",
  "storefront",
  // Phòng & Tiện nghi
  "bed",
  "king_bed",
  "weekend",
  "chair",
  "kitchen",
  "bathtub",
  "door",
  "balcony",
  "deck",
  "garage",
  "elevator",
  "roofing",
  // Thiên nhiên & Môi trường
  "eco",
  "park",
  "forest",
  "florist",
  "spa",
  "sunny",
  "moon",
  "water",
  "waves",
  "terrain",
  "landscape",
  "pets",
  "snowflake",
  "grass",
  // Biểu tượng & Huy hiệu
  "star",
  "favorite",
  "diamond",
  "verified",
  "premium",
  "trophy",
  "medal",
  "bolt",
  "fire",
  "sparkle",
  "flag",
  "bookmark",
  "shield",
  "rocket",
  // Đời sống & Công việc
  "cafe",
  "restaurant",
  "shopping",
  "fitness",
  "gaming",
  "music",
  "palette",
  "book",
  "school",
  "work",
  "groups",
  "celebration",
  "camera",
  "headphones",
  // Tiện ích, Đồ vật & Giao thông
  "key",
  "lock",
  "wifi",
  "lightbulb",
  "location",
  "explore",
  "map",
  "car",
  "motorbike",
  "bike",
  "train",
  "flight",
  "anchor",
  "globe",
] as const;

export enum ImageStatus {
  TEMP = "temp",
  ACTIVE = "active",
}

export enum ImageEntityType {
  WORKSPACE = "workspace",
  ROOM = "room",
  LISTING = "listing",
  USER = "user",
  MESSAGE = "message",
}

export const UPLOAD_MAX_FILE_SIZE_BYTES = 20 * 1024 * 1024; // 20MB mỗi ảnh
export const UPLOAD_MAX_FILES = 10; // Tối đa 10 ảnh mỗi lần upload
export const UPLOAD_ALLOWED_MIME_TYPES = [
  "image/jpeg",
  "image/png",
  "image/webp",
  "image/gif",
] as const;
export const TEMP_IMAGE_TTL_HOURS = 24;
export const NOTIFICATION_RETENTION_DAYS = 90;

export const DEFAULT_PAGE_LIMIT = 20;
export const MAX_PAGE_LIMIT = 100;
