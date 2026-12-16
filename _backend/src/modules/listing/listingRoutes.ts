import { Router } from "express";
import { injectable } from "tsyringe";
import { ListingController } from "./listingController.js";
import { requirePermission } from "../../middlewares/permissionMiddleware.js";

@injectable()
export class ListingRoutes {
  public router: Router;

  constructor(private listingController: ListingController) {
    this.router = Router({ mergeParams: true });
    this.initializeRoutes();
  }

  private initializeRoutes(): void {
    this.router.get(
      "/",
      requirePermission("listing.view"),
      this.listingController.getListings,
    );
  }
}

export default ListingRoutes;
