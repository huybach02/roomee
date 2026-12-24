import { z } from "zod";
import { ImageEntityType } from "../../utils/constanst.js";
import { ruleValidates } from "../../utils/ruleValidate.js";

export const provinceIdParamSchema = z.object({
  provinceId: z.coerce
    .number("Province ID must be a number")
    .int("Province ID must be an integer")
    .min(1, "Province ID must be at least 1"),
});

export type ProvinceIdParam = z.infer<typeof provinceIdParamSchema>;

export const uploadImagesBodySchema = z
  .object({
    workspaceId: ruleValidates.uuidRule("workspaceId").optional(),
    scope: z
      .enum([ImageEntityType.LISTING, ImageEntityType.MESSAGE])
      .optional(),
  })
  .refine((body) => body.scope !== ImageEntityType.LISTING || body.workspaceId, {
    path: ["workspaceId"],
    message: "workspaceId is required",
  });

export type UploadImagesBody = z.infer<typeof uploadImagesBodySchema>;
