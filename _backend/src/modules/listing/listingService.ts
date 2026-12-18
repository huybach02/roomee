import { injectable } from "tsyringe";
import { QueryFailedError } from "typeorm";
import { Listing } from "../../entities/listing.js";
import { Room } from "../../entities/room.js";
import { Workspace } from "../../entities/workspace.js";
import {
  ListingRepository,
  ListingRoomOption,
} from "../../repositories/listingRepository.js";
import { RoomRepository } from "../../repositories/roomRepository.js";
import { ServiceFeeRepository } from "../../repositories/serviceFeeRepository.js";
import { WorkspaceRepository } from "../../repositories/workspaceRepository.js";
import { RealtimeService } from "../../realtime/realtimeService.js";
import { Rooms } from "../../realtime/realtimeRooms.js";
import {
  RealtimeAction,
  RealtimeEntity,
} from "../../realtime/realtimeTypes.js";
import { ImageDto, ImageService } from "../../services/imageService.js";
import { AppError } from "../../utils/appError.js";
import {
  ImageEntityType,
  LISTING_PUSH_COOLDOWN_HOURS,
  LISTING_TITLE_MAX_LENGTH,
  ListingDisplayState,
  ListingGenderPreference,
  ListingStatus,
  RoomStatus,
  ServiceFeeChargeType,
  WorkspaceType,
} from "../../utils/constanst.js";
import { t } from "../../utils/i18n.js";
import { FilterSchema, QueryHelper } from "../../utils/queryHelper.js";
import { AmenityDto } from "../amenity/amenityService.js";
import { RoomDetail, RoomService } from "../room/roomService.js";
import {
  CreateListingDto,
  ListingQueryDto,
  UpdateListingDto,
  UpdateListingStatusDto,
} from "./listingSchema.js";

export interface ListingRoomDto {
  id: string;
  code: string;
  name: string | null;
  status: RoomStatus;
  rentPrice: number;
  deposit: number;
}

export interface ListingItemDto {
  id: string;
  workspaceId: string;
  room: ListingRoomDto;
  title: string | null;
  rentPrice: number;
  availableFrom: string | null;
  coverImageUrl: string | null;
  status: ListingStatus;
  displayState: ListingDisplayState;
  publishedAt: Date | null;
  pushedAt: Date | null;
  /** Thời điểm sớm nhất được đẩy tin lần nữa (null = chưa từng đăng). */
  nextPushAt: Date | null;
  createdAt: Date;
  updatedAt: Date;
}

export type ListingContent = Pick<
  Listing,
  | "title"
  | "description"
  | "rentPrice"
  | "deposit"
  | "availableFrom"
  | "minLeaseMonths"
  | "genderPreference"
  | "pushedAt"
>;

export interface AdministrativeUnitDto {
  id: number;
  code: number;
  fullName: string;
  fullNameEn: string | null;
  codeName: string;
}

export interface ListingDetailDto extends ListingContent {
  images: ImageDto[];
  room: {
    floor: number | null;
    area: number | null;
    maxOccupants: number;
    amenities: AmenityDto[];
    customAmenities: string[];
  };
  serviceFees: {
    name: string;
    chargeType: ServiceFeeChargeType;
    unit: string | null;
    price: number;
  }[];
  workspace: {
    id: string;
    name: string;
    type: WorkspaceType;
    icon: string | null;
    color: string | null;
    description: string | null;
    images: ImageDto[];
    address: string;
    province: AdministrativeUnitDto;
    ward: AdministrativeUnitDto;
    contactName: string;
    contactPhone: string;
    contactZalo: string | null;
  };
}

export interface ListingWithDetailDto extends ListingItemDto {
  detail: ListingDetailDto;
}

export interface ListingRoomSourceDto {
  room: ListingRoomDto;
  detail: ListingDetailDto;
}

const SUGGESTED_TITLE_KEYS: Record<WorkspaceType, string> = {
  [WorkspaceType.RENTED_ROOM]: "listing.suggestedTitle.rentedRoom",
  [WorkspaceType.APARTMENT_MINI_HOUSE]: "listing.suggestedTitle.apartment",
  [WorkspaceType.DORMITORY]: "listing.suggestedTitle.dormitory",
};

