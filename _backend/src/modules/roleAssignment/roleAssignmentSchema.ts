import { z } from "zod";
import { ruleValidates } from "../../utils/ruleValidate.js";
import { rolePermissionsSchema } from "../../utils/permission.js";

export const roleAssignmentWorkspaceParamSchema = z.object({
  workspaceId: ruleValidates.uuidRule(),
});

export const staffRoleAssignmentParamSchema =
  roleAssignmentWorkspaceParamSchema.extend({
    id: ruleValidates.uuidRule(),
  });

export const roleAssignmentParamSchema = staffRoleAssignmentParamSchema;

export const updateRoleAssignmentSchema = z.object({
  permissions: rolePermissionsSchema,
});

export type UpdateRoleAssignmentDto = z.infer<
  typeof updateRoleAssignmentSchema
>;

export const roleAssignmentQuerySchema = z.object({
  roleId: ruleValidates.uuidRule().optional(),
  userId: ruleValidates.uuidRule().optional(),
});

export type RoleAssignmentQueryDto = z.infer<typeof roleAssignmentQuerySchema>;
