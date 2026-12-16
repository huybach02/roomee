import { injectable } from "tsyringe";
import { Room } from "../../entities/room.js";
import { RoomAmenity } from "../../entities/roomAmenity.js";
import { RoomRepository } from "../../repositories/roomRepository.js";
import {
  RoomAmenityInput,
  RoomAmenityRepository,
} from "../../repositories/roomAmenityRepository.js";
import { AmenityRepository } from "../../repositories/amenityRepository.js";
import { ListingRepository } from "../../repositories/listingRepository.js";
import { WorkspaceRepository } from "../../repositories/workspaceRepository.js";
import {
  ImageEntityType,
  ROOM_CODE_MAX_LENGTH,
  RoomStatus,
} from "../../utils/constanst.js";
import { AppError } from "../../utils/appError.js";
import { t } from "../../utils/i18n.js";
import { QueryHelper, FilterSchema } from "../../utils/queryHelper.js";
import { ImageDto, ImageService } from "../../services/imageService.js";
import { AmenityDto, AmenityService } from "../amenity/amenityService.js";
import { RealtimeService } from "../../realtime/realtimeService.js";
import { Rooms } from "../../realtime/realtimeRooms.js";
import {
  RealtimeAction,
  RealtimeEntity,
} from "../../realtime/realtimeTypes.js";
import {
  CreateRoomDto,
  RoomQueryDto,
  UpdateRoomDto,
} from "./roomSchema.js";

export type RoomWithImages = Room & { images: ImageDto[] };

export type RoomDetail = RoomWithImages & {
  amenities: AmenityDto[];
  customAmenities: string[];
};

export interface AmenitySourceRoomDto {
  id: string;
  code: string;
  name: string | null;
  floor: number | null;
  status: RoomStatus;
  amenityCount: number;
  images: ImageDto[];
}

const ROOM_SEARCH_FIELDS = ["room.code", "room.name", "room.description"];

const ROOM_FILTER_SCHEMA: FilterSchema<RoomQueryDto> = {
  status: { operator: "eq", field: "room.status" },
  floor: { operator: "eq", field: "room.floor" },
  minFloor: { operator: "gte", field: "room.floor" },
  maxFloor: { operator: "lte", field: "room.floor" },
  minRentPrice: { operator: "gte", field: "room.rentPrice" },
  maxRentPrice: { operator: "lte", field: "room.rentPrice" },
  minArea: { operator: "gte", field: "room.area" },
  maxArea: { operator: "lte", field: "room.area" },
};

const ROOM_SORT_MAP: Record<string, string> = {
  createdAt: "room.createdAt",
  updatedAt: "room.updatedAt",
  code: "room.code",
  name: "room.name",
  floor: "room.floor",
  area: "room.area",
  rentPrice: "room.rentPrice",
};

@injectable()
export class RoomService {
  constructor(
    private roomRepository: RoomRepository,
    private roomAmenityRepository: RoomAmenityRepository,
    private amenityRepository: AmenityRepository,
    private amenityService: AmenityService,
    private workspaceRepository: WorkspaceRepository,
    private listingRepository: ListingRepository,
    private imageService: ImageService,
    private realtimeService: RealtimeService,
  ) {}

  private buildAmenityPayload(rows: RoomAmenity[]): {
    amenities: AmenityDto[];
    customAmenities: string[];
  } {
    const amenities: AmenityDto[] = [];
    const customAmenities: string[] = [];

    for (const row of rows) {
      if (row.customName) {
        customAmenities.push(row.customName);
        continue;
      }

      if (row.amenity) amenities.push(this.amenityService.toDto(row.amenity));
    }

    return { amenities, customAmenities };
  }

  private async getRoomAmenityPayload(roomId: string): Promise<{
    amenities: AmenityDto[];
    customAmenities: string[];
  }> {
    const rows = await this.roomAmenityRepository.findByRoomIds([roomId]);
    return this.buildAmenityPayload(rows);
  }