const LISTING_SEARCH_FIELDS = ["listing.title", "room.code", "room.name"];

const LISTING_FILTER_SCHEMA: FilterSchema<ListingQueryDto> = {
  status: { operator: "eq", field: "listing.status" },
};

const PUSH_BLOCKED_KEYS: Record<
  Exclude<ListingDisplayState, ListingDisplayState.VISIBLE>,
  string
> = {
  [ListingDisplayState.DRAFT]: "listing.pushBlocked.notPublished",
  [ListingDisplayState.HIDDEN]: "listing.pushBlocked.notPublished",
  [ListingDisplayState.ROOM_UNAVAILABLE]: "listing.pushBlocked.roomUnavailable",
  [ListingDisplayState.ROOM_INACTIVE]: "listing.pushBlocked.roomInactive",
  [ListingDisplayState.WORKSPACE_INACTIVE]:
    "listing.pushBlocked.workspaceInactive",
};

const PUSH_COOLDOWN_MS = LISTING_PUSH_COOLDOWN_HOURS * 60 * 60 * 1000;

/** Ngày hôm nay (YYYY-MM-DD) theo giờ Việt Nam. */
export function todayInVietnam(): string {
  return new Intl.DateTimeFormat("en-CA", {
    timeZone: "Asia/Ho_Chi_Minh",
  }).format(new Date());
}

function isRoomAlreadyListedError(error: unknown): boolean {
  if (!(error instanceof QueryFailedError)) return false;
  const { code, constraint } = error.driverError as {
    code?: string;
    constraint?: string;
  };
  return code === "23505" && constraint === "UQ_listings_room_active";
}

export function toUnitDto(unit: AdministrativeUnitDto): AdministrativeUnitDto {
  return {
    id: unit.id,
    code: unit.code,
    fullName: unit.fullName,
    fullNameEn: unit.fullNameEn,
    codeName: unit.codeName,
  };
}

export interface ListingDetailRoomSnapshot {
  floor: number | null;
  area: number | null;
  maxOccupants: number;
  amenities: AmenityDto[];
  customAmenities: string[];
}

/** Dựng `ListingDetailDto` công khai dùng chung cho quản lý tin và Trang chủ. */
export async function buildListingDetailDto(params: {
  content: ListingContent;
  images: ImageDto[];
  room: ListingDetailRoomSnapshot;
  workspace: Workspace;
  imageService: ImageService;
  serviceFeeRepository: ServiceFeeRepository;
}): Promise<ListingDetailDto> {
  const { content, images, room, workspace, imageService, serviceFeeRepository } =
    params;
  const [workspaceImages, serviceFees] = await Promise.all([
    imageService.getImagesByEntity(ImageEntityType.WORKSPACE, workspace.id),
    serviceFeeRepository.findAllByWorkspace(workspace.id),
  ]);

  return {
    title: content.title,
    description: content.description,
    rentPrice: content.rentPrice,
    deposit: content.deposit,
    availableFrom: content.availableFrom,
    minLeaseMonths: content.minLeaseMonths,
    genderPreference: content.genderPreference,
    pushedAt: content.pushedAt,
    images,
    room: {
      floor: room.floor,
      area: room.area,
      maxOccupants: room.maxOccupants,
      amenities: room.amenities,
      customAmenities: room.customAmenities,
    },
    serviceFees: serviceFees
      .filter((fee) => fee.isActive)
      .map((fee) => ({
        name: fee.name,
        chargeType: fee.chargeType,
        unit: fee.unit,
        price: fee.price,
      })),
    workspace: {
      id: workspace.id,
      name: workspace.name,
      type: workspace.type,
      icon: workspace.icon,
      color: workspace.color,
      description: workspace.description,
      images: workspaceImages,
      address: workspace.address,
      province: toUnitDto(workspace.province),
      ward: toUnitDto(workspace.ward),
      contactName: workspace.contactName,
      contactPhone: workspace.contactPhone,
      contactZalo: workspace.contactZalo,
    },
  };
}

