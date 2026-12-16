import { injectable } from "tsyringe";
import { Repository, SelectQueryBuilder } from "typeorm";
import { Listing } from "../entities/listing.js";
import { AppDataSource } from "../config/data-source.js";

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
}
