import { Request, Response, NextFunction } from "express";
import { injectable } from "tsyringe";
import { GeneralService } from "./generalService.js";
import {
  provinceIdParamSchema,
  uploadImagesBodySchema,
} from "./generalSchema.js";
import { CustomResponse } from "../../utils/customResponse.js";
import { ImageService } from "../../services/imageService.js";
import { t } from "../../utils/i18n.js";

@injectable()
export class GeneralController {
  constructor(
    private generalService: GeneralService,
    private imageService: ImageService,
  ) {}

  public getProvinces = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const provinces = await this.generalService.getProvinces();
      CustomResponse.success(res, provinces, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public getWardsByProvince = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    const parsed = provinceIdParamSchema.safeParse(req.params);

    if (!parsed.success) {
      const errors = parsed.error.issues.map((issue) => ({
        field: issue.path.join(".") || "provinceId",
        message: issue.message,
      }));
      CustomResponse.error(res, t("validation.failed"), errors, 400);
      return;
    }

    try {
      const wards = await this.generalService.getWardsByProvince(
        parsed.data.provinceId,
      );
      CustomResponse.success(res, wards, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public getPermissionCatalog = (req: Request, res: Response): void => {
    CustomResponse.success(
      res,
      this.generalService.getPermissionCatalog(),
      t("common.success"),
    );
  };

  public uploadImages = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    const rawWorkspaceId =
      typeof req.body?.workspaceId === "string" && req.body.workspaceId.trim()
        ? req.body.workspaceId.trim()
        : typeof req.query?.workspaceId === "string" &&
            req.query.workspaceId.trim()
          ? req.query.workspaceId.trim()
          : undefined;

    const parsed = uploadImagesBodySchema.safeParse({
      workspaceId: rawWorkspaceId,
      scope: req.body?.scope,
    });
    if (!parsed.success) {
      const errors = parsed.error.issues.map((issue) => ({
        field: issue.path.join(".") || "workspaceId",
        message: issue.message,
      }));
      CustomResponse.error(res, t("validation.failed"), errors, 400);
      return;
    }

    try {
      const userId = req.user?.sub as string;
      const files = req.uploadedImages ?? [];

      const uploaded = await this.imageService.uploadTempImages(files, userId, {
        userEmail: req.user?.email,
        userRole: req.user?.role,
        workspaceId: parsed.data.workspaceId,
        scope: parsed.data.scope,
      });
      CustomResponse.success(res, uploaded, t("upload.success"), 201);
    } catch (error) {
      next(error);
    }
  };
}
