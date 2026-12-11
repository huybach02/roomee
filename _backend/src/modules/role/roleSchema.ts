import { z } from "zod";
import { PERMISSION_CATALOG } from "../../config/permissionCatalog.js";
import { ruleValidates } from "../../utils/ruleValidate.js";
import { baseQuerySchema } from "../../utils/queryHelper.js";
import { rolePermissionsSchema } from "../../utils/permission.js";

export const ROLE_NAME_MAX_LENGTH = 100;

const PERMISSION_MODULES = Object.keys(PERMISSION_CATALOG) as [
  keyof typeof PERMISSION_CATALOG,
  ...(keyof typeof PERMISSION_CATALOG)[],
];

const modulesQuerySchema = z.preprocess(
  (val) => {
    if (val === undefined || val === null || val === "") return undefined;
    const rawList = Array.isArray(val) ? val : [val];
    const items = rawList
      .flatMap((item) => String(item).split(","))
      .map((s) => s.trim())
      .filter(Boolean);
    return items.length > 0 ? Array.from(new Set(items)) : undefined;
  },
  z.array(z.enum(PERMISSION_MODULES)).optional(),
);

export const roleWorkspaceParamSchema = z.object({
  workspaceId: ruleValidates.uuidRule(),
});

export type RoleWorkspaceParam = z.infer<typeof roleWorkspaceParamSchema>;

export const roleParamSchema = roleWorkspaceParamSchema.extend({
  id: ruleValidates.uuidRule(),
});

export type RoleParam = z.infer<typeof roleParamSchema>;

export const createRoleSchema = z.object({
  name: ruleValidates.requiredString({ max: ROLE_NAME_MAX_LENGTH }),
  description: ruleValidates.optionalString(),
  permissions: rolePermissionsSchema,
  isActive: z.boolean().optional(),
});

export type CreateRoleDto = z.infer<typeof createRoleSchema>;

export const updateRoleSchema = createRoleSchema.partial().extend({
  force: z.boolean().optional(),
});

export type UpdateRoleDto = z.infer<typeof updateRoleSchema>;

export const deleteRoleQuerySchema = z.object({
  force: z
    .preprocess(
      (val) => val === "true" || val === true || val === "1" || val === 1,
      z.boolean(),
    )
    .optional(),
});

export const roleQuerySchema = baseQuerySchema.extend({
  isActive: ruleValidates.booleanRule().optional(),
  inUse: ruleValidates.booleanRule().optional(),
  modules: modulesQuerySchema,
});

export type RoleQueryDto = z.infer<typeof roleQuerySchema>;
