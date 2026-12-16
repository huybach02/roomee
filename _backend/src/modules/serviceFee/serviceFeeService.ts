import { injectable } from "tsyringe";
import { ServiceFee } from "../../entities/serviceFee.js";
import { ServiceFeePriceHistory } from "../../entities/serviceFeePriceHistory.js";
import {
  ServiceFeeRepository,
  ServiceFeeWithHistoryCount,
} from "../../repositories/serviceFeeRepository.js";
import { ServiceFeePriceHistoryRepository } from "../../repositories/serviceFeePriceHistoryRepository.js";
import {
  SERVICE_FEE_UPDATED_AT_TOLERANCE_MS,
  ServiceFeeChargeType,
  serviceFeeRequiresUnit,
} from "../../utils/constanst.js";
import { AppError } from "../../utils/appError.js";
import { t } from "../../utils/i18n.js";
import { RequestContext } from "../../utils/requestContext.js";
import { RealtimeService } from "../../realtime/realtimeService.js";
import { Rooms } from "../../realtime/realtimeRooms.js";
import {
  RealtimeAction,
  RealtimeEntity,
} from "../../realtime/realtimeTypes.js";
import { BatchServiceFeesDto } from "./serviceFeeSchema.js";

/** Tiền tố tên tạm để tránh đụng unique index khi đổi tên chéo trong cùng 1 batch. */
const TEMP_NAME_PREFIX = "__tmp_";

interface ItemError {
  index: number;
  field: string;
  message: string;
}

interface PlannedHistory {
  serviceFeeId: string;
  priceBefore: number;
  priceAfter: number;
  unitBefore: string | null;
  unitAfter: string | null;
  chargeTypeBefore: ServiceFeeChargeType;
  chargeTypeAfter: ServiceFeeChargeType;
  changedBy: string | null;
}

export interface ServiceFeeHistoryDto {
  id: string;
  priceBefore: number;
  priceAfter: number;
  unitBefore: string | null;
  unitAfter: string | null;
  chargeTypeBefore: ServiceFeeChargeType;
  chargeTypeAfter: ServiceFeeChargeType;
  changedBy: { id: string; fullName: string | null } | null;
  createdAt: Date;
}

interface PlannedWrite {
  index: number;
  deleted: boolean;
  entity: ServiceFee | null;
  name: string;
  chargeType: ServiceFeeChargeType;
  unit: string | null;
  price: number;
  note: string | null;
  isActive: boolean;
}

@injectable()
export class ServiceFeeService {
  constructor(
    private serviceFeeRepository: ServiceFeeRepository,
    private serviceFeePriceHistoryRepository: ServiceFeePriceHistoryRepository,
    private realtimeService: RealtimeService,
  ) {}

  public async getServiceFees(
    workspaceId: string,
  ): Promise<ServiceFeeWithHistoryCount[]> {
    return this.serviceFeeRepository.findAllByWorkspace(workspaceId);
  }

  public async getHistory(
    workspaceId: string,
    serviceFeeId: string,
  ): Promise<ServiceFeeHistoryDto[]> {
    const fee = await this.serviceFeeRepository
      .createQueryBuilder("serviceFee")
      .where("serviceFee.id = :serviceFeeId", { serviceFeeId })
      .andWhere("serviceFee.workspaceId = :workspaceId", { workspaceId })
      .getOne();

    if (!fee) {
      throw AppError.notFound(t("serviceFee.notFound"));
    }

    const histories =
      await this.serviceFeePriceHistoryRepository.findByServiceFee(
        serviceFeeId,
      );

    return histories.map((history) => ({
      id: history.id,
      priceBefore: history.priceBefore,
      priceAfter: history.priceAfter,
      unitBefore: history.unitBefore,
      unitAfter: history.unitAfter,
      chargeTypeBefore: history.chargeTypeBefore,
      chargeTypeAfter: history.chargeTypeAfter,
      changedBy: history.changedByUser
        ? {
            id: history.changedByUser.id,
            fullName: history.changedByUser.fullName,
          }
        : null,
      createdAt: history.createdAt,
    }));
  }

  /**
   * Lưu batch all-or-nothing: tạo mới + cập nhật + xoá mềm trong 1 transaction.
   * 1 item lỗi ⇒ không item nào được ghi.
   */
  public async batchSave(
    workspaceId: string,
    dto: BatchServiceFeesDto,
  ): Promise<ServiceFeeWithHistoryCount[]> {
    await this.serviceFeeRepository.manager.transaction(async (manager) => {
      const repository = manager.getRepository(ServiceFee);
      const current = await repository
        .createQueryBuilder("serviceFee")
        .where("serviceFee.workspaceId = :workspaceId", { workspaceId })
        .getMany();
      const currentById = new Map(current.map((fee) => [fee.id, fee]));

      this.ensureNotStale(dto, currentById);
      const writes = this.buildWrites(dto, current, currentById);
      const histories = this.buildPriceHistories(writes);

      // Xoá trước để giải phóng tên: phí khác trong cùng batch có thể dùng lại tên này.
      for (const write of writes) {
        if (!write.deleted) continue;
        await repository.softRemove(write.entity as ServiceFee);
      }

      // Đổi tên chéo (A → B, B → A) sẽ đụng unique index: đưa các dòng cần đổi tên về tên tạm trước.
      for (const write of writes) {
        const entity = write.entity;
        if (write.deleted || !entity || entity.name === write.name) continue;
        await repository.update(entity.id, {
          name: `${TEMP_NAME_PREFIX}${entity.id}`,
        });
      }

      for (const write of writes) {
        if (write.deleted) continue;

        const entity =
          write.entity ??
          repository.create({ workspaceId, code: null, isSystem: false });
        entity.name = write.name;
        entity.chargeType = write.chargeType;
        entity.unit = write.unit;
        entity.price = write.price;
        entity.note = write.note;
        entity.isActive = write.isActive;
        await repository.save(entity);
      }

      if (histories.length > 0) {
        await manager.insert(ServiceFeePriceHistory, histories);
      }
    });

    // Realtime chỉ sau khi commit: cả batch là 1 event duy nhất.
    this.realtimeService.emit(Rooms.workspace(workspaceId), {
      entity: RealtimeEntity.SERVICE_FEE,
      action: RealtimeAction.BULK_CHANGED,
      workspaceId,
      version: new Date(),
    });

    return this.serviceFeeRepository.findAllByWorkspace(workspaceId);
  }