  private async buildAmenityItems(dto: {
    amenityIds?: string[];
    customAmenities?: string[];
  }): Promise<RoomAmenityInput[]> {
    const amenityIds = dto.amenityIds ?? [];

    if (amenityIds.length > 0) {
      const validIds = await this.amenityRepository.findActiveIds(amenityIds);

      if (validIds.length !== amenityIds.length) {
        throw AppError.badRequest(t("room.amenityInvalid"));
      }
    }

    return [
      ...amenityIds.map((amenityId, index) => ({
        amenityId,
        customName: null,
        sortOrder: index,
      })),
      ...(dto.customAmenities ?? []).map((customName, index) => ({
        amenityId: null,
        customName,
        sortOrder: amenityIds.length + index,
      })),
    ];
  }

  private async getRoomOrFail(
    workspaceId: string,
    id: string,
  ): Promise<Room> {
    const room = await this.roomRepository.findByIdAndWorkspace(
      id,
      workspaceId,
    );

    if (!room) {
      throw AppError.notFound(t("room.notFound"));
    }

    return room;
  }

  private async ensureUniqueCode(
    workspaceId: string,
    code: string,
    excludeId?: string,
  ): Promise<void> {
    const qb = this.roomRepository
      .createQueryBuilder("room")
      .where("room.workspaceId = :workspaceId", { workspaceId })
      .andWhere("room.code = :code", { code });

    if (excludeId) {
      qb.andWhere("room.id != :excludeId", { excludeId });
    }

    const exists = await qb.getExists();
    if (exists) {
      throw AppError.conflict(t("room.codeAlreadyExists", { code }));
    }
  }

  private async generateDuplicateCode(
    workspaceId: string,
    sourceCode: string,
  ): Promise<string> {
    let index = 1;

    while (true) {
      const suffix = index === 1 ? "_COPY" : `_COPY${index}`;
      const base = sourceCode.slice(0, ROOM_CODE_MAX_LENGTH - suffix.length);
      const candidate = `${base}${suffix}`;

      const exists = await this.roomRepository
        .createQueryBuilder("room")
        .where("room.workspaceId = :workspaceId", { workspaceId })
        .andWhere("room.code = :code", { code: candidate })
        .getExists();

      if (!exists) return candidate;
      index++;
    }
  }

  private async syncWorkspaceRoomCount(workspaceId: string): Promise<void> {
    const workspace = await this.workspaceRepository.findOneBy({
      id: workspaceId,
    });
    if (!workspace) return;

    workspace.numberOfRooms = await this.roomRepository.countBy({
      workspaceId,
    });
    const savedWorkspace = await this.workspaceRepository.save(workspace);

    this.realtimeService.emit(Rooms.workspace(workspaceId), {
      entity: RealtimeEntity.WORKSPACE,
      action: RealtimeAction.UPDATED,
      id: savedWorkspace.id,
      workspaceId: savedWorkspace.id,
      version: savedWorkspace.updatedAt,
    });
  }

  public async getRooms(
    workspaceId: string,
    userId: string,
    userRole: string,
    query: RoomQueryDto,
  ): Promise<{
    data: RoomWithImages[];
    total: number;
    page: number;
    limit: number;
    totalPages: number;
  }> {

    const qb = this.roomRepository
      .createQueryBuilder("room")
      .where("room.workspaceId = :workspaceId", { workspaceId });

    QueryHelper.applySearch(qb, query.search, ROOM_SEARCH_FIELDS);
    QueryHelper.applyFilters(qb, query, ROOM_FILTER_SCHEMA);

    QueryHelper.applySorting(
      qb,
      QueryHelper.parseSort(
        query.sort,
        query.sortBy
          ? [{ field: query.sortBy, order: query.sortOrder }]
          : undefined,
      ),
      ROOM_SORT_MAP,
      {},
      { field: "room.code", order: "ASC" },
    );

    const paginated = await QueryHelper.paginate(
      qb,
      query.page,
      query.limit,
      query.all,
    );

    const imagesMap = await this.imageService.getImagesMap(
      ImageEntityType.ROOM,
      paginated.data.map((room) => room.id),
    );

    return {
      ...paginated,
      data: paginated.data.map((room) => ({
        ...room,
        images: imagesMap.get(room.id) ?? [],
      })),
    };
  }