@injectable()
export class ListingService {
  constructor(
    private listingRepository: ListingRepository,
    private workspaceRepository: WorkspaceRepository,
    private roomRepository: RoomRepository,
    private serviceFeeRepository: ServiceFeeRepository,
    private roomService: RoomService,
    private imageService: ImageService,
    private realtimeService: RealtimeService,
  ) {}

  private getDisplayState(
    listing: Listing,
    workspace: Workspace,
  ): ListingDisplayState {
    if (listing.status === ListingStatus.DRAFT) {
      return ListingDisplayState.DRAFT;
    }
    if (listing.status === ListingStatus.HIDDEN) {
      return ListingDisplayState.HIDDEN;
    }
    if (workspace.status !== 1) return ListingDisplayState.WORKSPACE_INACTIVE;
    if (listing.room.status === RoomStatus.INACTIVE) {
      return ListingDisplayState.ROOM_INACTIVE;
    }
    if (listing.room.status === RoomStatus.AVAILABLE) {
      return ListingDisplayState.VISIBLE;
    }

    // Phòng sắp trống: vẫn hiển thị khi ngày trống chưa qua.
    return listing.availableFrom !== null &&
      listing.availableFrom >= todayInVietnam()
      ? ListingDisplayState.VISIBLE
      : ListingDisplayState.ROOM_UNAVAILABLE;
  }

  private toRoomDto(room: Room): ListingRoomDto {
    return {
      id: room.id,
      code: room.code,
      name: room.name,
      status: room.status,
      rentPrice: room.rentPrice,
      deposit: room.deposit,
    };
  }

  private toItemDto(
    listing: Listing,
    workspace: Workspace,
    images: ImageDto[],
  ): ListingItemDto {
    return {
      id: listing.id,
      workspaceId: listing.workspaceId,
      room: this.toRoomDto(listing.room),
      title: listing.title,
      rentPrice: listing.rentPrice,
      availableFrom: listing.availableFrom,
      coverImageUrl: images[0]?.url ?? null,
      status: listing.status,
      displayState: this.getDisplayState(listing, workspace),
      publishedAt: listing.publishedAt,
      pushedAt: listing.pushedAt,
      nextPushAt: listing.pushedAt
        ? new Date(listing.pushedAt.getTime() + PUSH_COOLDOWN_MS)
        : null,
      createdAt: listing.createdAt,
      updatedAt: listing.updatedAt,
    };
  }

  /** Nhóm B / C luôn đọc từ phòng và workspace tại thời điểm gọi. */
  private async buildDetailDto(
    content: ListingContent,
    images: ImageDto[],
    room: RoomDetail,
    workspace: Workspace,
  ): Promise<ListingDetailDto> {
    return buildListingDetailDto({
      content,
      images,
      room,
      workspace,
      imageService: this.imageService,
      serviceFeeRepository: this.serviceFeeRepository,
    });
  }

  /** VD: "Phòng trọ 25m² - Phường X". */
  private suggestTitle(room: Room, workspace: Workspace): string {
    const typeLabel = t(SUGGESTED_TITLE_KEYS[workspace.type]);
    const label = room.area ? `${typeLabel} ${room.area}m²` : typeLabel;
    return `${label} - ${workspace.ward.fullName}`.slice(
      0,
      LISTING_TITLE_MAX_LENGTH,
    );
  }

