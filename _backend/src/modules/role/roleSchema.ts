import { z } from "zod";
import { ruleValidates } from "../../utils/ruleValidate.js";
import { baseQuerySchema } from "../../utils/queryHelper.js";
import { rolePermissionsSchema } from "../../utils/permission.js";

export const ROLE_NAME_MAX_LENGTH = 100;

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
});

export type CreateRoleDto = z.infer<typeof createRoleSchema>;

export const updateRoleSchema = createRoleSchema.partial();

export type UpdateRoleDto = z.infer<typeof updateRoleSchema>;

export const deleteRoleQuerySchema = z.object({
  force: z
    .preprocess(
      (val) => val === "true" || val === true || val === "1" || val === 1,
      z.boolean(),
    )
    .optional(),
});

export const roleQuerySchema = baseQuerySchema;

export type RoleQueryDto = z.infer<typeof roleQuerySchema>;
