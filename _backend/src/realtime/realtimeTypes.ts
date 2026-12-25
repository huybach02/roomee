export const REALTIME_EVENT_SYNC = "sync" as const;

export const RealtimeEntity = {
  WORKSPACE: "workspace",
  ROOM: "room",
  STAFF: "staff",
  SERVICE_FEE: "service_fee",
  LISTING: "listing",
  ROLE: "role",
  PERMISSION: "permission",
  NOTIFICATION: "notification",
  CONVERSATION: "conversation",
  CHAT_MESSAGE: "chat_message",
  INTERNAL_CONVERSATION: "internal_conversation",
  CHAT_READ: "chat_read",
  CHAT_TYPING: "chat_typing",
} as const;

export type RealtimeEntityType =
  (typeof RealtimeEntity)[keyof typeof RealtimeEntity];

export const RealtimeAction = {
  CREATED: "created",
  UPDATED: "updated",
  DELETED: "deleted",
  BULK_CHANGED: "bulk_changed",
} as const;

export type RealtimeActionType =
  (typeof RealtimeAction)[keyof typeof RealtimeAction];

export interface RealtimeEnvelope<T = unknown> {
  entity: RealtimeEntityType;
  action: RealtimeActionType;
  id?: string;
  workspaceId?: string;
  actorId: string | null;
  version?: string;
  at: string;
  data?: T;
}

export interface RealtimeEmitPayload<T = unknown> {
  entity: RealtimeEntityType;
  action: RealtimeActionType;
  id?: string;
  workspaceId?: string;
  actorId?: string | null;
  version?: string | Date;
  at?: string;
  data?: T;
}

export interface SocketAuthData {
  userId: string;
  role: string;
  sid?: string;
}
