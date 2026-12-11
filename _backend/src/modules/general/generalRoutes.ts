import { Router } from "express";
import { injectable } from "tsyringe";
import { GeneralController } from "./generalController.js";
import { authMiddleware } from "../../middlewares/authMiddleware.js";
import { uploadRateLimiter } from "../../middlewares/rateLimitMiddleware.js";
import { uploadImagesMiddleware } from "../../middlewares/uploadMiddleware.js";

@injectable()
export class GeneralRoutes {
  public router: Router;

  constructor(private generalController: GeneralController) {
    this.router = Router();
    this.initializeRoutes();
  }

  private initializeRoutes(): void {
    this.router.get("/provinces", this.generalController.getProvinces);
    this.router.get(
      "/provinces/:provinceId/wards",
      this.generalController.getWardsByProvince,
    );
    this.router.get(
      "/permissions/catalog",
      authMiddleware,
      this.generalController.getPermissionCatalog,
    );
    this.router.post(
      "/upload",
      authMiddleware,
      uploadRateLimiter,
      uploadImagesMiddleware,
      this.generalController.uploadImages,
    );
  }
}

export default GeneralRoutes;
