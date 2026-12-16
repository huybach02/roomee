import { injectable } from "tsyringe";
import { Listing } from "../../entities/listing.js";
import { Workspace } from "../../entities/workspace.js";
import { ListingRepository } from "../../repositories/listingRepository.js";
import { WorkspaceRepository } from "../../repositories/workspaceRepository.js";
import { ImageDto, ImageService } from "../../services/imageService.js";
import { AppError } from "../../utils/appError.js";
import {
  ImageEntityType,
  LISTING_PUSH_COOLDOWN_HOURS,
  ListingDisplayState,
  ListingStatus,
  RoomStatus,
} from "../../utils/constanst.js";
import { t } from "../../utils/i18n.js";
import { FilterSchema, QueryHelper } from "../../utils/queryHelper.js";
import { ListingQueryDto } from "./listingSchema.js";

export interface ListingItemDto {
  id: string;
  workspaceId: string;
  room: {
    id: string;
    code: string;
    name: string | null;
    status: RoomStatus;
    rentPrice: number;
    deposit: number;
  };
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

const LISTING_SEARCH_FIELDS = ["listing.title", "room.code", "room.name"];

const LISTING_FILTER_SCHEMA: FilterSchema<ListingQueryDto> = {
  status: { operator: "eq", field: "listing.status" },
};

const PUSH_COOLDOWN_MS = LISTING_PUSH_COOLDOWN_HOURS * 60 * 60 * 1000;

/** Ngày hôm nay (YYYY-MM-DD) theo giờ Việt Nam. */
function todayInVietnam(): string {
  return new Intl.DateTimeFormat("en-CA", {
    timeZone: "Asia/Ho_Chi_Minh",
  }).format(new Date());
}

@injectable()
export class ListingService {
  constructor(
    private listingRepository: ListingRepository,
    private workspaceRepository: WorkspaceRepository,
    private imageService: ImageService,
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

  private toItemDto(
    listing: Listing,
    workspace: Workspace,
    images: ImageDto[],
  ): ListingItemDto {
    const { room } = listing;

    return {
      id: listing.id,
      workspaceId: listing.workspaceId,
      room: {
        id: room.id,
        code: room.code,
        name: room.name,
        status: room.status,
        rentPrice: room.rentPrice,
        deposit: room.deposit,
      },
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
}
