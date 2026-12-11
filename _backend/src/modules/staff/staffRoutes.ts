import { Router } from "express";
import { injectable } from "tsyringe";
import { StaffController } from "./staffController.js";
import { RoleAssignmentController } from "../roleAssignment/roleAssignmentController.js";
import { validate } from "../../middlewares/validateMiddleware.js";
import {
  requirePermission,
  requireWorkspaceOwner,
} from "../../middlewares/permissionMiddleware.js";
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
    this.router.get(
      "/",
      requirePermission("staff.view"),
      this.staffController.getStaffs,
    );
    this.router.get(
      "/:id",
      requirePermission("staff.view"),
      this.staffController.getStaffById,
    );
    this.router.get(
      "/:id/role-assignments",
      requireWorkspaceOwner(),
      this.roleAssignmentController.getStaffRoleAssignments,
    );
    this.router.post(
      "/",
      requirePermission("staff.create"),
      validate(createStaffSchema),
      this.staffController.createStaff,
    );
    this.router.put(
      "/:id",
      requirePermission("staff.edit"),
      validate(updateStaffSchema),
      this.staffController.updateStaff,
    );
    this.router.delete(
      "/:id",
      requirePermission("staff.delete"),
      this.staffController.deleteStaff,
    );
  }
}

export default StaffRoutes;
