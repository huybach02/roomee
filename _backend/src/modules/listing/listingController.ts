import { Request, Response, NextFunction } from "express";
import { injectable } from "tsyringe";
import { ListingService } from "./listingService.js";
import {
  listingQuerySchema,
  listingWorkspaceParamSchema,
} from "./listingSchema.js";
import { CustomResponse } from "../../utils/customResponse.js";
import { t } from "../../utils/i18n.js";

@injectable()
export class ListingController {
  constructor(private listingService: ListingService) {}

  public getListings = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId } = listingWorkspaceParamSchema.parse(req.params);
      const query = listingQuerySchema.parse(req.query);
      const result = await this.listingService.getListings(workspaceId, query);
      CustomResponse.success(res, result, t("common.success"));
    } catch (error) {
      next(error);
    }
  };
}
