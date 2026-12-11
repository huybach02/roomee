import { Request, Response, NextFunction, RequestHandler } from "express";
import { container } from "tsyringe";
import { PermissionService } from "../services/permissionService.js";
import { WorkspaceRepository } from "../repositories/workspaceRepository.js";
import { AppError } from "../utils/appError.js";
import { UserRole } from "../utils/constanst.js";
import { PermissionKey } from "../utils/permission.js";

/** Route lồng dưới `/:workspaceId/...` hoặc `GET /workspaces/:id`. */
const workspaceIdOf = (req: Request): string =>
  String(req.params.workspaceId ?? req.params.id);

const isAdmin = (req: Request): boolean => req.user!.role === UserRole.ADMIN;

/** Chặn nếu user không có quyền `key` tại workspace của route. Chủ trọ = toàn quyền, ADMIN bỏ qua. */
export const requirePermission =
  (key: PermissionKey): RequestHandler =>
  async (req: Request, _res: Response, next: NextFunction) => {
    try {
      if (isAdmin(req)) return next();
      const permissions = await container
        .resolve(PermissionService)
        .getWorkspacePermissions(req.user!.sub, workspaceIdOf(req));
      if (!permissions?.includes(key)) {
        throw AppError.forbidden(t("permission.forbidden"));
      }
      next();
    } catch (error) {
      next(error);
    }
  };

/** Chỉ cần vào được workspace (chủ trọ, nhân sự, hoặc có vai trò tạm còn hiệu lực). */
export const requireWorkspaceAccess =
  (): RequestHandler =>
  async (req: Request, _res: Response, next: NextFunction) => {
    try {
      if (isAdmin(req)) return next();
      const permissions = await container
        .resolve(PermissionService)
        .getWorkspacePermissions(req.user!.sub, workspaceIdOf(req));
      if (permissions === null) {
        throw AppError.forbidden(t("workspace.forbidden"));
      }
      next();
    } catch (error) {
      next(error);
    }
  };

/** Chỉ chủ workspace (hoặc ADMIN). */
export const requireWorkspaceOwner =
  (): RequestHandler =>
  async (req: Request, _res: Response, next: NextFunction) => {
    try {
      const workspace = await container
        .resolve(WorkspaceRepository)
        .findOneBy({ id: workspaceIdOf(req) });
      if (!workspace) {
        throw AppError.notFound(t("workspace.notFound"));
      }
      if (!isAdmin(req) && workspace.userId !== req.user!.sub) {
        throw AppError.forbidden(t("workspace.forbidden"));
      }
      next();
    } catch (error) {
      next(error);
    }
  };
