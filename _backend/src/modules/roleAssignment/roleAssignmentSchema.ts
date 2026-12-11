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

/** Gán vai trò tạm (`expiresAt` bắt buộc, A3). */
export const createRoleAssignmentSchema = z.object({
  userId: ruleValidates.uuidRule(),
  roleId: ruleValidates.uuidRule(),
  startsAt: ruleValidates.dateTimeRule().optional(),
  expiresAt: ruleValidates.dateTimeRule(),
  note: ruleValidates.optionalString(),
  permissions: rolePermissionsSchema.optional(),
});

export type CreateRoleAssignmentDto = z.infer<
  typeof createRoleAssignmentSchema
>;

/** Chỉnh quyền riêng và/hoặc đổi thời hạn (thời hạn chỉ áp dụng vai trò tạm). */
export const updateRoleAssignmentSchema = z.object({
  permissions: rolePermissionsSchema.optional(),
  startsAt: ruleValidates.dateTimeRule().optional(),
  expiresAt: ruleValidates.dateTimeRule().optional(),
  note: ruleValidates.optionalString(),
});

export type UpdateRoleAssignmentDto = z.infer<
  typeof updateRoleAssignmentSchema
>;

export const roleAssignmentQuerySchema = z.object({
  roleId: ruleValidates.uuidRule().optional(),
  userId: ruleValidates.uuidRule().optional(),
});

export type RoleAssignmentQueryDto = z.infer<typeof roleAssignmentQuerySchema>;
