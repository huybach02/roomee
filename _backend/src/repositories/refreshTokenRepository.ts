import { injectable } from "tsyringe";
import { Repository } from "typeorm";
import { RefreshToken } from "../entities/refreshToken.js";
import { AppDataSource } from "../config/data-source.js";

@injectable()
export class RefreshTokenRepository extends Repository<RefreshToken> {
  constructor() {
    super(RefreshToken, AppDataSource.manager);
  }

  public async findByTokenHash(
    tokenHash: string,
  ): Promise<RefreshToken | null> {
    return this.findOne({
      where: { tokenHash },
      relations: {
        user: true,
      },
    });
  }

  /**
   * Tìm phiên theo tokenHash hiện tại HOẶC previousTokenHash để kiểm tra hợp lệ / phát hiện dùng lại token
   */
  public async findByCurrentOrPreviousTokenHash(
    tokenHash: string,
  ): Promise<RefreshToken | null> {
    return this.findOne({
      where: [{ tokenHash }, { previousTokenHash: tokenHash }],
      relations: {
        user: true,
      },
    });
  }

  public async revokeBySessionId(sessionId: string): Promise<void> {
    await this.update({ id: sessionId }, { isRevoked: true });
  }

  public async revokeAllUserSessions(
    userId: string,
    exceptSessionId?: string,
  ): Promise<string[]> {
    const qb = this.createQueryBuilder()
      .update(RefreshToken)
      .set({ isRevoked: true })
      .where('"userId" = :userId', { userId })
      .andWhere('"isRevoked" = false');

    if (exceptSessionId) {
      qb.andWhere("id != :exceptSessionId", { exceptSessionId });
    }

    const result = await qb.returning("id").execute();
    const rows = Array.isArray(result.raw)
      ? (result.raw as Array<{ id: string }>)
      : [];
    return rows.map((row) => row.id);
  }

  /**
   * Gắn FCM token vào phiên hiện tại. Gỡ token khỏi các phiên khác trước:
   * 1 máy chỉ thuộc 1 phiên, tránh tài khoản đăng nhập sau nhận push của tài khoản trước.
   */
  public async setFcmToken(
    sessionId: string,
    fcmToken: string,
    locale: string,
  ): Promise<void> {
    await this.manager.transaction(async (manager) => {
      await manager
        .createQueryBuilder()
        .update(RefreshToken)
        .set({ fcmToken: null })
        .where('"fcmToken" = :fcmToken', { fcmToken })
        .andWhere("id != :sessionId", { sessionId })
        .execute();

      await manager
        .createQueryBuilder()
        .update(RefreshToken)
        .set({ fcmToken, locale })
        .where("id = :sessionId", { sessionId })
        .execute();
    });
  }

  /** Các phiên còn hiệu lực có gắn FCM token của tập người nhận. */
  public async findActiveFcmTargetsByUsers(
    userIds: string[],
  ): Promise<
    Array<{ userId: string; fcmToken: string; locale: string | null }>
  > {
    if (userIds.length === 0) return [];

    return this.createQueryBuilder("rt")
      .select("rt.userId", "userId")
      .addSelect("rt.fcmToken", "fcmToken")
      .addSelect("rt.locale", "locale")
      .where("rt.userId IN (:...userIds)", { userIds })
      .andWhere("rt.isRevoked = false")
      .andWhere("rt.expiresAt > NOW()")
      .andWhere("rt.fcmToken IS NOT NULL")
      .getRawMany<{
        userId: string;
        fcmToken: string;
        locale: string | null;
      }>();
  }

  /** Gỡ các FCM token đã bị Firebase báo không còn hợp lệ. */
  public async clearFcmTokens(tokens: string[]): Promise<void> {
    if (tokens.length === 0) return;

    await this.createQueryBuilder()
      .update(RefreshToken)
      .set({ fcmToken: null })
      .where('"fcmToken" IN (:...tokens)', { tokens })
      .execute();
  }
}
