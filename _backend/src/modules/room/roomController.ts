import { Request, Response, NextFunction } from "express";
import { injectable } from "tsyringe";
import { RoomService } from "./roomService.js";
import {
  CreateRoomDto,
  UpdateRoomDto,
  roomParamSchema,
  roomQuerySchema,
  roomWorkspaceParamSchema,
} from "./roomSchema.js";
import { CustomResponse } from "../../utils/customResponse.js";

@injectable()
export class RoomController {
  constructor(private roomService: RoomService) {}

  public getRooms = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId } = roomWorkspaceParamSchema.parse(req.params);
      const query = roomQuerySchema.parse(req.query);
      const result = await this.roomService.getRooms(
        workspaceId,
        req.user?.sub as string,
        req.user?.role ?? "",
        query,
      );
      CustomResponse.success(res, result, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public getRoomById = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId, id } = roomParamSchema.parse(req.params);
      const room = await this.roomService.getRoomById(
        workspaceId,
        id,
        req.user?.sub as string,
        req.user?.role ?? "",
      );
      CustomResponse.success(res, room, t("common.success"));
    } catch (error) {
      next(error);
    }
  };

  public getAmenitySourceRooms = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId } = roomWorkspaceParamSchema.parse(req.params);
      const rooms = await this.roomService.getAmenitySourceRooms(workspaceId);
      CustomResponse.success(res, rooms, t("room.amenitySourceFetchSuccess"));
    } catch (error) {
      next(error);
    }
  };

  public createRoom = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId } = roomWorkspaceParamSchema.parse(req.params);
      const dto = req.body as CreateRoomDto;
      const room = await this.roomService.createRoom(
        workspaceId,
        req.user?.sub as string,
        req.user?.role ?? "",
        dto,
      );
      CustomResponse.success(res, room, t("room.createSuccess"), 201);
    } catch (error) {
      next(error);
    }
  };

  public duplicateRoom = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId, id } = roomParamSchema.parse(req.params);
      const room = await this.roomService.duplicateRoom(
        workspaceId,
        id,
        req.user?.sub as string,
        req.user?.role ?? "",
      );
      CustomResponse.success(res, room, t("room.duplicateSuccess"), 201);
    } catch (error) {
      next(error);
    }
  };

  public updateRoom = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId, id } = roomParamSchema.parse(req.params);
      const dto = req.body as UpdateRoomDto;
      const room = await this.roomService.updateRoom(
        workspaceId,
        id,
        req.user?.sub as string,
        req.user?.role ?? "",
        dto,
      );
      CustomResponse.success(res, room, t("room.updateSuccess"));
    } catch (error) {
      next(error);
    }
  };

  public deleteRoom = async (
    req: Request,
    res: Response,
    next: NextFunction,
  ): Promise<void> => {
    try {
      const { workspaceId, id } = roomParamSchema.parse(req.params);
      await this.roomService.deleteRoom(
        workspaceId,
        id,
        req.user?.sub as string,
        req.user?.role ?? "",
      );
      CustomResponse.success(res, null, t("room.deleteSuccess"));
    } catch (error) {
      next(error);
    }
  };
}
