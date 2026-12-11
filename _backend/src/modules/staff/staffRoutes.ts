import { Router } from "express";
import { injectable } from "tsyringe";
import { StaffController } from "./staffController.js";
import { RoleAssignmentController } from "../roleAssignment/roleAssignmentController.js";
import { validate } from "../../middlewares/validateMiddleware.js";
import { createStaffSchema, updateStaffSchema } from "./staffSchema.js";

@injectable()
export class StaffRoutes {
  public router: Router;

  constructor(
    private staffController: StaffController,
    private roleAssignmentController: RoleAssignmentController,
  ) {
    this.router = Router({ mergeParams: true });
    this.initializeRoutes();
  }

  private initializeRoutes(): void {
    this.router.get("/", this.staffController.getStaffs);
    this.router.get("/:id", this.staffController.getStaffById);
    this.router.get(
      "/:id/role-assignments",
      this.roleAssignmentController.getStaffRoleAssignments,
    );
    this.router.post(
      "/",
      validate(createStaffSchema),
      this.staffController.createStaff,
    );
    this.router.put(
      "/:id",
      validate(updateStaffSchema),
      this.staffController.updateStaff,
    );
    this.router.delete("/:id", this.staffController.deleteStaff);
  }
}

export default StaffRoutes;
