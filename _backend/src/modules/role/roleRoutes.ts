import { Router } from "express";
import { injectable } from "tsyringe";
import { RoleController } from "./roleController.js";
import { validate } from "../../middlewares/validateMiddleware.js";
import { requireWorkspaceOwner } from "../../middlewares/permissionMiddleware.js";
import { createRoleSchema, updateRoleSchema } from "./roleSchema.js";

@injectable()
export class RoleRoutes {
  public router: Router;

  constructor(private roleController: RoleController) {
    this.router = Router({ mergeParams: true });
    this.initializeRoutes();
  }

  private initializeRoutes(): void {
    this.router.use(requireWorkspaceOwner());

    this.router.get("/", this.roleController.getRoles);
    this.router.get("/:id", this.roleController.getRoleById);
    this.router.post(
      "/",
      validate(createRoleSchema),
      this.roleController.createRole,
    );
    this.router.put(
      "/:id",
      validate(updateRoleSchema),
      this.roleController.updateRole,
    );
    this.router.delete("/:id", this.roleController.deleteRole);
  }
}

export default RoleRoutes;
