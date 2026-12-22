export const PERMISSION_CATALOG = {
  room: ["view", "create", "edit", "delete"],
  staff: ["view", "create", "edit", "delete"],
  serviceFee: ["view", "edit"],
  listing: ["view", "create", "edit", "delete"],
  chat: ["view", "reply"],
} as const;
