import { z } from "zod";
import {
  SERVICE_FEE_BATCH_MAX_ITEMS,
  SERVICE_FEE_NAME_MAX_LENGTH,
  SERVICE_FEE_NOTE_MAX_LENGTH,
  SERVICE_FEE_PRICE_MAX,
  SERVICE_FEE_UNIT_MAX_LENGTH,
  ServiceFeeChargeType,
  serviceFeeRequiresUnit,
} from "../../utils/constanst.js";
import { t } from "../../utils/i18n.js";
import { ruleValidates } from "../../utils/ruleValidate.js";

export const serviceFeeWorkspaceParamSchema = z.object({
  workspaceId: ruleValidates.uuidRule(),
});

export type ServiceFeeWorkspaceParam = z.infer<
  typeof serviceFeeWorkspaceParamSchema
>;

export const serviceFeeParamSchema = serviceFeeWorkspaceParamSchema.extend({
  id: ruleValidates.uuidRule(),
});

export type ServiceFeeParam = z.infer<typeof serviceFeeParamSchema>;

const serviceFeeBatchItemSchema = z
  .object({
    id: ruleValidates.uuidRule().optional(),
    updatedAt: z.iso.datetime({ offset: true }).optional(),
    deleted: ruleValidates.booleanRule().optional(),
    name: z.string().trim().nullish(),
    chargeType: z.nativeEnum(ServiceFeeChargeType).optional(),
    unit: z.string().trim().nullish(),
    price: z.number().nullish(),
    note: z.string().trim().nullish(),
    isActive: ruleValidates.booleanRule().optional(),
  })
  .superRefine((item, ctx) => {
    const addError = (field: string, message: string): void => {
      ctx.addIssue({ code: "custom", path: [field], message });
    };

    if (item.deleted) {
      if (!item.id) addError("id", t("serviceFee.notFound"));
      return;
    }

    const isActive = item.isActive ?? true;

    if (!item.name || item.name.length > SERVICE_FEE_NAME_MAX_LENGTH) {
      addError(
        "name",
        t("serviceFee.nameInvalid", {
          max: String(SERVICE_FEE_NAME_MAX_LENGTH),
        }),
      );
    }

    if (item.price === undefined || item.price === null) {
      // Phí “Không áp dụng” không bắt buộc đơn giá (giữ nguyên giá cũ nếu có).
      if (isActive) addError("price", t("serviceFee.priceRequired"));
    } else if (
      !Number.isInteger(item.price) ||
      item.price < 0 ||
      item.price > SERVICE_FEE_PRICE_MAX
    ) {
      addError("price", t("serviceFee.priceOutOfRange"));
    }

    if (item.note && item.note.length > SERVICE_FEE_NOTE_MAX_LENGTH) {
      addError(
        "note",
        t("serviceFee.noteInvalid", {
          max: String(SERVICE_FEE_NOTE_MAX_LENGTH),
        }),
      );
    }

    if (!item.chargeType) {
      addError("chargeType", t("serviceFee.chargeTypeRequired"));
    } else if (serviceFeeRequiresUnit(item.chargeType)) {
      // Độ dài luôn phải kiểm tra, kể cả phí “Không áp dụng” (cột varchar(20)).
      const unit = item.unit ?? "";
      if (
        (isActive && unit.length === 0) ||
        unit.length > SERVICE_FEE_UNIT_MAX_LENGTH
      ) {
        addError("unit", t("serviceFee.unitRequired"));
      }
    }
  });

export type ServiceFeeBatchItemDto = z.infer<typeof serviceFeeBatchItemSchema>;

export const batchServiceFeesSchema = z.object({
  fees: z
    .array(serviceFeeBatchItemSchema)
    .min(1)
    .max(SERVICE_FEE_BATCH_MAX_ITEMS),
});

export type BatchServiceFeesDto = z.infer<typeof batchServiceFeesSchema>;
