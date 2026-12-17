import { Request, Response, NextFunction } from "express";
import { injectable } from "tsyringe";
import { NotificationService } from "./notificationService.js";
import {
  DeviceTokenDto,
  notificationIdParamSchema,
  notificationQuerySchema,
} from "./notificationSchema.js";
import { CustomResponse } from "../../utils/customResponse.js";
import { t } from "../../utils/i18n.js";

@injectable()
export class NotificationController {
  constructor(private notificationService: NotificationService) {}

  public getNotifications = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const query = notificationQuerySchema.parse(req.query);
      const result = await this.notificationService.getNotifications(
        req.user?.sub as string,
        query,
      );
      CustomResponse.success(res, result, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public getUnreadCount = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const count = await this.notificationService.getUnreadCount(
        req.user?.sub as string,
      );
      CustomResponse.success(res, { count }, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public getNotificationById = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { id } = notificationIdParamSchema.parse(req.params);
      const notification = await this.notificationService.getNotificationById(
        req.user?.sub as string,
        id,
      );
      CustomResponse.success(res, notification, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public markRead = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { id } = notificationIdParamSchema.parse(req.params);
      const unreadCount = await this.notificationService.markRead(
        req.user?.sub as string,
        id,
      );
      CustomResponse.success(res, { unreadCount }, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public markAllRead = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const unreadCount = await this.notificationService.markAllRead(
        req.user?.sub as string,
      );
      CustomResponse.success(res, { unreadCount }, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public registerDeviceToken = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { fcmToken } = req.body as DeviceTokenDto;
      await this.notificationService.registerDeviceToken(
        req.user?.sid,
        fcmToken,
        req.locale,
      );
      CustomResponse.success(res, null, t("common.success"));
    } catch (error) {
      next(error);
    }
  };
}
