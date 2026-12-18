import { injectable } from "tsyringe";
import { Brackets, SelectQueryBuilder } from "typeorm";
import { Listing } from "../../entities/listing.js";
import { RoomAmenity } from "../../entities/roomAmenity.js";
import { ListingRepository } from "../../repositories/listingRepository.js";
import { RoomAmenityRepository } from "../../repositories/roomAmenityRepository.js";
import { ServiceFeeRepository } from "../../repositories/serviceFeeRepository.js";
import { ImageDto, ImageService } from "../../services/imageService.js";
import { AppError } from "../../utils/appError.js";
import {
  ImageEntityType,
  ListingGenderPreference,
  ListingStatus,
  RoomStatus,
  WorkspaceType,
} from "../../utils/constanst.js";
import { t } from "../../utils/i18n.js";
import { FilterSchema, QueryHelper } from "../../utils/queryHelper.js";
import { AmenityDto, AmenityService } from "../amenity/amenityService.js";
import {
  AdministrativeUnitDto,
  buildListingDetailDto,
  ListingDetailDto,
  todayInVietnam,
  toUnitDto,
} from "../listing/listingService.js";
import { HomeListingQueryDto } from "./homeListingSchema.js";

export interface FeedListingItemDto {
  id: string;
  title: string | null;
  rentPrice: number;
  availableFrom: string | null;
  genderPreference: ListingGenderPreference;
  pushedAt: Date | null;
  coverImageUrl: string | null;
  imageCount: number;
  room: {
    area: number | null;
    maxOccupants: number;
    floor: number | null;
  };
  workspace: {
    type: WorkspaceType;
    province: AdministrativeUnitDto;
    ward: AdministrativeUnitDto;
  };
}

const FEED_SEARCH_FIELDS = [
  "listing.title",
  "workspace.name",
  "workspace.address",
];

const FEED_FILTER_SCHEMA: FilterSchema<HomeListingQueryDto> = {
  provinceId: { operator: "eq", field: "workspace.provinceId" },
  wardId: { operator: "eq", field: "workspace.wardId" },
  workspaceType: { operator: "eq", field: "workspace.type" },
  minPrice: { operator: "gte", field: "listing.rentPrice" },
  maxPrice: { operator: "lte", field: "listing.rentPrice" },
  minArea: { operator: "gte", field: "room.area" },
  maxArea: { operator: "lte", field: "room.area" },
  genderPreference: { operator: "eq", field: "listing.genderPreference" },
  minOccupants: { operator: "gte", field: "room.maxOccupants" },
};

@injectable()
export class HomeListingService {
  constructor(
    private listingRepository: ListingRepository,
    private roomAmenityRepository: RoomAmenityRepository,
    private amenityService: AmenityService,
    private serviceFeeRepository: ServiceFeeRepository,
    private imageService: ImageService,
  ) {}

  private applySort(
    qb: SelectQueryBuilder<Listing>,
    sort: HomeListingQueryDto["sort"],
  ): void {
    switch (sort) {
      case "price_asc":
        qb.orderBy("listing.rentPrice", "ASC").addOrderBy(
          "listing.pushedAt",
          "DESC",
          "NULLS LAST",
        );
        break;
      case "price_desc":
        qb.orderBy("listing.rentPrice", "DESC").addOrderBy(
          "listing.pushedAt",
          "DESC",
          "NULLS LAST",
        );
        break;
      case "area_desc":
        qb.orderBy("room.area", "DESC", "NULLS LAST").addOrderBy(
          "listing.pushedAt",
          "DESC",
          "NULLS LAST",
        );
        break;
      default:
        qb.orderBy("listing.pushedAt", "DESC", "NULLS LAST").addOrderBy(
          "listing.createdAt",
          "DESC",
        );
    }
  }

  private toFeedItemDto(
    listing: Listing,
    images: ImageDto[],
  ): FeedListingItemDto {
    return {
      id: listing.id,
      title: listing.title,
      rentPrice: listing.rentPrice,
      availableFrom: listing.availableFrom,
      genderPreference: listing.genderPreference,
      pushedAt: listing.pushedAt,
      coverImageUrl: images[0]?.url ?? null,
      imageCount: images.length,
      room: {
        area: listing.room.area,
        maxOccupants: listing.room.maxOccupants,
        floor: listing.room.floor,
      },
      workspace: {
        type: listing.workspace.type,
        province: toUnitDto(listing.workspace.province),
        ward: toUnitDto(listing.workspace.ward),
      },
    };
  }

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

  public async getFeedListings(query: HomeListingQueryDto): Promise<{
    data: FeedListingItemDto[];
    total: number;
    page: number;
    limit: number;
    totalPages: number;
  }> {
    const today = todayInVietnam();
    const qb = this.listingRepository.queryPublicFeed(today);

    QueryHelper.applySearch(qb, query.search, FEED_SEARCH_FIELDS);
    QueryHelper.applyFilters(qb, query, FEED_FILTER_SCHEMA);

    if (query.availableNow) {
      qb.andWhere(
        new Brackets((available) => {
          available
            .where("room.status = :feedAvailableStatus", {
              feedAvailableStatus: RoomStatus.AVAILABLE,
            })
            .orWhere(
              new Brackets((fromDate) => {
                fromDate
                  .where("listing.availableFrom IS NOT NULL")
                  .andWhere("listing.availableFrom <= :feedToday", {
                    feedToday: today,
                  });
              }),
            );
        }),
      );
    }

    this.applySort(qb, query.sort);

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
        this.toFeedItemDto(listing, imagesMap.get(listing.id) ?? []),
      ),
    };
  }

  public async getFeedListingDetail(id: string): Promise<ListingDetailDto> {
    const today = todayInVietnam();
    const listing = await this.listingRepository.findPublicById(id, today);
    if (!listing) {
      throw AppError.notFound(t("listing.notFound"));
    }

    const [images, amenityRows] = await Promise.all([
      this.imageService.getImagesByEntity(ImageEntityType.LISTING, listing.id),
      this.roomAmenityRepository.findByRoomIds([listing.roomId]),
    ]);

    return buildListingDetailDto({
      content: listing,
      images,
      room: {
        floor: listing.room.floor,
        area: listing.room.area,
        maxOccupants: listing.room.maxOccupants,
        ...this.buildAmenityPayload(amenityRows),
      },
      workspace: listing.workspace,
      imageService: this.imageService,
      serviceFeeRepository: this.serviceFeeRepository,
    });
  }
}
