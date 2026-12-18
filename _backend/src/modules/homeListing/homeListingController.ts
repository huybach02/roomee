import { Request, Response, NextFunction } from "express";
import { injectable } from "tsyringe";
import { CustomResponse } from "../../utils/customResponse.js";
import { t } from "../../utils/i18n.js";
import {
  homeListingIdParamSchema,
  homeListingQuerySchema,
} from "./homeListingSchema.js";
import { HomeListingService } from "./homeListingService.js";

@injectable()
export class HomeListingController {
  constructor(private homeListingService: HomeListingService) {}

  public getFeedListings = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    const parsed = homeListingQuerySchema.safeParse(req.query);
    if (!parsed.success) {
      const errors = parsed.error.issues.map((issue) => ({
        field: issue.path.join(".") || "query",
        message: issue.message,
      }));
      CustomResponse.error(res, t("validation.failed"), errors, 400);
      return;
    }

    try {
      const result = await this.homeListingService.getFeedListings(
        parsed.data,
      );
      CustomResponse.success(res, result, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public getFeedListingDetail = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    const parsed = homeListingIdParamSchema.safeParse(req.params);
    if (!parsed.success) {
      const errors = parsed.error.issues.map((issue) => ({
        field: issue.path.join(".") || "id",
        message: issue.message,
      }));
      CustomResponse.error(res, t("validation.failed"), errors, 400);
      return;
    }

    try {
      const detail = await this.homeListingService.getFeedListingDetail(
        parsed.data.id,
      );
      CustomResponse.success(res, detail, t("common.success"));
    } catch (error) {
      next(error);
    }
  };
}
