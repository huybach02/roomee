import { Router } from "express";
import { injectable } from "tsyringe";
import { AmenityController } from "./amenityController.js";

@injectable()
export class AmenityRoutes {
  public router: Router;

  constructor(private amenityController: AmenityController) {
    this.router = Router();
    this.initializeRoutes();
  }

  private initializeRoutes(): void {
    this.router.get("/", this.amenityController.getAmenities);
  }
}

export default AmenityRoutes;
