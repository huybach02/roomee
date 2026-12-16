import { z } from "zod";
import {
  LISTING_DESCRIPTION_MAX_LENGTH,
  LISTING_MIN_LEASE_MONTHS_MAX,
  LISTING_PRICE_MAX,
  LISTING_TITLE_MAX_LENGTH,
  ListingGenderPreference,
  ListingStatus,
  UPLOAD_MAX_FILES,
} from "../../utils/constanst.js";
import { ruleValidates } from "../../utils/ruleValidate.js";
import { baseQuerySchema } from "../../utils/queryHelper.js";

export const listingWorkspaceParamSchema = z.object({
  workspaceId: ruleValidates.uuidRule(),
});

export type ListingWorkspaceParam = z.infer<typeof listingWorkspaceParamSchema>;

export const listingRoomParamSchema = listingWorkspaceParamSchema.extend({
  roomId: ruleValidates.uuidRule(),
});

export type ListingRoomParam = z.infer<typeof listingRoomParamSchema>;

export const listingIdParamSchema = listingWorkspaceParamSchema.extend({
  id: ruleValidates.uuidRule(),
});

export type ListingIdParam = z.infer<typeof listingIdParamSchema>;

const listingPriceRule = ruleValidates
  .nonNegativeNumber({ int: true, max: LISTING_PRICE_MAX })
  .default(0);

export const createListingSchema = z.object({
  roomId: ruleValidates.uuidRule(),
  title: ruleValidates.optionalString({ max: LISTING_TITLE_MAX_LENGTH }),
  description: ruleValidates.optionalString({
    max: LISTING_DESCRIPTION_MAX_LENGTH,
  }),
  rentPrice: listingPriceRule,
  deposit: listingPriceRule,
  availableFrom: ruleValidates.dateRule().nullish(),
  minLeaseMonths: ruleValidates
    .numberRule({ int: true, min: 1, max: LISTING_MIN_LEASE_MONTHS_MAX })
    .nullish(),
  genderPreference: z
    .nativeEnum(ListingGenderPreference)
    .default(ListingGenderPreference.ANY),
  images: z
    .array(ruleValidates.requiredString({ max: 500 }))
    .max(UPLOAD_MAX_FILES)
    .default([]),
  status: z
    .enum([ListingStatus.DRAFT, ListingStatus.PUBLISHED])
    .default(ListingStatus.DRAFT),
});

export type CreateListingDto = z.infer<typeof createListingSchema>;

export const listingQuerySchema = baseQuerySchema.extend({
  status: z.nativeEnum(ListingStatus).optional(),
});

export type ListingQueryDto = z.infer<typeof listingQuerySchema>;
