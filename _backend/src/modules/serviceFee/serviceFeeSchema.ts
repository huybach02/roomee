import { z } from "zod";
import {
  SERVICE_FEE_BATCH_MAX_ITEMS,
  ServiceFeeChargeType,
} from "../../utils/constanst.js";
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

const serviceFeeBatchItemSchema = z.object({
  id: ruleValidates.uuidRule().optional(),
  updatedAt: z.iso.datetime({ offset: true }).optional(),
  deleted: ruleValidates.booleanRule().optional(),
  name: z.string().nullish(),
  chargeType: z.nativeEnum(ServiceFeeChargeType).optional(),
  unit: z.string().nullish(),
  price: z.number().nullish(),
  note: z.string().nullish(),
  isActive: ruleValidates.booleanRule().optional(),
});

export type ServiceFeeBatchItemDto = z.infer<typeof serviceFeeBatchItemSchema>;

export const batchServiceFeesSchema = z.object({
  fees: z
    .array(serviceFeeBatchItemSchema)
    .min(1)
    .max(SERVICE_FEE_BATCH_MAX_ITEMS),
});

export type BatchServiceFeesDto = z.infer<typeof batchServiceFeesSchema>;
