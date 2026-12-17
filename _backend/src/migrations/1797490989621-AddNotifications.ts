import { MigrationInterface, QueryRunner } from "typeorm";

export class AddNotifications1797490989621 implements MigrationInterface {
    name = 'AddNotifications1797490989621'

    public async up(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`ALTER TABLE "refresh_tokens" ADD "fcmToken" character varying(255)`);
        await queryRunner.query(`ALTER TABLE "refresh_tokens" ADD "locale" character varying(5)`);
        await queryRunner.query(`CREATE INDEX "IDX_012408f7c01c66a700a8c0da3b" ON "refresh_tokens" ("fcmToken") `);
        await queryRunner.query(`CREATE TABLE "notifications" ("id" uuid NOT NULL DEFAULT uuid_generate_v4(), "eventId" uuid NOT NULL, "userId" uuid NOT NULL, "type" character varying(64) NOT NULL, "workspaceId" uuid, "entityId" character varying(64), "params" jsonb NOT NULL DEFAULT '{}', "readAt" TIMESTAMP WITH TIME ZONE, "createdAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "updatedAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "createdBy" uuid, "updatedBy" uuid, CONSTRAINT "PK_6a72c3c0f683f6462415e653c3a" PRIMARY KEY ("id"))`);
        await queryRunner.query(`CREATE INDEX "IDX_notifications_created" ON "notifications" ("createdAt") `);
        await queryRunner.query(`CREATE INDEX "IDX_notifications_user_unread" ON "notifications" ("userId") WHERE "readAt" IS NULL`);
        await queryRunner.query(`CREATE INDEX "IDX_notifications_user_created" ON "notifications" ("userId", "createdAt") `);
        await queryRunner.query(`CREATE UNIQUE INDEX "UQ_notifications_event_user" ON "notifications" ("eventId", "userId") `);
        await queryRunner.query(`ALTER TABLE "notifications" ADD CONSTRAINT "FK_692a909ee0fa9383e7859f9b406" FOREIGN KEY ("userId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE NO ACTION`);
        await queryRunner.query(`ALTER TABLE "notifications" ADD CONSTRAINT "FK_0252715141cc24f79871554e249" FOREIGN KEY ("workspaceId") REFERENCES "workspaces"("id") ON DELETE CASCADE ON UPDATE NO ACTION`);
    }

    public async down(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`ALTER TABLE "notifications" DROP CONSTRAINT "FK_0252715141cc24f79871554e249"`);
        await queryRunner.query(`ALTER TABLE "notifications" DROP CONSTRAINT "FK_692a909ee0fa9383e7859f9b406"`);
        await queryRunner.query(`DROP INDEX "public"."UQ_notifications_event_user"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_notifications_user_created"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_notifications_user_unread"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_notifications_created"`);
        await queryRunner.query(`DROP TABLE "notifications"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_012408f7c01c66a700a8c0da3b"`);
        await queryRunner.query(`ALTER TABLE "refresh_tokens" DROP COLUMN "locale"`);
        await queryRunner.query(`ALTER TABLE "refresh_tokens" DROP COLUMN "fcmToken"`);
    }

}
