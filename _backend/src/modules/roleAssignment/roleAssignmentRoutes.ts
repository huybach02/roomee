import { Router } from "express";
import { injectable } from "tsyringe";
import { RoleAssignmentController } from "./roleAssignmentController.js";
import { validate } from "../../middlewares/validateMiddleware.js";
import { updateRoleAssignmentSchema } from "./roleAssignmentSchema.js";

@injectable()
export class RoleAssignmentRoutes {
  public router: Router;

  constructor(private roleAssignmentController: RoleAssignmentController) {
    this.router = Router({ mergeParams: true });
    this.initializeRoutes();
  }

  private initializeRoutes(): void {
    this.router.get("/", this.roleAssignmentController.getRoleAssignments);
    this.router.get("/:id", this.roleAssignmentController.getRoleAssignmentById);
    this.router.put(
      "/:id",
      validate(updateRoleAssignmentSchema),
      this.roleAssignmentController.updateRoleAssignment,
    );
    this.router.post(
      "/:id/reset",
      this.roleAssignmentController.resetRoleAssignment,
    );
  }
}

export default RoleAssignmentRoutes;
