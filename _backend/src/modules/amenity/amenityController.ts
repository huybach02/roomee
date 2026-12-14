import { Request, Response, NextFunction } from "express";
import { injectable } from "tsyringe";
import { AmenityService } from "./amenityService.js";
import { CustomResponse } from "../../utils/customResponse.js";

@injectable()
export class AmenityController {
  constructor(private amenityService: AmenityService) {}

  public getAmenities = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const result = await this.amenityService.getAmenities();
      CustomResponse.success(res, result, t("amenity.fetchSuccess"));
    } catch (error) {
      next(error);
    }
  };
}