  public async getListings(
    workspaceId: string,
    query: ListingQueryDto,
  ): Promise<{
    data: ListingItemDto[];
    total: number;
    page: number;
    limit: number;
    totalPages: number;
  }> {
    const workspace = await this.workspaceRepository.findOneBy({
      id: workspaceId,
    });
    if (!workspace) {
      throw AppError.notFound(t("workspace.notFound"));
    }

    const qb = this.listingRepository.queryByWorkspace(workspaceId);

    QueryHelper.applySearch(qb, query.search, LISTING_SEARCH_FIELDS);
    QueryHelper.applyFilters(qb, query, LISTING_FILTER_SCHEMA);

    // PostgreSQL xếp NULL lên trước khi DESC: tin nháp nằm trên cùng, sau đó là tin mới đẩy.
    qb.orderBy("listing.pushedAt", "DESC").addOrderBy(
      "listing.createdAt",
      "DESC",
    );

    const paginated = await QueryHelper.paginate(
      qb,
      query.page,
      query.limit,
      query.all,
    );

    const imagesMap = await this.imageService.getImagesMap(
      ImageEntityType.LISTING,
      paginated.data.map((listing) => listing.id),
    );

    return {
      ...paginated,
      data: paginated.data.map((listing) =>
        this.toItemDto(listing, workspace, imagesMap.get(listing.id) ?? []),
      ),
    };
  }

  public async getRoomOptions(
    workspaceId: string,
  ): Promise<ListingRoomOption[]> {
    return this.listingRepository.findRoomOptions(workspaceId);
  }

  public async getRoomSource(
    workspaceId: string,
    roomId: string,
    userId: string,
    userRole: string,
  ): Promise<ListingRoomSourceDto> {
    const [room, workspace] = await Promise.all([
      this.roomService.getRoomById(workspaceId, roomId, userId, userRole),
      this.workspaceRepository.findByIdWithRelations(workspaceId),
    ]);
    if (!workspace) {
      throw AppError.notFound(t("workspace.notFound"));
    }

    const detail = await this.buildDetailDto(
      {
        title: this.suggestTitle(room, workspace),
        description: room.description,
        rentPrice: room.rentPrice,
        deposit: room.deposit,
        availableFrom: null,
        minLeaseMonths: null,
        genderPreference: ListingGenderPreference.ANY,
        pushedAt: null,
      },
      room.images,
      room,
      workspace,
    );

    return { room: this.toRoomDto(room), detail };
  }

  private async getListingOrFail(
    workspaceId: string,
    id: string,
  ): Promise<Listing> {
    const listing = await this.listingRepository
      .queryByWorkspace(workspaceId)
      .andWhere("listing.id = :id", { id })
      .getOne();
    if (!listing) {
      throw AppError.notFound(t("listing.notFound"));
    }
    return listing;
  }

  public async getListingById(
    workspaceId: string,
    id: string,
    userId: string,
    userRole: string,
  ): Promise<ListingWithDetailDto> {
    const [listing, workspace] = await Promise.all([
      this.getListingOrFail(workspaceId, id),
      this.workspaceRepository.findByIdWithRelations(workspaceId),
    ]);
    if (!workspace) {
      throw AppError.notFound(t("workspace.notFound"));
    }

    const [images, room] = await Promise.all([
      this.imageService.getImagesByEntity(ImageEntityType.LISTING, listing.id),
      this.roomService.getRoomById(
        workspaceId,
        listing.roomId,
        userId,
        userRole,
      ),
    ]);

    return {
      ...this.toItemDto(listing, workspace, images),
      detail: await this.buildDetailDto(listing, images, room, workspace),
    };
  }

  /** Điều kiện bắt buộc để tin được đăng; tin nháp không cần. */
  private ensurePublishable(
    content: Pick<
      ListingContent,
      "title" | "description" | "rentPrice" | "availableFrom"
    >,
    imageCount: number,
    room: Room,
  ): void {
    const errors: { field: string; message: string }[] = [];
    const addError = (field: string, key: string) =>
      errors.push({ field, message: t(`listing.${key}`) });

    if (room.status === RoomStatus.INACTIVE) addError("roomId", "roomInactive");
    if (!content.title) addError("title", "titleRequired");
    if (!content.description) addError("description", "descriptionRequired");
    if (content.rentPrice <= 0) addError("rentPrice", "rentPriceRequired");
    if (imageCount === 0) addError("images", "imageRequired");

    const isRoomNotVacant =
      room.status === RoomStatus.OCCUPIED ||
      room.status === RoomStatus.MAINTENANCE;
    if (
      isRoomNotVacant &&
      (!content.availableFrom || content.availableFrom < todayInVietnam())
    ) {
      addError("availableFrom", "availableFromRequired");
    }

    if (errors.length > 0) {
      throw AppError.badRequest(errors[0].message, errors);
    }
  }

