import { z } from "zod";
import { Gender, StaffEmploymentStatus } from "../../utils/constanst.js";
import { ruleValidates } from "../../utils/ruleValidate.js";
import { baseQuerySchema } from "../../utils/queryHelper.js";

export const staffWorkspaceParamSchema = z.object({
  workspaceId: ruleValidates.uuidRule(),
});

export type StaffWorkspaceParam = z.infer<typeof staffWorkspaceParamSchema>;

export const staffParamSchema = staffWorkspaceParamSchema.extend({
  id: ruleValidates.uuidRule(),
});

export type StaffParam = z.infer<typeof staffParamSchema>;

const staffProfileSchema = z.object({
  fullName: ruleValidates.requiredString({ max: 100 }),
  phoneNumber: ruleValidates.phoneRule().nullish(),
  avatarUrl: ruleValidates.optionalString({ max: 500 }),
  gender: ruleValidates
    .enumRule([Gender.MALE, Gender.FEMALE, Gender.OTHER] as const)
    .optional(),
  birthday: ruleValidates.dateRule().optional().nullable(),
  joinedAt: ruleValidates.dateRule().optional().nullable(),
  employeeStatus: ruleValidates
    .enumRule([
      StaffEmploymentStatus.PROBATION,
      StaffEmploymentStatus.ACTIVE,
      StaffEmploymentStatus.ON_LEAVE,
    ] as const)
    .optional(),
  notes: ruleValidates.optionalString(),
  /** Vai trò chính tại workspace gốc. `null` = gỡ vai trò chính. */
  roleId: ruleValidates.uuidRule().nullish(),
});

export const createStaffSchema = staffProfileSchema.extend({
  email: ruleValidates.emailRule,
});

export type CreateStaffDto = z.infer<typeof createStaffSchema>;

export const updateStaffSchema = staffProfileSchema.partial().extend({
  isActive: ruleValidates.booleanRule().optional(),
});

export type UpdateStaffDto = z.infer<typeof updateStaffSchema>;

export const staffQuerySchema = baseQuerySchema.extend({
  isActive: ruleValidates.booleanRule().optional(),
  isEmailVerified: ruleValidates.booleanRule().optional(),
  hasLoggedIn: ruleValidates.booleanRule().optional(),
  gender: z.nativeEnum(Gender).optional(),
  employeeStatus: z.nativeEnum(StaffEmploymentStatus).optional(),
});

export type StaffQueryDto = z.infer<typeof staffQuerySchema>;
