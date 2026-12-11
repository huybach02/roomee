import { Router } from "express";
import { injectable } from "tsyringe";
import { RoleAssignmentController } from "./roleAssignmentController.js";

@injectable()
export class RoleAssignmentRoutes {
  public router: Router;

  constructor(private roleAssignmentController: RoleAssignmentController) {
    this.router = Router({ mergeParams: true });
    this.initializeRoutes();
  }

  private initializeRoutes(): void {
    this.router.get("/", this.roleAssignmentController.getRoleAssignments);
  }
}

export default RoleAssignmentRoutes;
