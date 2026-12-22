import { z } from "zod";
import { ruleValidates } from "../../utils/ruleValidate.js";
import { AppError } from "../../utils/appError.js";
import { baseQuerySchema } from "../../utils/queryHelper.js";
import {
  CHAT_MESSAGE_MAX_LENGTH,
  CHAT_MESSAGES_PAGE_SIZE,
  MAX_PAGE_LIMIT,
} from "../../utils/constanst.js";

export function parseInput<T extends z.ZodType>(
  schema: T,
  input: unknown,
): z.output<T> {
  const parsed = schema.safeParse(input);
  if (parsed.success) return parsed.data;

  throw AppError.badRequest(
    t("validation.failed"),
    parsed.error.issues.map((issue) => ({
      field: issue.path.join("."),
      message: issue.message,
    })),
  );
}

/** Số thứ tự tin, truyền dạng chuỗi vì là bigint. */
const seqRule = z.string().regex(/^\d{1,18}$/, "seq is invalid");

export const chatConversationParamSchema = z.object({
  id: ruleValidates.uuidRule(),
});

export const chatListingParamSchema = z.object({
  listingId: ruleValidates.uuidRule(),
});

export const workspaceParamSchema = z.object({
  workspaceId: ruleValidates.uuidRule(),
});

export const workspaceConversationParamSchema = workspaceParamSchema.extend({
  id: ruleValidates.uuidRule(),
});

export const conversationMemberParamSchema =
  workspaceConversationParamSchema.extend({
    userId: ruleValidates.uuidRule(),
  });

export const tenantConversationQuerySchema = baseQuerySchema.pick({
  page: true,
  limit: true,
});

export type TenantConversationQueryDto = z.infer<
  typeof tenantConversationQuerySchema
>;

export const workspaceConversationQuerySchema = baseQuerySchema
  .pick({ page: true, limit: true, search: true })
  .extend({
    filter: z.enum(["all", "awaiting", "mentioned", "unread"]).default("all"),
  });

export type WorkspaceConversationQueryDto = z.infer<
  typeof workspaceConversationQuerySchema
>;

export const messageQuerySchema = z.object({
  before: seqRule.optional(),
  limit: z.coerce
    .number()
    .int()
    .min(1)
    .max(MAX_PAGE_LIMIT)
    .default(CHAT_MESSAGES_PAGE_SIZE),
});

export type MessageQueryDto = z.infer<typeof messageQuerySchema>;

export const sendMessageSchema = z.object({
  content: ruleValidates.requiredString("Content", {
    max: CHAT_MESSAGE_MAX_LENGTH,
  }),
  clientId: ruleValidates.uuidRule("Client ID"),
});

export type SendMessageDto = z.infer<typeof sendMessageSchema>;

export const sendTenantMessageSchema = sendMessageSchema.extend({
  listingId: ruleValidates.uuidRule("Listing ID").nullish(),
});

export type SendTenantMessageDto = z.infer<typeof sendTenantMessageSchema>;

export const markReadSchema = z.object({ seq: seqRule });

export type MarkReadDto = z.infer<typeof markReadSchema>;
