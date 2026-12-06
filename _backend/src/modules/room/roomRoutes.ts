import { Router } from "express";
import { injectable } from "tsyringe";
import { RoomController } from "./roomController.js";
import { validate } from "../../middlewares/validateMiddleware.js";
import { createRoomSchema, updateRoomSchema } from "./roomSchema.js";

@injectable()
export class RoomRoutes {
  public router: Router;

  constructor(private roomController: RoomController) {
    this.router = Router({ mergeParams: true });
    this.initializeRoutes();
  }

  private initializeRoutes(): void {
    this.router.get("/", this.roomController.getRooms);
    this.router.get("/:id", this.roomController.getRoomById);
    this.router.post(
      "/",
      validate(createRoomSchema),
      this.roomController.createRoom,
    );
    this.router.post("/:id/duplicate", this.roomController.duplicateRoom);
    this.router.put(
      "/:id",
      validate(updateRoomSchema),
      this.roomController.updateRoom,
    );
    this.router.delete("/:id", this.roomController.deleteRoom);
  }
}

export default RoomRoutes;
