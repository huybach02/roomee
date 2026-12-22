import { Application, Router } from "express";
import { injectable } from "tsyringe";
import AuthRoutes from "./modules/auth/authRoutes.js";
import GeneralRoutes from "./modules/general/generalRoutes.js";
import AmenityRoutes from "./modules/amenity/amenityRoutes.js";
import WorkspaceRoutes from "./modules/workspace/workspaceRoutes.js";
import NotificationRoutes from "./modules/notification/notificationRoutes.js";
import HomeListingRoutes from "./modules/homeListing/homeListingRoutes.js";
import ChatRoutes from "./modules/chat/chatRoutes.js";
import { API_PREFIX } from "./utils/constanst.js";

@injectable()
export class Routes {
  constructor(
    private authRoutes: AuthRoutes,
    private generalRoutes: GeneralRoutes,
    private amenityRoutes: AmenityRoutes,
    private workspaceRoutes: WorkspaceRoutes,
    private notificationRoutes: NotificationRoutes,
    private homeListingRoutes: HomeListingRoutes,
    private chatRoutes: ChatRoutes,
  ) {}

  public register(app: Application): void {
    const apiRouter = Router();
    app.use(API_PREFIX, apiRouter);

    apiRouter.use("/auth", this.authRoutes.router);
    apiRouter.use("/general", this.generalRoutes.router);
    apiRouter.use("/amenities", this.amenityRoutes.router);
    apiRouter.use("/workspaces", this.workspaceRoutes.router);
    apiRouter.use("/notifications", this.notificationRoutes.router);
    apiRouter.use("/listings", this.homeListingRoutes.router);
    apiRouter.use("/chat", this.chatRoutes.router);
  }
}
