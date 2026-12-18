import { Router } from "express";
import { injectable } from "tsyringe";
import { authMiddleware } from "../../middlewares/authMiddleware.js";
import { HomeListingController } from "./homeListingController.js";

@injectable()
export class HomeListingRoutes {
  public router: Router;

  constructor(private homeListingController: HomeListingController) {
    this.router = Router();
    this.initializeRoutes();
  }

  private initializeRoutes(): void {
    this.router.use(authMiddleware);

    this.router.get("/", this.homeListingController.getFeedListings);
    this.router.get("/:id", this.homeListingController.getFeedListingDetail);
  }
}

export default HomeListingRoutes;
