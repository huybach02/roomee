import { injectable } from "tsyringe";
import { Repository } from "typeorm";
import { ServiceFeePriceHistory } from "../entities/serviceFeePriceHistory.js";
import { AppDataSource } from "../config/data-source.js";

@injectable()
export class ServiceFeePriceHistoryRepository extends Repository<ServiceFeePriceHistory> {
  constructor() {
    super(ServiceFeePriceHistory, AppDataSource.manager);
  }

  public async findByServiceFee(
    serviceFeeId: string,
  ): Promise<ServiceFeePriceHistory[]> {
    return this.createQueryBuilder("history")
      .leftJoin("history.changedByUser", "changedByUser")
      .addSelect(["changedByUser.id", "changedByUser.fullName"])
      .where("history.serviceFeeId = :serviceFeeId", { serviceFeeId })
      .orderBy("history.createdAt", "DESC")
      .getMany();
  }
}
