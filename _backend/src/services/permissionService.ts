import { singleton } from "tsyringe";
import { RoleAssignmentRepository } from "../repositories/roleAssignmentRepository.js";
import { WorkspaceRepository } from "../repositories/workspaceRepository.js";
import { WorkspaceStaffRepository } from "../repositories/workspaceStaffRepository.js";
import { CacheService } from "./cacheService.js";
import {
  ALL_PERMISSION_KEYS,
  PermissionKey,
  toGrantedKeys,
} from "../utils/permission.js";

/** workspaceId → danh sách quyền. Có key = truy cập được workspace (mảng rỗng = chưa có quyền). */
export type UserPermissionMap = Record<string, PermissionKey[]>;

export interface WorkspacePermissionInfo {
  workspaceId: string;
  isOwner: boolean;
  permissions: PermissionKey[];
  /** expiresAt xa nhất nếu quyền ở workspace CHỈ đến từ vai trò tạm; null nếu là chủ trọ hoặc có vai trò chính. */
  temporaryUntil: string | null;
}

interface ComputedPermissions {
  map: UserPermissionMap;
  infos: WorkspacePermissionInfo[];
  ttl: number;
}

const CACHE_MAX_TTL_SECONDS = 3600;
const cacheKey = (userId: string): string => `perm:${userId}`;

@singleton()
export class PermissionService {
  constructor(
    private workspaceRepository: WorkspaceRepository,
    private workspaceStaffRepository: WorkspaceStaffRepository,
    private roleAssignmentRepository: RoleAssignmentRepository,
    private cacheService: CacheService,
  ) {}

  /** Quyền thực tế của user theo từng workspace (mục 4.4), đọc qua cache `perm:{userId}`. */
  public async getUserPermissions(userId: string): Promise<UserPermissionMap> {
    const cached = await this.cacheService.get<UserPermissionMap>(
      cacheKey(userId),
    );
    if (cached && typeof cached === "object") return cached;

    return (await this.computeAndCache(userId)).map;
  }

  /** `null` = không được truy cập workspace. */
  public async getWorkspacePermissions(
    userId: string,
    workspaceId: string,
  ): Promise<PermissionKey[] | null> {
    const map = await this.getUserPermissions(userId);
    return map[workspaceId] ?? null;
  }

  /** Cho API `/auth/me/permissions`: luôn tính mới (kèm `isOwner`, `temporaryUntil`) và làm tươi cache. */
  public async getMyPermissions(
    userId: string,
  ): Promise<WorkspacePermissionInfo[]> {
    return (await this.computeAndCache(userId)).infos;
  }

  /** Gọi SAU KHI commit mọi thay đổi ảnh hưởng tới quyền / quyền truy cập workspace. */
  public async invalidate(userIds: string[]): Promise<void> {
    const keys = [...new Set(userIds)].map(cacheKey);
    if (keys.length > 0) await this.cacheService.del(...keys);
  }

  private async computeAndCache(userId: string): Promise<ComputedPermissions> {
    const computed = await this.compute(userId);
    await this.cacheService.set(cacheKey(userId), computed.map, computed.ttl);
    return computed;
  }

  private async compute(userId: string): Promise<ComputedPermissions> {
    const [ownedIds, memberIds, onLeaveIds, rows] = await Promise.all([
      this.workspaceRepository.findIdsByOwner(userId),
      this.workspaceStaffRepository.findWorkspaceIdsByUser(userId),
      this.workspaceStaffRepository.findOnLeaveWorkspaceIdsByUser(userId),
      this.roleAssignmentRepository.findEffectiveByUser(userId),
    ]);

    // Không còn làm việc ở đâu → bỏ mọi vai trò; tạm nghỉ ở workspace nào → bỏ vai trò tại đó.
    const onLeave = new Set(onLeaveIds);
    const assignments =
      memberIds.length > 0
        ? rows.filter((a) => !onLeave.has(a.role.workspaceId))
        : [];

    const now = Date.now();
    const keys: Record<string, Set<PermissionKey>> = {};
    const hasPrimary = new Set<string>();
    const temporaryUntil: Record<string, number> = {};
    let ttlMs = CACHE_MAX_TTL_SECONDS * 1000;

    for (const id of memberIds) keys[id] ??= new Set();

    for (const assignment of assignments) {
      const startsAt = assignment.startsAt.getTime();
      if (startsAt > now) {
        ttlMs = Math.min(ttlMs, startsAt - now);
        continue;
      }

      const workspaceId = assignment.role.workspaceId;
      const set = (keys[workspaceId] ??= new Set());
      for (const key of toGrantedKeys(assignment.permissions)) set.add(key);

      if (assignment.isPrimary) {
        hasPrimary.add(workspaceId);
      } else if (assignment.expiresAt) {
        const expiresAt = assignment.expiresAt.getTime();
        ttlMs = Math.min(ttlMs, expiresAt - now);
        temporaryUntil[workspaceId] = Math.max(
          temporaryUntil[workspaceId] ?? 0,
          expiresAt,
        );
      }
    }

    const owned = new Set(ownedIds);
    for (const id of ownedIds) keys[id] = new Set(ALL_PERMISSION_KEYS);

    const map: UserPermissionMap = {};
    const infos: WorkspacePermissionInfo[] = [];
    for (const [workspaceId, set] of Object.entries(keys)) {
      // Giữ thứ tự theo catalog để dễ đọc.
      const permissions = ALL_PERMISSION_KEYS.filter((key) => set.has(key));
      const isOwner = owned.has(workspaceId);
      const until =
        isOwner || hasPrimary.has(workspaceId)
          ? undefined
          : temporaryUntil[workspaceId];

      map[workspaceId] = permissions;
      infos.push({
        workspaceId,
        isOwner,
        permissions,
        temporaryUntil: until ? new Date(until).toISOString() : null,
      });
    }

    return { map, infos, ttl: Math.max(1, Math.floor(ttlMs / 1000)) };
  }
}
