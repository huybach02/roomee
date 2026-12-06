import { Server } from "socket.io";
import { singleton } from "tsyringe";
import { WorkspaceRepository } from "../repositories/workspaceRepository.js";
import { WorkspaceStaffRepository } from "../repositories/workspaceStaffRepository.js";
import { RequestContext } from "../utils/requestContext.js";
import { Rooms } from "./realtimeRooms.js";
import {
  REALTIME_EVENT_SYNC,
  RealtimeEmitPayload,
  RealtimeEnvelope,
  SocketAuthData,
} from "./realtimeTypes.js";

type TypedSocketServer = Server<
  Record<string, never>,
  { [REALTIME_EVENT_SYNC]: (envelope: RealtimeEnvelope) => void },
  Record<string, never>,
  SocketAuthData
>;

let ioInstance: TypedSocketServer | null = null;

/**
 * Service trung tâm quản lý mọi thao tác phát sự kiện và đồng bộ room Socket.io.
 * Mọi module nghiệp vụ chỉ emit thông qua service này.
 */
@singleton()
export class RealtimeService {
  constructor(
    private workspaceRepository: WorkspaceRepository,
    private workspaceStaffRepository: WorkspaceStaffRepository,
  ) {}

  /**
   * Gắn hoặc gỡ instance Socket.io Server đang hoạt động.
   */
  public setServer(io: TypedSocketServer | null): void {
    ioInstance = io;
  }

  /**
   * Chuẩn hóa payload thành RealtimeEnvelope dùng chung.
   */
  private buildEnvelope<T>(
    payload: RealtimeEmitPayload<T>,
  ): RealtimeEnvelope<T> {
    const actorId =
      payload.actorId !== undefined
        ? payload.actorId
        : RequestContext.getUserId();

    const version =
      payload.version instanceof Date
        ? payload.version.toISOString()
        : payload.version;

    return {
      entity: payload.entity,
      action: payload.action,
      ...(payload.id !== undefined ? { id: payload.id } : {}),
      ...(payload.workspaceId !== undefined
        ? { workspaceId: payload.workspaceId }
        : {}),
      actorId,
      ...(version !== undefined ? { version } : {}),
      at: payload.at ?? new Date().toISOString(),
      ...(payload.data !== undefined ? { data: payload.data } : {}),
    };
  }

  /**
   * Phát sự kiện tới 1 hoặc nhiều room, tự động loại trừ thiết bị vừa thao tác (X-Socket-Id).
   * Safe no-op nếu Socket.io chưa được khởi tạo (CLI/seeder/cron).
   */
  public emit<T = unknown>(
    rooms: string | string[],
    payload: RealtimeEmitPayload<T>,
  ): void {
    if (!ioInstance) return;

    const targetRooms = Array.isArray(rooms) ? rooms : [rooms];
    if (targetRooms.length === 0) return;

    const envelope = this.buildEnvelope(payload);
    const senderSocketId = RequestContext.getSocketId();

    const emitter = senderSocketId
      ? ioInstance.to(targetRooms).except(senderSocketId)
      : ioInstance.to(targetRooms);

    emitter.emit(REALTIME_EVENT_SYNC, envelope);
  }

  /**
   * Phát thông báo toàn hệ thống tới tất cả client đang kết nối.
   */
  public broadcast<T = unknown>(payload: RealtimeEmitPayload<T>): void {
    if (!ioInstance) return;

    const envelope = this.buildEnvelope(payload);
    const senderSocketId = RequestContext.getSocketId();

    if (senderSocketId) {
      ioInstance.except(senderSocketId).emit(REALTIME_EVENT_SYNC, envelope);
      return;
    }

    ioInstance.emit(REALTIME_EVENT_SYNC, envelope);
  }

  /**
   * Nguồn tính room duy nhất cho user: user:{id} + các ws:{id} mà user sở hữu.
   */
  public async resolveRooms(userId: string): Promise<string[]> {
    const [workspaces, staffWorkspaceIds] = await Promise.all([
      this.workspaceRepository
        .createQueryBuilder("workspace")
        .select(["workspace.id"])
        .where("workspace.userId = :userId", { userId })
        .andWhere("workspace.deletedAt IS NULL")
        .getMany(),
      this.workspaceStaffRepository.findWorkspaceIdsByUser(userId),
    ]);

    const workspaceIds = new Set([
      ...workspaces.map((workspace) => workspace.id),
      ...staffWorkspaceIds,
    ]);

    return [
      Rooms.user(userId),
      ...Array.from(workspaceIds).map((workspaceId) =>
        Rooms.workspace(workspaceId),
      ),
    ];
  }

  /**
   * Đồng bộ room hiện tại trên mọi socket đang mở của user khớp với resolveRooms(userId).
   */
  public async syncRooms(userId: string): Promise<void> {
    if (!ioInstance) return;

    const sockets = await ioInstance.in(Rooms.user(userId)).fetchSockets();
    if (sockets.length === 0) return;

    const desiredRooms = new Set(await this.resolveRooms(userId));

    await Promise.all(
      sockets.map(async (socket) => {
        const toJoin: string[] = [];
        const toLeave: string[] = [];

        for (const room of desiredRooms) {
          if (!socket.rooms.has(room)) {
            toJoin.push(room);
          }
        }

        for (const room of socket.rooms) {
          // Luôn giữ room mặc định trùng với socket.id của chính socket đó
          if (room !== socket.id && !desiredRooms.has(room)) {
            toLeave.push(room);
          }
        }

        if (toJoin.length > 0) {
          await socket.join(toJoin);
        }
        if (toLeave.length > 0) {
          await Promise.all(toLeave.map((room) => socket.leave(room)));
        }
      }),
    );
  }

  /**
   * Ngắt kết nối các socket thuộc một phiên đăng nhập (sid) cụ thể.
   */
  public async disconnectSession(userId: string, sid: string): Promise<void> {
    if (!ioInstance || !sid) return;

    const sockets = await ioInstance.in(Rooms.user(userId)).fetchSockets();
    for (const socket of sockets) {
      if (socket.data?.sid === sid) {
        socket.disconnect(true);
      }
    }
  }

  /**
   * Ngắt toàn bộ kết nối socket của một user (reset mật khẩu, thu hồi phiên, khóa tài khoản).
   */
  public disconnectUser(userId: string): void {
    if (!ioInstance) return;

    ioInstance.in(Rooms.user(userId)).disconnectSockets(true);
  }
}
