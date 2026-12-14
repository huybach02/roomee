import { z } from "zod";
import {
  AMENITY_CUSTOM_MAX_ITEMS,
  AMENITY_CUSTOM_NAME_MAX_LENGTH,
  DEFAULT_AMENITIES,
  ROOM_CODE_MAX_LENGTH,
  ROOM_CODE_REGEX,
  RoomStatus,
  UPLOAD_MAX_FILES,
} from "../../utils/constanst.js";
import { ruleValidates } from "../../utils/ruleValidate.js";
import { baseQuerySchema } from "../../utils/queryHelper.js";
import { t } from "../../utils/i18n.js";

export const roomWorkspaceParamSchema = z.object({
  workspaceId: ruleValidates.uuidRule(),
});

export type RoomWorkspaceParam = z.infer<typeof roomWorkspaceParamSchema>;

export const roomParamSchema = roomWorkspaceParamSchema.extend({
  id: ruleValidates.uuidRule(),
});

export type RoomParam = z.infer<typeof roomParamSchema>;

const amenityIdsSchema = z
  .array(ruleValidates.uuidRule())
  .max(DEFAULT_AMENITIES.length)
  .transform((ids) => [...new Set(ids)]);

const customAmenitiesSchema = z
  .array(ruleValidates.requiredString({ max: AMENITY_CUSTOM_NAME_MAX_LENGTH }))
  .max(AMENITY_CUSTOM_MAX_ITEMS, {
    error: () =>
      t("room.customAmenityLimit", { max: AMENITY_CUSTOM_MAX_ITEMS }),
  })
  .transform((names) => names.map((name) => name.replace(/\s+/g, " ")))
  .superRefine((names, ctx) => {
    const seen = new Set<string>();

    names.forEach((name, index) => {
      const key = name.toLowerCase();

      if (seen.has(key)) {
        ctx.addIssue({
          code: "custom",
          path: [index],
          message: t("room.customAmenityDuplicated", { name }),
        });
        return;
      }

      seen.add(key);
    });
  });

const roomBaseSchema = z.object({
  code: z
    .string({ error: () => t("validation.required", { field: "code" }) })
    .trim()
    .transform((val) => val.toUpperCase())
    .refine((val) => val.length >= 1, {
      error: () => t("validation.required", { field: "code" }),
    })
    .refine((val) => val.length <= ROOM_CODE_MAX_LENGTH, {
      error: () => t("room.codeMaxLength", { max: ROOM_CODE_MAX_LENGTH }),
    })
    .refine((val) => ROOM_CODE_REGEX.test(val), {
      error: () => t("room.invalidCode"),
    }),
  name: ruleValidates.optionalString({ max: 100 }),
  floor: z.coerce.number().int().min(0).nullish(),
  area: ruleValidates.positiveNumber().nullish(),
  rentPrice: ruleValidates.nonNegativeNumber({ int: true }),
  deposit: ruleValidates.nonNegativeNumber({ int: true }),
  maxOccupants: z.coerce.number().int().min(1),
  status: z.nativeEnum(RoomStatus),
  description: ruleValidates.optionalString(),
  images: z
    .array(ruleValidates.requiredString({ max: 500 }))
    .max(UPLOAD_MAX_FILES)
    .optional(),
  amenityIds: amenityIdsSchema.optional(),
  customAmenities: customAmenitiesSchema.optional(),
});

export const createRoomSchema = roomBaseSchema.extend({
  rentPrice: roomBaseSchema.shape.rentPrice.default(0),
  deposit: roomBaseSchema.shape.deposit.default(0),
  maxOccupants: roomBaseSchema.shape.maxOccupants.default(1),
  status: roomBaseSchema.shape.status.default(RoomStatus.AVAILABLE),
});

export type CreateRoomDto = z.infer<typeof createRoomSchema>;

export const updateRoomSchema = roomBaseSchema.partial();
export type UpdateRoomDto = z.infer<typeof updateRoomSchema>;

export const roomQuerySchema = baseQuerySchema.extend({
  status: z.nativeEnum(RoomStatus).optional(),
  floor: z.coerce.number().int().min(0).optional(),
  minFloor: z.coerce.number().int().min(0).optional(),
  maxFloor: z.coerce.number().int().min(0).optional(),
  minRentPrice: z.coerce.number().int().min(0).optional(),
  maxRentPrice: z.coerce.number().int().min(0).optional(),
  minArea: z.coerce.number().min(0).optional(),
  maxArea: z.coerce.number().min(0).optional(),
});

export type RoomQueryDto = z.infer<typeof roomQuerySchema>;
