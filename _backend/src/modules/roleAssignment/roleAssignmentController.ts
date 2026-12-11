import { Request, Response, NextFunction } from "express";
import { injectable } from "tsyringe";
import { RoleAssignmentService } from "./roleAssignmentService.js";
import {
  CreateRoleAssignmentDto,
  UpdateRoleAssignmentDto,
  roleAssignmentParamSchema,
  roleAssignmentQuerySchema,
  roleAssignmentWorkspaceParamSchema,
  staffRoleAssignmentParamSchema,
} from "./roleAssignmentSchema.js";
import { CustomResponse } from "../../utils/customResponse.js";

@injectable()
export class RoleAssignmentController {
  constructor(private roleAssignmentService: RoleAssignmentService) {}

  public getRoleAssignments = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId } = roleAssignmentWorkspaceParamSchema.parse(
        req.params,
      );
      const query = roleAssignmentQuerySchema.parse(req.query);
      const result = await this.roleAssignmentService.getRoleAssignments(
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

  public getStaffRoleAssignments = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId, id } = staffRoleAssignmentParamSchema.parse(
        req.params,
      );
      const result = await this.roleAssignmentService.getStaffRoleAssignments(
        workspaceId,
        id,
        req.user?.sub as string,
        req.user?.role ?? "",
      );
      CustomResponse.success(res, result, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public getRoleAssignmentById = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId, id } = roleAssignmentParamSchema.parse(req.params);
      const result = await this.roleAssignmentService.getRoleAssignmentById(
        workspaceId,
        id,
        req.user?.sub as string,
        req.user?.role ?? "",
      );
      CustomResponse.success(res, result, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public updateRoleAssignment = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId, id } = roleAssignmentParamSchema.parse(req.params);
      const dto = req.body as UpdateRoleAssignmentDto;
      const result = await this.roleAssignmentService.updateRoleAssignment(
        workspaceId,
        id,
        req.user?.sub as string,
        req.user?.role ?? "",
        dto,
      );
      CustomResponse.success(res, result, t("roleAssignment.updated"));
    } catch (error) {
      next(error);
    }
  };

  public resetRoleAssignment = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId, id } = roleAssignmentParamSchema.parse(req.params);
      const result = await this.roleAssignmentService.resetRoleAssignment(
        workspaceId,
        id,
        req.user?.sub as string,
        req.user?.role ?? "",
      );
      CustomResponse.success(res, result, t("roleAssignment.reset"));
    } catch (error) {
      next(error);
    }
  };

  public createRoleAssignment = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId } = roleAssignmentWorkspaceParamSchema.parse(
        req.params,
      );
      const dto = req.body as CreateRoleAssignmentDto;
      const result = await this.roleAssignmentService.createRoleAssignment(
        workspaceId,
        req.user?.sub as string,
        req.user?.role ?? "",
        dto,
      );
      CustomResponse.success(res, result, t("roleAssignment.created"), 201);
    } catch (error) {
      next(error);
    }
  };

  public revokeRoleAssignment = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId, id } = roleAssignmentParamSchema.parse(req.params);
      await this.roleAssignmentService.revokeRoleAssignment(
        workspaceId,
        id,
        req.user?.sub as string,
        req.user?.role ?? "",
      );
      CustomResponse.success(res, null, t("roleAssignment.revoked"));
    } catch (error) {
      next(error);
    }
  };
}
