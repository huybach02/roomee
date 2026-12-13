import { Router } from "express";
import { injectable } from "tsyringe";
import { ServiceFeeController } from "./serviceFeeController.js";
import { requirePermission } from "../../middlewares/permissionMiddleware.js";

@injectable()
export class ServiceFeeRoutes {
  public router: Router;

  constructor(private serviceFeeController: ServiceFeeController) {
    this.router = Router({ mergeParams: true });
    this.initializeRoutes();
  }

  private initializeRoutes(): void {
    this.router.get(
      "/",
      requirePermission("serviceFee.view"),
      this.serviceFeeController.getServiceFees,
    );
  }
}

export default ServiceFeeRoutes;
