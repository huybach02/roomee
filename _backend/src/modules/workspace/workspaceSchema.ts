import { z } from "zod";
import {
  HEX_COLOR_REGEX,
  UPLOAD_MAX_FILES,
  WORKSPACE_CODE_MAX_LENGTH,
  WORKSPACE_CODE_REGEX,
  WORKSPACE_ICONS,
  WorkspaceType,
} from "../../utils/constanst.js";
import { ruleValidates } from "../../utils/ruleValidate.js";
import { baseQuerySchema } from "../../utils/queryHelper.js";
import { t } from "../../utils/i18n.js";

export const workspaceParamSchema = z.object({
  id: ruleValidates.uuidRule(),
});

export type WorkspaceParam = z.infer<typeof workspaceParamSchema>;

const WORKSPACE_ICON_SET = new Set<string>(WORKSPACE_ICONS);

/**
 * Schema validate body khi tạo mới Workspace
 */
export const createWorkspaceSchema = z.object({
  name: ruleValidates.requiredString({ max: 255 }),
  code: z
    .string({ error: () => t("validation.required", { field: "code" }) })
    .trim()
    .transform((val) => val.toUpperCase())
    .refine((val) => val.length >= 1, {
      error: () => t("validation.required", { field: "code" }),
    })
    .refine((val) => val.length <= WORKSPACE_CODE_MAX_LENGTH, {
      error: () =>
        t("workspace.codeMaxLength", { max: WORKSPACE_CODE_MAX_LENGTH }),
    })
    .refine((val) => WORKSPACE_CODE_REGEX.test(val), {
      error: () => t("workspace.invalidCode"),
    }),
  icon: z
    .string()
    .trim()
    .refine((val) => WORKSPACE_ICON_SET.has(val), {
      error: () => t("workspace.invalidIcon"),
    })
    .nullish(),
  color: z
    .string()
    .trim()
    .transform((val) => val.toUpperCase())
    .refine((val) => HEX_COLOR_REGEX.test(val), {
      error: () => t("workspace.invalidColor"),
    })
    .nullish(),
  type: z.nativeEnum(WorkspaceType),
  area: ruleValidates.positiveNumber(),
  numberOfRooms: ruleValidates.nonNegativeNumber({ int: true }).default(0),
  provinceId: ruleValidates.idRule(),
  wardId: ruleValidates.idRule(),
  address: ruleValidates.requiredString({ max: 255 }),
  description: ruleValidates.optionalString(),
  contactName: ruleValidates.requiredString({ max: 100 }),
  contactPhone: ruleValidates.phoneRule(),
  contactZalo: ruleValidates.phoneRule().nullish(),
  status: ruleValidates.statusRule(),
  images: z
    .array(ruleValidates.requiredString({ max: 500 }))
    .max(UPLOAD_MAX_FILES)
    .optional(),
});

export type CreateWorkspaceDto = z.infer<typeof createWorkspaceSchema>;

/**
 * Schema validate body khi cập nhật Workspace
 */
export const updateWorkspaceSchema = createWorkspaceSchema.partial();

export type UpdateWorkspaceDto = z.infer<typeof updateWorkspaceSchema>;

/**
 * Schema validate query params khi lấy danh sách Workspace
 * Kế thừa các field cố định (page, limit, search, sortBy, sortOrder, all) từ baseQuerySchema
 */
export const workspaceQuerySchema = baseQuerySchema.extend({
  type: z.nativeEnum(WorkspaceType).optional(),
  status: z.coerce.number().int().min(0).max(1).optional(),
  provinceId: z.coerce.number().int().optional(),
  wardId: z.coerce.number().int().optional(),
});

export type WorkspaceQueryDto = z.infer<typeof workspaceQuerySchema>;
