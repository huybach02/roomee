import { Router } from "express";
import { injectable } from "tsyringe";
import { ServiceFeeController } from "./serviceFeeController.js";
import { validate } from "../../middlewares/validateMiddleware.js";
import { requirePermission } from "../../middlewares/permissionMiddleware.js";
import { batchServiceFeesSchema } from "./serviceFeeSchema.js";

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
    this.router.get(
      "/:id/history",
      requirePermission("serviceFee.view"),
      this.serviceFeeController.getHistory,
    );
    this.router.put(
      "/batch",
      requirePermission("serviceFee.edit"),
      validate(batchServiceFeesSchema),
      this.serviceFeeController.batchSave,
    );
  }
}

export default ServiceFeeRoutes;
