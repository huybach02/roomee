import { z } from "zod";
import { ListingStatus } from "../../utils/constanst.js";
import { ruleValidates } from "../../utils/ruleValidate.js";
import { baseQuerySchema } from "../../utils/queryHelper.js";

export const listingWorkspaceParamSchema = z.object({
  workspaceId: ruleValidates.uuidRule(),
});

export type ListingWorkspaceParam = z.infer<typeof listingWorkspaceParamSchema>;

export const listingQuerySchema = baseQuerySchema.extend({
  status: z.nativeEnum(ListingStatus).optional(),
});

export type ListingQueryDto = z.infer<typeof listingQuerySchema>;
