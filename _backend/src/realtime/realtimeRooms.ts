export const Rooms = {
  user: (userId: string): string => `user:${userId}`,
  workspace: (workspaceId: string): string => `ws:${workspaceId}`,
  workspaceModule: (workspaceId: string, module: string): string =>
    `ws:${workspaceId}:${module}`,
} as const;
