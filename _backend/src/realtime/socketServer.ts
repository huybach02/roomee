import type { Server as HttpServer } from "node:http";
import { Server } from "socket.io";
import { container } from "tsyringe";
import { verifyAccessToken } from "../middlewares/authMiddleware.js";
import { RealtimeService } from "./realtimeService.js";
import { Rooms } from "./realtimeRooms.js";
import {
  REALTIME_EVENT_SYNC,
  RealtimeEnvelope,
  SocketAuthData,
} from "./realtimeTypes.js";

export type AppSocketServer = Server<
  Record<string, never>,
  { [REALTIME_EVENT_SYNC]: (envelope: RealtimeEnvelope) => void },
  Record<string, never>,
  SocketAuthData
>;

/**
 * Khởi tạo Socket.io server gắn vào HTTP server của Express.
 */
export function initSocketServer(httpServer: HttpServer): AppSocketServer {
  const io: AppSocketServer = new Server(httpServer, {
    cors: {
      origin: "*",
      methods: ["GET", "POST"],
      allowedHeaders: [
        "Authorization",
        "Content-Type",
        "X-Socket-Id",
        "Accept-Language",
      ],
    },
  });

  const realtimeService = container.resolve(RealtimeService);
  realtimeService.setServer(io);

  // Handshake authentication dùng chung logic verifyAccessToken với REST API
  io.use(async (socket, next) => {
    try {
      const rawToken = socket.handshake.auth?.token;
      const token =
        typeof rawToken === "string"
          ? rawToken.replace(/^Bearer\s+/i, "").trim()
          : "";

      const decoded = await verifyAccessToken(token);

      socket.data = {
        userId: decoded.sub,
        role: decoded.role,
        sid: decoded.sid,
      };

      next();
    } catch {
      next(new Error("UNAUTHORIZED"));
    }
  });

  io.on("connection", async (socket) => {
    const { userId } = socket.data;
    try {
      const rooms = await realtimeService.resolveRooms(userId);
      await socket.join(rooms);
    } catch (error) {
      console.error(
        `[SocketServer] Failed to resolve rooms for user ${userId}:`,
        error,
      );
      await socket.join(Rooms.user(userId));
    }
  });

  return io;
}
