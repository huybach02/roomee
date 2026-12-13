import { injectable } from "tsyringe";
import { Repository } from "typeorm";
import { ServiceFee } from "../entities/serviceFee.js";
import { ServiceFeePriceHistory } from "../entities/serviceFeePriceHistory.js";
import { AppDataSource } from "../config/data-source.js";
import { DEFAULT_SERVICE_FEES } from "../utils/constanst.js";

/** Phí dịch vụ kèm số lần đổi giá (để mobile ẩn/hiện nút Lịch sử). */
export type ServiceFeeWithHistoryCount = ServiceFee & { historyCount: number };

/** Thứ tự hiển thị cố định của 4 phí hệ thống (đúng thứ tự seed). */
const SYSTEM_CODE_ORDER = new Map<string, number>(
  DEFAULT_SERVICE_FEES.map((fee, index) => [fee.code, index] as const),
);

@injectable()
export class ServiceFeeRepository extends Repository<ServiceFee> {
  constructor() {
    super(ServiceFee, AppDataSource.manager);
  }

  /**
   * Toàn bộ phí dịch vụ của workspace: phí hệ thống trước, sau đó theo thứ tự tạo.
   * `historyCount` lấy trong cùng 1 query (LEFT JOIN + COUNT + GROUP BY), không N+1.
   */
  public async findAllByWorkspace(
    workspaceId: string,
  ): Promise<ServiceFeeWithHistoryCount[]> {
    const { entities, raw } = await this.createQueryBuilder("serviceFee")
      .leftJoin(
        ServiceFeePriceHistory,
        "history",
        "history.serviceFeeId = serviceFee.id",
      )
      .select("serviceFee")
      .addSelect("COUNT(history.id)", "historyCount")
      .where("serviceFee.workspaceId = :workspaceId", { workspaceId })
      .groupBy("serviceFee.id")
      .getRawAndEntities();

    const countById = new Map<string, number>(
      raw.map((row) => [
        String(row.serviceFee_id),
        Number(row.historyCount ?? 0),
      ]),
    );

    const fees: ServiceFeeWithHistoryCount[] = entities.map((entity) =>
      Object.assign(entity, { historyCount: countById.get(entity.id) ?? 0 }),
    );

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