  public async createListing(
    workspaceId: string,
    userId: string,
    dto: CreateListingDto,
  ): Promise<ListingItemDto> {
    const [room, workspace, isRoomListed] = await Promise.all([
      this.roomRepository.findByIdAndWorkspace(dto.roomId, workspaceId),
      this.workspaceRepository.findOneBy({ id: workspaceId }),
      this.listingRepository.existsBy({ roomId: dto.roomId }),
    ]);
    if (!workspace) {
      throw AppError.notFound(t("workspace.notFound"));
    }
    if (!room) {
      throw AppError.notFound(t("room.notFound"));
    }

    const roomAlreadyListed = () =>
      AppError.conflict(t("listing.roomAlreadyListed", { code: room.code }));
    if (isRoomListed) throw roomAlreadyListed();

    const isPublished = dto.status === ListingStatus.PUBLISHED;
    const now = isPublished ? new Date() : null;
    const listing = this.listingRepository.create({
      workspaceId,
      roomId: room.id,
      title: dto.title ?? null,
      description: dto.description ?? null,
      rentPrice: dto.rentPrice,
      deposit: dto.deposit,
      availableFrom: dto.availableFrom ?? null,
      minLeaseMonths: dto.minLeaseMonths ?? null,
      genderPreference: dto.genderPreference,
      status: dto.status,
      publishedAt: now,
      pushedAt: now,
    });
    if (isPublished) {
      this.ensurePublishable(listing, dto.images.length, room);
    }

    const imagePaths = await this.imageService.prepareListingImages({
      paths: dto.images,
      roomId: room.id,
      workspaceId,
      userId,
    });

    try {
      await this.listingRepository.save(listing);
    } catch (error) {
      if (isRoomAlreadyListedError(error)) throw roomAlreadyListed();
      throw error;
    }

    let images: ImageDto[];
    try {
      images = await this.imageService.syncImages({
        entityType: ImageEntityType.LISTING,
        entityId: listing.id,
        paths: imagePaths,
        userId,
        workspaceId,
      });
    } catch (error) {
      await this.listingRepository.remove(listing);
      throw error;
    }

    this.realtimeService.emit(Rooms.workspace(workspaceId), {
      entity: RealtimeEntity.LISTING,
      action: RealtimeAction.CREATED,
      id: listing.id,
      workspaceId,
      version: listing.updatedAt,
    });

    listing.room = room;
    return this.toItemDto(listing, workspace, images);
  }

  public async updateListing(
    workspaceId: string,
    id: string,
    userId: string,
    dto: UpdateListingDto,
  ): Promise<ListingItemDto> {
    const [listing, workspace, currentImages] = await Promise.all([
      this.getListingOrFail(workspaceId, id),
      this.workspaceRepository.findOneBy({ id: workspaceId }),
      this.imageService.getImagesByEntity(ImageEntityType.LISTING, id),
    ]);
    if (!workspace) {
      throw AppError.notFound(t("workspace.notFound"));
    }

    const { images: imagePaths, status = listing.status, ...content } = dto;
    const isPublishing =
      listing.status === ListingStatus.DRAFT &&
      status === ListingStatus.PUBLISHED;
    if (status !== listing.status && !isPublishing) {
      throw AppError.badRequest(t("listing.invalidStatusTransition"));
    }

    this.listingRepository.merge(listing, content);
    listing.status = status;
    if (status === ListingStatus.PUBLISHED) {
      this.ensurePublishable(
        listing,
        (imagePaths ?? currentImages).length,
        listing.room,
      );
    }
    if (isPublishing) {
      listing.publishedAt = listing.pushedAt = new Date();
    }

    let images = currentImages;
    if (imagePaths) {
      const paths = await this.imageService.prepareListingImages({
        paths: imagePaths,
        roomId: listing.roomId,
        listingId: listing.id,
        workspaceId,
        userId,
      });
      images = await this.imageService.syncImages({
        entityType: ImageEntityType.LISTING,
        entityId: listing.id,
        paths,
        userId,
        workspaceId,
      });
    }

    listing.updatedAt = new Date();
    await this.listingRepository.save(listing);

    this.emitChanged(
      listing,
      isPublishing ? RealtimeAction.BULK_CHANGED : RealtimeAction.UPDATED,
    );
    return this.toItemDto(listing, workspace, images);
  }

