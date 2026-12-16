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

const listingPriceRule = ruleValidates.nonNegativeNumber({
  int: true,
  max: LISTING_PRICE_MAX,
});

const listingContentSchema = z.object({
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
  genderPreference: z.nativeEnum(ListingGenderPreference),
  images: z
    .array(ruleValidates.requiredString({ max: 500 }))
    .max(UPLOAD_MAX_FILES),
  status: z.enum([ListingStatus.DRAFT, ListingStatus.PUBLISHED]),
});

const listingContentShape = listingContentSchema.shape;

export const createListingSchema = listingContentSchema.extend({
  roomId: ruleValidates.uuidRule(),
  rentPrice: listingContentShape.rentPrice.default(0),
  deposit: listingContentShape.deposit.default(0),
  genderPreference: listingContentShape.genderPreference.default(
    ListingGenderPreference.ANY,
  ),
  images: listingContentShape.images.default([]),
  status: listingContentShape.status.default(ListingStatus.DRAFT),
});

export type CreateListingDto = z.infer<typeof createListingSchema>;

export const updateListingSchema = listingContentSchema.partial();

export type UpdateListingDto = z.infer<typeof updateListingSchema>;

export const updateListingStatusSchema = z.object({
  status: z.enum([ListingStatus.PUBLISHED, ListingStatus.HIDDEN]),
});

export type UpdateListingStatusDto = z.infer<typeof updateListingStatusSchema>;

export const listingQuerySchema = baseQuerySchema.extend({
  status: z.nativeEnum(ListingStatus).optional(),
});

export type ListingQueryDto = z.infer<typeof listingQuerySchema>;
