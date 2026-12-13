import { Request, Response, NextFunction } from "express";
import { injectable } from "tsyringe";
import { ServiceFeeService } from "./serviceFeeService.js";
import {
  BatchServiceFeesDto,
  serviceFeeWorkspaceParamSchema,
} from "./serviceFeeSchema.js";
import { CustomResponse } from "../../utils/customResponse.js";

@injectable()
export class ServiceFeeController {
  constructor(private serviceFeeService: ServiceFeeService) {}

  public getServiceFees = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId } = serviceFeeWorkspaceParamSchema.parse(req.params);
      const result = await this.serviceFeeService.getServiceFees(workspaceId);
      CustomResponse.success(res, result, t("serviceFee.fetchSuccess"));
    } catch (error) {
      next(error);
    }
  };

  public batchSave = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId } = serviceFeeWorkspaceParamSchema.parse(req.params);
      const dto = req.body as BatchServiceFeesDto;
      const result = await this.serviceFeeService.batchSave(workspaceId, dto);
      CustomResponse.success(res, result, t("serviceFee.updatedSuccess"));
    } catch (error) {
      next(error);
    }
  };
}
