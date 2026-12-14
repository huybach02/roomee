import { Router } from "express";
import { injectable } from "tsyringe";
import { RoomController } from "./roomController.js";
import { validate } from "../../middlewares/validateMiddleware.js";
import { requirePermission } from "../../middlewares/permissionMiddleware.js";
import { createRoomSchema, updateRoomSchema } from "./roomSchema.js";

@injectable()
export class RoomRoutes {
  public router: Router;

  constructor(private roomController: RoomController) {
    this.router = Router({ mergeParams: true });
    this.initializeRoutes();
  }

  private initializeRoutes(): void {
    this.router.get(
      "/",
      requirePermission("room.view"),
      this.roomController.getRooms,
    );
    this.router.get(
      "/amenity-sources",
      requirePermission("room.view"),
      this.roomController.getAmenitySourceRooms,
    );
    this.router.get(
      "/:id",
      requirePermission("room.view"),
      this.roomController.getRoomById,
    );
    this.router.post(
      "/",
      requirePermission("room.create"),
      validate(createRoomSchema),
      this.roomController.createRoom,
    );
    this.router.post(
      "/:id/duplicate",
      requirePermission("room.create"),
      this.roomController.duplicateRoom,
    );
    this.router.put(
      "/:id",
      requirePermission("room.edit"),
      validate(updateRoomSchema),
      this.roomController.updateRoom,
    );
    this.router.delete(
      "/:id",
      requirePermission("room.delete"),
      this.roomController.deleteRoom,
    );
  }
}

export default RoomRoutes;
