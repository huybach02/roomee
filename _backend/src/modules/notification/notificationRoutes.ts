import { Router } from "express";
import { injectable } from "tsyringe";
import { NotificationController } from "./notificationController.js";
import { authMiddleware } from "../../middlewares/authMiddleware.js";
import { validate } from "../../middlewares/validateMiddleware.js";
import { deviceTokenSchema } from "./notificationSchema.js";

@injectable()
export class NotificationRoutes {
  public router: Router;

  constructor(private notificationController: NotificationController) {
    this.router = Router();
    this.initializeRoutes();
  }

  private initializeRoutes(): void {
    this.router.use(authMiddleware);

    this.router.get("/", this.notificationController.getNotifications);
    this.router.get(
      "/unread-count",
      this.notificationController.getUnreadCount,
    );
    this.router.patch("/read-all", this.notificationController.markAllRead);
    this.router.put(
      "/device-token",
      validate(deviceTokenSchema),
      this.notificationController.registerDeviceToken,
    );
    this.router.get("/:id", this.notificationController.getNotificationById);
    this.router.patch("/:id/read", this.notificationController.markRead);
  }
}

export default NotificationRoutes;