  public async getRoomById(
    workspaceId: string,
    id: string,
    userId: string,
    userRole: string,
  ): Promise<RoomDetail> {
    const room = await this.getRoomOrFail(workspaceId, id);

    const [images, amenityPayload] = await Promise.all([
      this.imageService.getImagesByEntity(ImageEntityType.ROOM, room.id),
      this.getRoomAmenityPayload(room.id),
    ]);

    return {
      ...room,
      images,
      ...amenityPayload,
    };
  }

  public async getAmenitySourceRooms(
    workspaceId: string,
  ): Promise<AmenitySourceRoomDto[]> {
    const rooms =
      await this.roomRepository.findByWorkspaceWithAmenities(workspaceId);

    if (rooms.length === 0) return [];

    const roomIds = rooms.map((room) => room.id);
    const [counts, imagesMap] = await Promise.all([
      this.roomAmenityRepository.countByRoomIds(roomIds),
      this.imageService.getImagesMap(ImageEntityType.ROOM, roomIds),
    ]);

    return rooms.map((room) => ({
      id: room.id,
      code: room.code,
      name: room.name,
      floor: room.floor,
      status: room.status,
      amenityCount: counts.get(room.id) ?? 0,
      images: imagesMap.get(room.id) ?? [],
    }));
  }

  public async createRoom(
    workspaceId: string,
    userId: string,
    userRole: string,
    dto: CreateRoomDto,
  ): Promise<RoomDetail> {
    await this.ensureUniqueCode(workspaceId, dto.code);

    if (dto.images && dto.images.length > 0) {
      await this.imageService.validatePaths({
        paths: dto.images,
        userId,
      });
    }

    // Validate tiện nghi trước khi ghi phòng để không tạo phòng mồ côi khi payload sai.
    const amenityItems = await this.buildAmenityItems(dto);

    const room = this.roomRepository.create({
      workspaceId,
      code: dto.code,
      name: dto.name ?? null,
      floor: dto.floor ?? null,
      area: dto.area ?? null,
      rentPrice: dto.rentPrice,
      deposit: dto.deposit,
      maxOccupants: dto.maxOccupants,
      status: dto.status,
      description: dto.description ?? null,
    });

    const savedRoom = await this.roomRepository.save(room);
    const images = dto.images?.length
      ? await this.imageService.syncImages({
          entityType: ImageEntityType.ROOM,
          entityId: savedRoom.id,
          paths: dto.images,
          userId,
          workspaceId,
        })
      : [];

    await this.roomAmenityRepository.replaceForRoom(savedRoom.id, amenityItems);
    const amenityPayload = await this.getRoomAmenityPayload(savedRoom.id);

    const result: RoomDetail = {
      ...savedRoom,
      images,
      ...amenityPayload,
    };

    await this.syncWorkspaceRoomCount(workspaceId);

    this.realtimeService.emit(Rooms.workspace(workspaceId), {
      entity: RealtimeEntity.ROOM,
      action: RealtimeAction.CREATED,
      id: result.id,
      workspaceId,
      version: result.updatedAt,
    });

    return result;
  }

