import { Router } from "express";
import { injectable } from "tsyringe";
import { WorkspaceController } from "./workspaceController.js";
import { ListingRoutes } from "../listing/listingRoutes.js";
import { RoomRoutes } from "../room/roomRoutes.js";
import { ServiceFeeRoutes } from "../serviceFee/serviceFeeRoutes.js";
import { StaffRoutes } from "../staff/staffRoutes.js";
import { RoleRoutes } from "../role/roleRoutes.js";
import { RoleAssignmentRoutes } from "../roleAssignment/roleAssignmentRoutes.js";
import { ConversationRoutes } from "../chat/conversationRoutes.js";
import { authMiddleware } from "../../middlewares/authMiddleware.js";
import { validate } from "../../middlewares/validateMiddleware.js";
import { requireWorkspaceAccess } from "../../middlewares/permissionMiddleware.js";
import {
  createWorkspaceSchema,
  updateWorkspaceSchema,
} from "./workspaceSchema.js";

@injectable()
export class WorkspaceRoutes {
  public router: Router;

  constructor(
    private workspaceController: WorkspaceController,
    private roomRoutes: RoomRoutes,
    private serviceFeeRoutes: ServiceFeeRoutes,
    private listingRoutes: ListingRoutes,
    private staffRoutes: StaffRoutes,
    private roleRoutes: RoleRoutes,
    private roleAssignmentRoutes: RoleAssignmentRoutes,
    private conversationRoutes: ConversationRoutes,
  ) {
    this.router = Router();
    this.initializeRoutes();
  }

  private initializeRoutes(): void {
    this.router.use(authMiddleware);

    this.router.use("/:workspaceId/rooms", this.roomRoutes.router);
    this.router.use(
      "/:workspaceId/service-fees",
      this.serviceFeeRoutes.router,
    );
    this.router.use("/:workspaceId/listings", this.listingRoutes.router);
    this.router.use("/:workspaceId/staffs", this.staffRoutes.router);
    this.router.use("/:workspaceId/roles", this.roleRoutes.router);
    this.router.use(
      "/:workspaceId/role-assignments",
      this.roleAssignmentRoutes.router,
    );
    this.router.use(
      "/:workspaceId/conversations",
      this.conversationRoutes.router,
    );

    this.router.get("/", this.workspaceController.getWorkspaces);
    this.router.get(
      "/:id",
      requireWorkspaceAccess(),
      this.workspaceController.getWorkspaceById,
    );
    this.router.post(
      "/",
      validate(createWorkspaceSchema),
      this.workspaceController.createWorkspace,
    );
    this.router.put(
      "/:id",
      validate(updateWorkspaceSchema),
      this.workspaceController.updateWorkspace,
    );
    this.router.delete("/:id", this.workspaceController.deleteWorkspace);
  }
}

export default WorkspaceRoutes;