  /**
   * Chỉ sinh 1 dòng lịch sử khi `price` / `unit` / `chargeType` khác bản ghi trong DB
   * (không tin giá trị client, không tính item tạo mới, không tính đổi tên/note/isActive).
   */
  private buildPriceHistories(writes: PlannedWrite[]): PlannedHistory[] {
    const changedBy = RequestContext.getUserId();
    const histories: PlannedHistory[] = [];

    for (const write of writes) {
      const before = write.entity;
      if (write.deleted || !before) continue;

      const changed =
        before.price !== write.price ||
        (before.unit ?? null) !== (write.unit ?? null) ||
        before.chargeType !== write.chargeType;
      if (!changed) continue;

      histories.push({
        serviceFeeId: before.id,
        priceBefore: before.price,
        priceAfter: write.price,
        unitBefore: before.unit,
        unitAfter: write.unit,
        chargeTypeBefore: before.chargeType,
        chargeTypeAfter: write.chargeType,
        changedBy,
      });
    }

    return histories;
  }

  /** Chống ghi đè: `updatedAt` client lệch quá dung sai ⇒ 409 cho toàn request. */
  private ensureNotStale(
    dto: BatchServiceFeesDto,
    currentById: Map<string, ServiceFee>,
  ): void {
    const stale: { index: number; name: string }[] = [];

    dto.fees.forEach((item, index) => {
      if (!item.id || !item.updatedAt) return;
      const currentFee = currentById.get(item.id);
      if (!currentFee) return;

      const drift = Math.abs(
        currentFee.updatedAt.getTime() - new Date(item.updatedAt).getTime(),
      );
      if (drift > SERVICE_FEE_UPDATED_AT_TOLERANCE_MS) {
        stale.push({ index, name: currentFee.name });
      }
    });

    if (stale.length > 0) {
      throw AppError.conflict(t("serviceFee.staleData"), stale);
    }
  }

  /**
   * Field đã được validate ở `batchServiceFeesSchema`; ở đây chỉ kiểm tra phần cần DB:
   * phí có thuộc workspace không, phí hệ thống, trùng tên.
   */
  private buildWrites(
    dto: BatchServiceFeesDto,
    current: ServiceFee[],
    currentById: Map<string, ServiceFee>,
  ): PlannedWrite[] {
    const errors: ItemError[] = [];
    const writes: PlannedWrite[] = [];
    const touchedIds = new Set(
      dto.fees.flatMap((item) => (item.id ? [item.id] : [])),
    );

    dto.fees.forEach((item, index) => {
      const currentFee = item.id ? currentById.get(item.id) : undefined;

      if (item.id && !currentFee) {
        errors.push({ index, field: "id", message: t("serviceFee.notFound") });
        return;
      }

      if (item.deleted === true) {
        if (currentFee?.isSystem) {
          errors.push({
            index,
            field: "deleted",
            message: t("serviceFee.cannotDeleteSystem"),
          });
          return;
        }
        writes.push({
          index,
          deleted: true,
          entity: currentFee ?? null,
          name: "",
          chargeType: ServiceFeeChargeType.PER_ROOM,
          unit: null,
          price: 0,
          note: null,
          isActive: true,
        });
        return;
      }

      const chargeType = item.chargeType!;

      writes.push({
        index,
        deleted: false,
        entity: currentFee ?? null,
        name: item.name!,
        chargeType,
        // Ép `unit = null` im lặng với kiểu không cần đơn vị (D2).
        unit: serviceFeeRequiresUnit(chargeType) ? item.unit || null : null,
        price: item.price ?? currentFee?.price ?? 0,
        note: item.note || null,
        isActive: item.isActive ?? currentFee?.isActive ?? true,
      });
    });

    // Trùng tên: so trên trạng thái CUỐI (payload + các bản ghi không bị đụng tới).
    const finalNames: { name: string; index: number }[] = [
      ...current
        .filter((fee) => !touchedIds.has(fee.id))
        .map((fee) => ({ name: fee.name, index: -1 })),
      ...writes
        .filter((write) => !write.deleted)
        .map((write) => ({ name: write.name, index: write.index })),
    ];
    const seen = new Set<string>();
    for (const entry of finalNames) {
      if (!seen.has(entry.name)) {
        seen.add(entry.name);
        continue;
      }
      if (entry.index >= 0) {
        errors.push({
          index: entry.index,
          field: "name",
          message: t("serviceFee.nameAlreadyExists"),
        });
      }
    }

    if (errors.length > 0) {
      throw AppError.badRequest(t("serviceFee.invalidData"), errors);
    }

    return writes;
  }
}
