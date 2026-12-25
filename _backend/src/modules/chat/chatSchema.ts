import { z } from "zod";
import { ruleValidates } from "../../utils/ruleValidate.js";
import { AppError } from "../../utils/appError.js";
import { baseQuerySchema } from "../../utils/queryHelper.js";
import {
  CHAT_MESSAGE_MAX_LENGTH,
  CHAT_MESSAGES_PAGE_SIZE,
  CHAT_REACTIONS,
  MAX_PAGE_LIMIT,
  UPLOAD_MAX_FILES,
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

export const chatMessageParamSchema = chatConversationParamSchema.extend({
  messageId: ruleValidates.uuidRule(),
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

export const workspaceMessageParamSchema =
  workspaceConversationParamSchema.extend({
    messageId: ruleValidates.uuidRule(),
  });

export const conversationMemberParamSchema =
  workspaceConversationParamSchema.extend({
    userId: ruleValidates.uuidRule(),
  });

export const internalDirectParamSchema = workspaceParamSchema.extend({
  // Chữ thường để so sánh được với id trong DB.
  userId: ruleValidates.uuidRule().transform((id) => id.toLowerCase()),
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

const messageShape = z.object({
  content: ruleValidates
    .requiredString("Content", { min: 0, max: CHAT_MESSAGE_MAX_LENGTH })
    .default(""),
  imagePaths: z
    .array(ruleValidates.requiredString("Image path", { max: 500 }))
    .max(UPLOAD_MAX_FILES)
    .default([]),
  clientId: ruleValidates.uuidRule("Client ID"),
  replyToId: ruleValidates.uuidRule("Reply to ID").nullish(),
});

const hasBody = (dto: { content: string; imagePaths: string[] }): boolean =>
  dto.content.length > 0 || dto.imagePaths.length > 0;
const missingBody = { path: ["content"], message: "Content is required" };

export const sendMessageSchema = messageShape.refine(hasBody, missingBody);

export type SendMessageDto = z.infer<typeof sendMessageSchema>;

export const sendTenantMessageSchema = messageShape
  .extend({ listingId: ruleValidates.uuidRule("Listing ID").nullish() })
  .refine(hasBody, missingBody);

export type SendTenantMessageDto = z.infer<typeof sendTenantMessageSchema>;

export const sendWorkspaceMessageSchema = messageShape
  .extend({ isInternal: z.boolean().default(false) })
  .refine(hasBody, missingBody);

export type SendWorkspaceMessageDto = z.infer<
  typeof sendWorkspaceMessageSchema
>;

/** null là bỏ reaction. */
export const reactSchema = z.object({
  emoji: z.enum(CHAT_REACTIONS).nullable(),
});

export type ReactDto = z.infer<typeof reactSchema>;

export const markReadSchema = z.object({ seq: seqRule });

export type MarkReadDto = z.infer<typeof markReadSchema>;