  public async duplicateRoom(
    workspaceId: string,
    id: string,
    userId: string,
    userRole: string,
  ): Promise<RoomDetail> {
    const sourceRoom = await this.getRoomOrFail(workspaceId, id);
    const code = await this.generateDuplicateCode(workspaceId, sourceRoom.code);

    const room = this.roomRepository.create({
      workspaceId,
      code,
      name: sourceRoom.name,
      floor: sourceRoom.floor,
      area: sourceRoom.area,
      rentPrice: sourceRoom.rentPrice,
      deposit: sourceRoom.deposit,
      maxOccupants: sourceRoom.maxOccupants,
      status: RoomStatus.AVAILABLE,
      description: sourceRoom.description,
    });

    const savedRoom = await this.roomRepository.save(room);

    let images: ImageDto[] = [];
    try {
      images = await this.imageService.duplicateImagesByEntity({
        sourceEntityType: ImageEntityType.ROOM,
        sourceEntityId: sourceRoom.id,
        targetEntityType: ImageEntityType.ROOM,
        targetEntityId: savedRoom.id,
        userId,
      });
      await this.roomAmenityRepository.copyByRoom(sourceRoom.id, savedRoom.id);
    } catch (error) {
      await this.roomRepository.remove(savedRoom);
      throw error;
    }

    const amenityPayload = await this.getRoomAmenityPayload(savedRoom.id);

    const result: RoomDetail = {
      ...savedRoom,
      images,
      ...amenityPayload,
    };

    await this.syncWorkspaceRoomCount(workspaceId);

    this.realtimeService.emit(Rooms.workspace(workspaceId), {
      entity: RealtimeEntity.ROOM,
      action: RealtimeAction.CREATED,
      id: result.id,
      workspaceId,
      version: result.updatedAt,
    });

    return result;
  }

  public async updateRoom(
    workspaceId: string,
    id: string,
    userId: string,
    userRole: string,
    dto: UpdateRoomDto,
  ): Promise<RoomDetail> {
    const room = await this.getRoomOrFail(workspaceId, id);

    if (dto.code && dto.code !== room.code) {
      await this.ensureUniqueCode(workspaceId, dto.code, room.id);
    }

    const { images, amenityIds, customAmenities, ...roomData } = dto;
    const amenityTouched =
      amenityIds !== undefined || customAmenities !== undefined;
    const amenityItems = amenityTouched
      ? await this.buildAmenityItems({ amenityIds, customAmenities })
      : null;

    if (images !== undefined) {
      await this.imageService.validatePaths({
        entityType: ImageEntityType.ROOM,
        entityId: room.id,
        paths: images,
        userId,
      });
    }

    this.roomRepository.merge(room, roomData);
    await this.roomRepository.save(room);

    if (images !== undefined) {
      await this.imageService.syncImages({
        entityType: ImageEntityType.ROOM,
        entityId: room.id,
        paths: images,
        userId,
        workspaceId,
      });
    }

    if (amenityItems) {
      await this.roomAmenityRepository.replaceForRoom(room.id, amenityItems);
    }

    const updatedRoom = await this.getRoomById(
      workspaceId,
      id,
      userId,
      userRole,
    );

    this.realtimeService.emit(Rooms.workspace(workspaceId), {
      entity: RealtimeEntity.ROOM,
      action: RealtimeAction.UPDATED,
      id: updatedRoom.id,
      workspaceId,
      version: updatedRoom.updatedAt,
    });

    if (await this.listingRepository.existsBy({ roomId: room.id })) {
      this.realtimeService.emit(Rooms.workspace(workspaceId), {
        entity: RealtimeEntity.LISTING,
        action: RealtimeAction.BULK_CHANGED,
        workspaceId,
        version: updatedRoom.updatedAt,
      });
    }

    return updatedRoom;
  }

  public async deleteRoom(
    workspaceId: string,
    id: string,
    userId: string,
    userRole: string,
  ): Promise<boolean> {
    const room = await this.getRoomOrFail(workspaceId, id);

    await this.roomRepository.softRemove(room);
    await this.imageService.removeByEntity(ImageEntityType.ROOM, room.id);

    const listing = await this.listingRepository.findOneBy({ roomId: room.id });
    if (listing) {
      await this.listingRepository.softRemove(listing);
      await this.imageService.removeByEntity(
        ImageEntityType.LISTING,
        listing.id,
      );
    }

    await this.syncWorkspaceRoomCount(workspaceId);

    this.realtimeService.emit(Rooms.workspace(workspaceId), {
      entity: RealtimeEntity.ROOM,
      action: RealtimeAction.DELETED,
      id: room.id,
      workspaceId,
    });
    if (listing) {
      this.realtimeService.emit(Rooms.workspace(workspaceId), {
        entity: RealtimeEntity.LISTING,
        action: RealtimeAction.DELETED,
        id: listing.id,
        workspaceId,
      });
    }

    return true;
  }
}
