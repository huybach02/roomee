import { Router } from "express";
import { injectable } from "tsyringe";
import { ListingController } from "./listingController.js";
import { requirePermission } from "../../middlewares/permissionMiddleware.js";
import { validate } from "../../middlewares/validateMiddleware.js";
import {
  createListingSchema,
  updateListingSchema,
  updateListingStatusSchema,
} from "./listingSchema.js";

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
    this.router.get(
      "/room-options",
      requirePermission("listing.create"),
      this.listingController.getRoomOptions,
    );
    this.router.get(
      "/room-source/:roomId",
      requirePermission("listing.create"),
      this.listingController.getRoomSource,
    );
    this.router.get(
      "/:id",
      requirePermission("listing.view"),
      this.listingController.getListingById,
    );
    this.router.post(
      "/",
      requirePermission("listing.create"),
      validate(createListingSchema),
      this.listingController.createListing,
    );
    this.router.put(
      "/:id",
      requirePermission("listing.edit"),
      validate(updateListingSchema),
      this.listingController.updateListing,
    );
    this.router.patch(
      "/:id/status",
      requirePermission("listing.edit"),
      validate(updateListingStatusSchema),
      this.listingController.updateListingStatus,
    );
    this.router.post(
      "/:id/push",
      requirePermission("listing.edit"),
      this.listingController.pushListing,
    );
    this.router.delete(
      "/:id",
      requirePermission("listing.delete"),
      this.listingController.deleteListing,
    );
  }
}

export default ListingRoutes;
