import { Request, Response, NextFunction } from "express";
import jwt from "jsonwebtoken";
import { container } from "tsyringe";
import { CacheService } from "../services/cacheService.js";
import { AppError } from "../utils/appError.js";
import { CustomResponse } from "../utils/customResponse.js";
import { JWT_ALLOWED_ALGORITHMS } from "../utils/constanst.js";
import { RequestContext } from "../utils/requestContext.js";

export interface AccessTokenPayload {
  sub: string;
  email: string;
  role: string;
  sid?: string;
  iat?: number;
  exp?: number;
  [key: string]: any;
}

export async function verifyAccessToken(
  token: string,
): Promise<AccessTokenPayload> {
  if (!token) {
    throw AppError.unauthorized(t("common.unauthorized"));
  }

  const jwtSecret = process.env.JWT_SECRET;
  if (!jwtSecret) {
    throw new Error("JWT_SECRET environment variable is missing.");
  }

  let decoded: AccessTokenPayload;
  try {
    decoded = jwt.verify(token, jwtSecret, {
      algorithms: JWT_ALLOWED_ALGORITHMS,
    }) as unknown as AccessTokenPayload;
  } catch {
    throw AppError.unauthorized(t("common.unauthorized"));
  }

  if (!decoded || !decoded.sub) {
    throw AppError.unauthorized(t("common.unauthorized"));
  }

  if (decoded.sid) {
    const cacheService = container.resolve(CacheService);
    const isSessionBlacklisted = await cacheService.get(
      `blacklist:session:${decoded.sid}`,
    );
    if (isSessionBlacklisted) {
      throw AppError.unauthorized(t("common.unauthorized"));
    }
  }

  return decoded;
}

export const authMiddleware = async (
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> => {
  const authHeader = req.headers.authorization;
  if (!authHeader || !authHeader.startsWith("Bearer ")) {
    CustomResponse.error(res, t("common.unauthorized"), null, 401);
    return;
  }

  const token = authHeader.substring(7).trim();
  if (!token) {
    CustomResponse.error(res, t("common.unauthorized"), null, 401);
    return;
  }

  try {
    const decoded = await verifyAccessToken(token);

    req.user = decoded;
    req.token = token;

    // Thiết lập ngữ cảnh người dùng hiện tại vào RequestContext
    const userId = decoded.sub;
    const store = RequestContext.getStore();
    if (store) {
      store.userId = userId;
      store.role = decoded.role;
      next();
    } else {
      const socketId = req.get("x-socket-id")?.trim() || null;
      RequestContext.run({ userId, role: decoded.role, socketId }, () => {
        next();
      });
    }
  } catch {
    CustomResponse.error(res, t("common.unauthorized"), null, 401);
  }
};
