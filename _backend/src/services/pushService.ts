import {
  cert,
  getApps,
  initializeApp,
  type App,
  type ServiceAccount,
} from "firebase-admin/app";
import { getMessaging, type Messaging } from "firebase-admin/messaging";
import { singleton } from "tsyringe";

const FCM_MULTICAST_LIMIT = 500;
const ANDROID_CHANNEL_ID = "roomee_default";
const INVALID_TOKEN_CODES = new Set([
  "messaging/registration-token-not-registered",
  "messaging/invalid-registration-token",
]);

export interface PushMulticastInput {
  tokens: string[];
  title: string;
  body: string;
  data: Record<string, string>;
  /** Số hiện trên icon app iOS; bỏ trống thì giữ nguyên số đang có. */
  unreadCount?: number;
  /** Push cùng tag thay thế nhau trên thanh thông báo. */
  tag?: string;
}

export interface PushMulticastResult {
  invalidTokens: string[];
}

@singleton()
export class PushService {
  private messaging: Messaging | null = null;
  private initialized = false;
  private disabledLogged = false;

  /**
   * Khởi tạo lazy Firebase Admin SDK từ FIREBASE_SERVICE_ACCOUNT_BASE64.
   * Biến trống thì tắt push (no-op) và chỉ log 1 lần.
   */
  public isEnabled(): boolean {
    return this.getMessagingClient() !== null;
  }

  public async sendMulticast(
    input: PushMulticastInput,
  ): Promise<PushMulticastResult> {
    const messaging = this.getMessagingClient();
    if (!messaging || input.tokens.length === 0) {
      return { invalidTokens: [] };
    }

    const invalidTokens: string[] = [];

    for (let i = 0; i < input.tokens.length; i += FCM_MULTICAST_LIMIT) {
      const chunk = input.tokens.slice(i, i + FCM_MULTICAST_LIMIT);
      const response = await messaging.sendEachForMulticast({
        tokens: chunk,
        notification: {
          title: input.title,
          body: input.body,
        },
        data: input.data,
        android: {
          priority: "high",
          notification: {
            channelId: ANDROID_CHANNEL_ID,
            ...(input.tag && { tag: input.tag }),
          },
        },
        apns: {
          ...(input.tag && { headers: { "apns-collapse-id": input.tag } }),
          payload: {
            aps: {
              sound: "default",
              ...(input.unreadCount !== undefined && {
                badge: input.unreadCount,
              }),
              ...(input.tag && { threadId: input.tag }),
            },
          },
        },
      });

      response.responses.forEach((res, idx) => {
        if (res.success) return;
        const code = res.error?.code;
        if (code && INVALID_TOKEN_CODES.has(code)) {
          invalidTokens.push(chunk[idx]);
          return;
        }
        console.error(
          `[PushService] Failed to deliver push to token index ${idx} (${code ?? "unknown"}):`,
          res.error?.message,
        );
      });
    }

    return { invalidTokens };
  }

  private getMessagingClient(): Messaging | null {
    if (this.initialized) return this.messaging;
    this.initialized = true;

    const raw = process.env.FIREBASE_SERVICE_ACCOUNT_BASE64?.trim();
    if (!raw) {
      if (!this.disabledLogged) {
        this.disabledLogged = true;
        console.warn(
          "[PushService] FIREBASE_SERVICE_ACCOUNT_BASE64 is not set; push notifications are disabled.",
        );
      }
      return null;
    }

    try {
      const json = Buffer.from(raw, "base64").toString("utf8");
      const serviceAccount = JSON.parse(json) as ServiceAccount;
      const app: App =
        getApps()[0] ?? initializeApp({ credential: cert(serviceAccount) });
      this.messaging = getMessaging(app);
      return this.messaging;
    } catch (error) {
      console.error(
        "[PushService] Failed to initialize Firebase Admin SDK:",
        error,
      );
      return null;
    }
  }
}
