import type { PermissionKey } from "../utils/permission.js";

interface NotificationDefinition {
  /** Gửi theo workspace thì chỉ người có quyền này mới nhận. null = ai truy cập được workspace cũng nhận. */
  permission: PermissionKey | null;
}

/**
 * Danh sách loại thông báo. Nội dung: `notificationTypes.<type>.title` / `.body` trong locales.
 */
export const NOTIFICATION_CATALOG = {
  "roleAssignment.assigned": { permission: null },
  "staff.created": { permission: "staff.view" },
  "chat.mention": { permission: null },
  "chat.internalMention": { permission: null },
} as const satisfies Record<string, NotificationDefinition>;

export type NotificationType = keyof typeof NOTIFICATION_CATALOG;
