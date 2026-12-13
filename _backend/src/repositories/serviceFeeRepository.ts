import { injectable } from "tsyringe";
import { Repository } from "typeorm";
import { ServiceFee } from "../entities/serviceFee.js";
import { AppDataSource } from "../config/data-source.js";
import { DEFAULT_SERVICE_FEES } from "../utils/constanst.js";

/** Thứ tự hiển thị cố định của 4 phí hệ thống (đúng thứ tự seed). */
const SYSTEM_CODE_ORDER = new Map<string, number>(
  DEFAULT_SERVICE_FEES.map((fee, index) => [fee.code, index] as const),
);

@injectable()
export class ServiceFeeRepository extends Repository<ServiceFee> {
  constructor() {
    super(ServiceFee, AppDataSource.manager);
  }

  /** Toàn bộ phí dịch vụ của workspace: phí hệ thống trước, sau đó theo thứ tự tạo. */
  public async findAllByWorkspace(workspaceId: string): Promise<ServiceFee[]> {
    const fees = await this.createQueryBuilder("serviceFee")
      .where("serviceFee.workspaceId = :workspaceId", { workspaceId })
      .orderBy("serviceFee.isSystem", "DESC")
      .addOrderBy("serviceFee.createdAt", "ASC")
      .getMany();

    // 4 phí hệ thống được seed trong cùng 1 transaction nên `createdAt` bằng nhau:
    // cần tie-break cố định để thứ tự Điện / Nước / Wifi / Rác không đổi sau mỗi lần lưu.
    return fees.sort((a, b) => {
      if (a.isSystem !== b.isSystem) return a.isSystem ? -1 : 1;

      const byCreatedAt = a.createdAt.getTime() - b.createdAt.getTime();
      if (byCreatedAt !== 0) return byCreatedAt;

      const orderA = a.code ? SYSTEM_CODE_ORDER.get(a.code) : undefined;
      const orderB = b.code ? SYSTEM_CODE_ORDER.get(b.code) : undefined;
      const rankA = orderA ?? Number.MAX_SAFE_INTEGER;
      const rankB = orderB ?? Number.MAX_SAFE_INTEGER;
      if (rankA !== rankB) return rankA - rankB;

      return a.name.localeCompare(b.name, "vi");
    });
  }
}