  public async updateListingStatus(
    workspaceId: string,
    id: string,
    status: UpdateListingStatusDto["status"],
  ): Promise<ListingItemDto> {
    const [listing, workspace, images] = await Promise.all([
      this.getListingOrFail(workspaceId, id),
      this.workspaceRepository.findOneBy({ id: workspaceId }),
      this.imageService.getImagesByEntity(ImageEntityType.LISTING, id),
    ]);
    if (!workspace) {
      throw AppError.notFound(t("workspace.notFound"));
    }

    if (listing.status === ListingStatus.DRAFT || listing.status === status) {
      throw AppError.badRequest(t("listing.invalidStatusTransition"));
    }
    if (status === ListingStatus.PUBLISHED) {
      this.ensurePublishable(listing, images.length, listing.room);

      const now = new Date();
      if (
        !listing.pushedAt ||
        now.getTime() - listing.pushedAt.getTime() >= PUSH_COOLDOWN_MS
      ) {
        listing.pushedAt = now;
      }
    }

    listing.status = status;
    await this.listingRepository.save(listing);

    this.emitChanged(listing, RealtimeAction.BULK_CHANGED);
    return this.toItemDto(listing, workspace, images);
  }

  public async pushListing(
    workspaceId: string,
    id: string,
    userId: string,
  ): Promise<ListingItemDto> {
    const [listing, workspace, images] = await Promise.all([
      this.getListingOrFail(workspaceId, id),
      this.workspaceRepository.findOneBy({ id: workspaceId }),
      this.imageService.getImagesByEntity(ImageEntityType.LISTING, id),
    ]);
    if (!workspace) {
      throw AppError.notFound(t("workspace.notFound"));
    }

    const displayState = this.getDisplayState(listing, workspace);
    if (displayState !== ListingDisplayState.VISIBLE) {
      throw AppError.conflict(t(PUSH_BLOCKED_KEYS[displayState]));
    }

    const now = new Date();
    const isPushed = await this.listingRepository.pushIfDue(
      id,
      userId,
      now,
      PUSH_COOLDOWN_MS,
    );
    const fresh = await this.getListingOrFail(workspaceId, id);
    if (!isPushed) {
      const waitMs =
        (fresh.pushedAt?.getTime() ?? 0) + PUSH_COOLDOWN_MS - now.getTime();
      throw AppError.tooManyRequests(
        t("listing.pushCooldown", {
          hours: Math.max(1, Math.ceil(waitMs / (60 * 60 * 1000))),
        }),
      );
    }

    this.emitChanged(fresh, RealtimeAction.BULK_CHANGED);
    return this.toItemDto(fresh, workspace, images);
  }

  public async deleteListing(workspaceId: string, id: string): Promise<void> {
    const listing = await this.getListingOrFail(workspaceId, id);

    await this.listingRepository.softRemove(listing);
    await this.imageService.removeByEntity(ImageEntityType.LISTING, id);

    this.realtimeService.emit(Rooms.workspace(workspaceId), {
      entity: RealtimeEntity.LISTING,
      action: RealtimeAction.DELETED,
      id,
      workspaceId,
    });
  }

  private emitChanged(
    listing: Listing,
    action: typeof RealtimeAction.UPDATED | typeof RealtimeAction.BULK_CHANGED,
  ): void {
    this.realtimeService.emit(Rooms.workspace(listing.workspaceId), {
      entity: RealtimeEntity.LISTING,
      action,
      id: listing.id,
      workspaceId: listing.workspaceId,
      version: listing.updatedAt,
    });
  }
}
