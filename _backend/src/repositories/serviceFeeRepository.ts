import { injectable } from "tsyringe";
import { Repository } from "typeorm";
import { ServiceFee } from "../entities/serviceFee.js";
import { AppDataSource } from "../config/data-source.js";

@injectable()
export class ServiceFeeRepository extends Repository<ServiceFee> {
  constructor() {
    super(ServiceFee, AppDataSource.manager);
  }

  /** Toàn bộ phí dịch vụ của workspace: phí hệ thống trước, sau đó theo thứ tự tạo. */
  public async findAllByWorkspace(workspaceId: string): Promise<ServiceFee[]> {
    return this.createQueryBuilder("serviceFee")
      .where("serviceFee.workspaceId = :workspaceId", { workspaceId })
      .orderBy("serviceFee.isSystem", "DESC")
      .addOrderBy("serviceFee.createdAt", "ASC")
      .getMany();
  }
}
