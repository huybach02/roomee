import rateLimit from "express-rate-limit";
import { Request, Response } from "express";
import { CustomResponse } from "../utils/customResponse.js";
import { t } from "../utils/i18n.js";

interface CreateRateLimiterOptions {
  windowMs?: number;
  max?: number;
  message?: string;
  /** Mặc định đếm theo IP. */
  keyGenerator?: (req: Request) => string;
}

export function createRateLimiter(options: CreateRateLimiterOptions = {}) {
  const {
    windowMs = 15 * 60 * 1000,
    max = 100,
    message,
    keyGenerator,
  } = options;

  return rateLimit({
    windowMs,
    limit: max,
    standardHeaders: "draft-8",
    legacyHeaders: false,
    ...(keyGenerator && { keyGenerator }),
    handler: (req: Request, res: Response) => {
      return CustomResponse.error(
        res,
        message || t("common.tooManyRequests"),
        null,
        429,
      );
    },
  });
}

// Rate limiter cho đăng ký tài khoản: tối đa 10 lần / 15 phút
export const registerRateLimiter = createRateLimiter({
  windowMs: 15 * 60 * 1000,
  max: 10,
});

// Rate limiter cho gửi lại OTP: tối đa 3 lần / phút
export const resendOtpRateLimiter = createRateLimiter({
  windowMs: 60 * 1000,
  max: 3,
});

// Rate limiter cho xác thực OTP: tối đa 10 lần / phút
export const verifyOtpRateLimiter = createRateLimiter({
  windowMs: 60 * 1000,
  max: 10,
});

// Rate limiter cho đăng nhập: tối đa 10 lần / phút
export const loginRateLimiter = createRateLimiter({
  windowMs: 60 * 1000,
  max: 10,
});

// Rate limiter cho upload ảnh: tối đa 30 lần / phút
export const uploadRateLimiter = createRateLimiter({
  windowMs: 60 * 1000,
  max: 30,
});

// Rate limiter cho gửi tin nhắn: tối đa 30 lần / phút mỗi người (đặt sau authMiddleware)
export const chatSendRateLimiter = createRateLimiter({
  windowMs: 60 * 1000,
  max: 30,
  keyGenerator: (req) => req.user!.sub,
});

// Rate limiter cho tín hiệu "đang nhập": app gửi tối đa 3 giây một lần
export const chatTypingRateLimiter = createRateLimiter({
  windowMs: 60 * 1000,
  max: 40,
  keyGenerator: (req) => req.user!.sub,
});
