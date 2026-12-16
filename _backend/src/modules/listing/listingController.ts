import { Request, Response, NextFunction } from "express";
import { injectable } from "tsyringe";
import { ListingService } from "./listingService.js";
import {
  CreateListingDto,
  listingIdParamSchema,
  listingQuerySchema,
  listingRoomParamSchema,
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

  public getRoomOptions = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId } = listingWorkspaceParamSchema.parse(req.params);
      const rooms = await this.listingService.getRoomOptions(workspaceId);
      CustomResponse.success(res, rooms, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public getRoomSource = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId, roomId } = listingRoomParamSchema.parse(req.params);
      const source = await this.listingService.getRoomSource(
        workspaceId,
        roomId,
        req.user?.sub as string,
        req.user?.role ?? "",
      );
      CustomResponse.success(res, source, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public getListingById = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId, id } = listingIdParamSchema.parse(req.params);
      const listing = await this.listingService.getListingById(
        workspaceId,
        id,
        req.user?.sub as string,
        req.user?.role ?? "",
      );
      CustomResponse.success(res, listing, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public createListing = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId } = listingWorkspaceParamSchema.parse(req.params);
      const listing = await this.listingService.createListing(
        workspaceId,
        req.user?.sub as string,
        req.body as CreateListingDto,
      );
      CustomResponse.success(res, listing, t("listing.createSuccess"), 201);
    } catch (error) {
      next(error);
    }
  };
}
