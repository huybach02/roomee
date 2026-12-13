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

export const DEFAULT_PAGE_LIMIT = 20;
export const MAX_PAGE_LIMIT = 100;
