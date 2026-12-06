import { Request, Response, NextFunction } from "express";
import { injectable } from "tsyringe";
import { StaffService } from "./staffService.js";
import {
  CreateStaffDto,
  UpdateStaffDto,
  staffParamSchema,
  staffQuerySchema,
  staffWorkspaceParamSchema,
} from "./staffSchema.js";
import { CustomResponse } from "../../utils/customResponse.js";

@injectable()
export class StaffController {
  constructor(private staffService: StaffService) {}

  public getStaffs = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId } = staffWorkspaceParamSchema.parse(req.params);
      const query = staffQuerySchema.parse(req.query);
      const result = await this.staffService.getStaffs(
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

  public getStaffById = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId, id } = staffParamSchema.parse(req.params);
      const staff = await this.staffService.getStaffById(
        workspaceId,
        id,
        req.user?.sub as string,
        req.user?.role ?? "",
      );
      CustomResponse.success(res, staff, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public createStaff = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId } = staffWorkspaceParamSchema.parse(req.params);
      const dto = req.body as CreateStaffDto;
      const staff = await this.staffService.createStaff(
        workspaceId,
        req.user?.sub as string,
        req.user?.role ?? "",
        dto,
      );
      CustomResponse.success(res, staff, t("staff.createSuccess"), 201);
    } catch (error) {
      next(error);
    }
  };

  public updateStaff = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId, id } = staffParamSchema.parse(req.params);
      const dto = req.body as UpdateStaffDto;
      const staff = await this.staffService.updateStaff(
        workspaceId,
        id,
        req.user?.sub as string,
        req.user?.role ?? "",
        dto,
      );
      CustomResponse.success(res, staff, t("staff.updateSuccess"));
    } catch (error) {
      next(error);
    }
  };

  public deleteStaff = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId, id } = staffParamSchema.parse(req.params);
      await this.staffService.deleteStaff(
        workspaceId,
        id,
        req.user?.sub as string,
        req.user?.role ?? "",
      );
      CustomResponse.success(res, null, t("staff.deleteSuccess"));
    } catch (error) {
      next(error);
    }
  };
}
