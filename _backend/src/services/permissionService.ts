import { singleton } from "tsyringe";
import { RoleAssignmentRepository } from "../repositories/roleAssignmentRepository.js";
import { WorkspaceRepository } from "../repositories/workspaceRepository.js";
import { WorkspaceStaffRepository } from "../repositories/workspaceStaffRepository.js";
import {
  ALL_PERMISSION_KEYS,
  PermissionKey,
  toGrantedKeys,
} from "../utils/permission.js";

/** workspaceId → danh sách quyền. Có key = truy cập được workspace (mảng rỗng = chưa có quyền). */
export type UserPermissionMap = Record<string, PermissionKey[]>;

@singleton()
export class PermissionService {
  constructor(
    private workspaceRepository: WorkspaceRepository,
    private workspaceStaffRepository: WorkspaceStaffRepository,
    private roleAssignmentRepository: RoleAssignmentRepository,
  ) {}

  /** Quyền thực tế của user theo từng workspace (mục 4.4). Chưa cache. */
  public async computeUserPermissions(
    userId: string,
  ): Promise<UserPermissionMap> {
    const [ownedIds, memberIds, assignments] = await Promise.all([
      this.workspaceRepository.findIdsByOwner(userId),
      this.workspaceStaffRepository.findWorkspaceIdsByUser(userId),
      this.roleAssignmentRepository.findEffectiveByUser(userId),
    ]);

    const map: Record<string, Set<PermissionKey>> = {};

    for (const id of memberIds) map[id] ??= new Set();

    const now = Date.now();
    for (const assignment of assignments) {
      if (assignment.startsAt.getTime() > now) continue;
      const set = (map[assignment.role.workspaceId] ??= new Set());
      for (const key of toGrantedKeys(assignment.permissions)) set.add(key);
    }

    for (const id of ownedIds) map[id] = new Set(ALL_PERMISSION_KEYS);

    // Giữ thứ tự theo catalog để dễ đọc.
    return Object.fromEntries(
      Object.entries(map).map(([workspaceId, keys]) => [
        workspaceId,
        ALL_PERMISSION_KEYS.filter((key) => keys.has(key)),
      ]),
    );
  }
}
