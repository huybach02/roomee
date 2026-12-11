import { Request, Response, NextFunction } from "express";
import { injectable } from "tsyringe";
import { RoleService } from "./roleService.js";
import {
  CreateRoleDto,
  UpdateRoleDto,
  deleteRoleQuerySchema,
  roleParamSchema,
  roleQuerySchema,
  roleWorkspaceParamSchema,
} from "./roleSchema.js";
import { CustomResponse } from "../../utils/customResponse.js";

@injectable()
export class RoleController {
  constructor(private roleService: RoleService) {}

  public getRoles = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId } = roleWorkspaceParamSchema.parse(req.params);
      const query = roleQuerySchema.parse(req.query);
      const result = await this.roleService.getRoles(
        workspaceId,
        req.user?.sub as string,
        req.user?.role ?? "",
        query,
      );
      CustomResponse.success(res, result, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public getRoleById = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId, id } = roleParamSchema.parse(req.params);
      const role = await this.roleService.getRoleById(
        workspaceId,
        id,
        req.user?.sub as string,
        req.user?.role ?? "",
      );
      CustomResponse.success(res, role, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public createRole = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId } = roleWorkspaceParamSchema.parse(req.params);
      const dto = req.body as CreateRoleDto;
      const role = await this.roleService.createRole(
        workspaceId,
        req.user?.sub as string,
        req.user?.role ?? "",
        dto,
      );
      CustomResponse.success(res, role, t("role.created"), 201);
    } catch (error) {
      next(error);
    }
  };

  public updateRole = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId, id } = roleParamSchema.parse(req.params);
      const dto = req.body as UpdateRoleDto;
      const role = await this.roleService.updateRole(
        workspaceId,
        id,
        req.user?.sub as string,
        req.user?.role ?? "",
        dto,
      );
      CustomResponse.success(res, role, t("role.updated"));
    } catch (error) {
      next(error);
    }
  };

  public deleteRole = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId, id } = roleParamSchema.parse(req.params);
      const { force } = deleteRoleQuerySchema.parse(req.query);
      const result = await this.roleService.deleteRole(
        workspaceId,
        id,
        req.user?.sub as string,
        req.user?.role ?? "",
        force,
      );
      CustomResponse.success(
        res,
        result,
        result.revokedCount > 0
          ? t("role.deletedWithRevoke", { count: result.revokedCount })
          : t("role.deleted"),
      );
    } catch (error) {
      next(error);
    }
  };
}
