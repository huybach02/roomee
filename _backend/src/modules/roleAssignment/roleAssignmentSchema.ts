import { z } from "zod";
import { ruleValidates } from "../../utils/ruleValidate.js";

export const roleAssignmentWorkspaceParamSchema = z.object({
  workspaceId: ruleValidates.uuidRule(),
});

export const staffRoleAssignmentParamSchema =
  roleAssignmentWorkspaceParamSchema.extend({
    id: ruleValidates.uuidRule(),
  });

export const roleAssignmentQuerySchema = z.object({
  roleId: ruleValidates.uuidRule().optional(),
  userId: ruleValidates.uuidRule().optional(),
});

export type RoleAssignmentQueryDto = z.infer<typeof roleAssignmentQuerySchema>;
