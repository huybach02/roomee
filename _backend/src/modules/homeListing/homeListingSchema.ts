import { z } from "zod";
import {
  LISTING_PRICE_MAX,
  ListingGenderPreference,
  WorkspaceType,
} from "../../utils/constanst.js";
import { ruleValidates } from "../../utils/ruleValidate.js";
import { baseQuerySchema } from "../../utils/queryHelper.js";

export const homeListingIdParamSchema = z.object({
  id: ruleValidates.uuidRule(),
});

export type HomeListingIdParam = z.infer<typeof homeListingIdParamSchema>;

export const homeListingQuerySchema = baseQuerySchema.extend({
  provinceId: z.coerce.number().int().positive().optional(),
  wardId: z.coerce.number().int().positive().optional(),
  workspaceType: z.nativeEnum(WorkspaceType).optional(),
  minPrice: z.coerce.number().int().min(0).max(LISTING_PRICE_MAX).optional(),
  maxPrice: z.coerce.number().int().min(0).max(LISTING_PRICE_MAX).optional(),
  minArea: z.coerce.number().min(0).optional(),
  maxArea: z.coerce.number().min(0).optional(),
  genderPreference: z.nativeEnum(ListingGenderPreference).optional(),
  minOccupants: z.coerce.number().int().min(1).max(20).optional(),
  availableNow: z
    .preprocess(
      (val) => val === "true" || val === true || val === "1" || val === 1,
      z.boolean(),
    )
    .optional(),
  sort: z
    .enum(["newest", "price_asc", "price_desc", "area_desc"])
    .default("newest"),
});

export type HomeListingQueryDto = z.infer<typeof homeListingQuerySchema>;
