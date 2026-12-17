import { z } from "zod";
import { ruleValidates } from "../../utils/ruleValidate.js";
import { baseQuerySchema } from "../../utils/queryHelper.js";

export const notificationIdParamSchema = z.object({
  id: ruleValidates.uuidRule(),
});

export type NotificationIdParam = z.infer<typeof notificationIdParamSchema>;

export const notificationQuerySchema = baseQuerySchema.pick({
  page: true,
  limit: true,
});

export type NotificationQueryDto = z.infer<typeof notificationQuerySchema>;

export const deviceTokenSchema = z.object({
  fcmToken: ruleValidates.requiredString({ max: 255 }),
});

export type DeviceTokenDto = z.infer<typeof deviceTokenSchema>;
