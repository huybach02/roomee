import { z } from "zod";
import { ruleValidates } from "../../utils/ruleValidate.js";

export const serviceFeeWorkspaceParamSchema = z.object({
  workspaceId: ruleValidates.uuidRule(),
});

export type ServiceFeeWorkspaceParam = z.infer<
  typeof serviceFeeWorkspaceParamSchema
>;
