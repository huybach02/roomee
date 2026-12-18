import { injectable } from "tsyringe";
import { Brackets, Repository, SelectQueryBuilder } from "typeorm";
import { Listing } from "../entities/listing.js";
import { Room } from "../entities/room.js";
import { AppDataSource } from "../config/data-source.js";
import { ListingStatus, RoomStatus } from "../utils/constanst.js";

/** Phòng để chọn khi tạo tin; `listingId` khác null nghĩa là phòng đã có tin. */
export interface ListingRoomOption {
  id: string;
  code: string;
  name: string | null;
  floor: number | null;
  status: RoomStatus;
  listingId: string | null;
}

@injectable()
export class ListingRepository extends Repository<Listing> {
  constructor() {
    super(Listing, AppDataSource.manager);
  }

  public queryByWorkspace(workspaceId: string): SelectQueryBuilder<Listing> {
    return this.createQueryBuilder("listing")
      .innerJoinAndSelect("listing.room", "room")
      .where("listing.workspaceId = :workspaceId", { workspaceId });
  }

  public async pushIfDue(
    id: string,
    userId: string,
    now: Date,
    cooldownMs: number,
  ): Promise<boolean> {
    const result = await this.createQueryBuilder()
      .update(Listing)
      .set({ pushedAt: now, updatedBy: userId })
      .where("id = :id", { id })
      .andWhere("status = :status", { status: ListingStatus.PUBLISHED })
      .andWhere('"deletedAt" IS NULL')
      .andWhere('("pushedAt" IS NULL OR "pushedAt" <= :cutoff)', {
        cutoff: new Date(now.getTime() - cooldownMs),
      })
      .execute();
    return result.affected === 1;
  }

  /** Điều kiện hiển thị công khai của tin trên feed Trang chủ. */
  public applyVisibleCondition(
    qb: SelectQueryBuilder<Listing>,
    today: string,
  ): SelectQueryBuilder<Listing> {
    return qb.andWhere(
      new Brackets((visible) => {
        visible
          .where("listing.deletedAt IS NULL")
          .andWhere("listing.status = :visibleListingStatus", {
            visibleListingStatus: ListingStatus.PUBLISHED,
          })
          .andWhere("workspace.deletedAt IS NULL")
          .andWhere("workspace.status = 1")
          .andWhere("room.deletedAt IS NULL")
          .andWhere("room.status != :inactiveRoomStatus", {
            inactiveRoomStatus: RoomStatus.INACTIVE,
          })
          .andWhere(
            new Brackets((roomVisible) => {
              roomVisible
                .where("room.status = :availableRoomStatus", {
                  availableRoomStatus: RoomStatus.AVAILABLE,
                })
                .orWhere(
                  new Brackets((upcoming) => {
                    upcoming
                      .where("room.status IN (:...upcomingRoomStatuses)", {
                        upcomingRoomStatuses: [
                          RoomStatus.OCCUPIED,
                          RoomStatus.MAINTENANCE,
                        ],
                      })
                      .andWhere("listing.availableFrom >= :today", { today });
                  }),
                );
            }),
          );
      }),
    );
  }

  public queryPublicFeed(today: string): SelectQueryBuilder<Listing> {
    const qb = this.createQueryBuilder("listing")
      .innerJoinAndSelect("listing.room", "room")
      .innerJoinAndSelect("listing.workspace", "workspace")
      .innerJoinAndSelect("workspace.province", "province")
      .innerJoinAndSelect("workspace.ward", "ward");

    return this.applyVisibleCondition(qb, today);
  }

  public async findPublicById(
    id: string,
    today: string,
  ): Promise<Listing | null> {
    return this.queryPublicFeed(today)
      .andWhere("listing.id = :id", { id })
      .getOne();
  }

  public async findRoomOptions(
    workspaceId: string,
  ): Promise<ListingRoomOption[]> {
    return this.manager
      .createQueryBuilder(Room, "room")
      .leftJoin(
        Listing,
        "listing",
        "listing.roomId = room.id AND listing.deletedAt IS NULL",
      )
      .select("room.id", "id")
      .addSelect("room.code", "code")
      .addSelect("room.name", "name")
      .addSelect("room.floor", "floor")
      .addSelect("room.status", "status")
      .addSelect("listing.id", "listingId")
      .where("room.workspaceId = :workspaceId", { workspaceId })
      .orderBy("room.code", "ASC")
      .getRawMany<ListingRoomOption>();
  }
}
