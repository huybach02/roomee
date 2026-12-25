import { MigrationInterface, QueryRunner } from "typeorm";

export class AddInternalConversations1798165636209 implements MigrationInterface {
    name = 'AddInternalConversations1798165636209'

    public async up(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`CREATE TYPE "public"."conversations_type_enum" AS ENUM('tenant', 'internal_group', 'internal_direct')`);
        await queryRunner.query(`ALTER TABLE "conversations" ADD "type" "public"."conversations_type_enum" NOT NULL DEFAULT 'tenant'`);
        await queryRunner.query(`ALTER TABLE "conversations" ADD "directUserLowId" uuid`);
        await queryRunner.query(`ALTER TABLE "conversations" ADD "directUserHighId" uuid`);
        await queryRunner.query(`ALTER TABLE "conversations" ALTER COLUMN "tenantId" DROP NOT NULL`);
        await queryRunner.query(`CREATE UNIQUE INDEX "UQ_conversations_internal_direct" ON "conversations"  ("workspaceId", "directUserLowId", "directUserHighId") WHERE "type" = 'internal_direct'`);
        await queryRunner.query(`CREATE UNIQUE INDEX "UQ_conversations_internal_group" ON "conversations"  ("workspaceId") WHERE "type" = 'internal_group'`);
        await queryRunner.query(`ALTER TABLE "conversations" ADD CONSTRAINT "CHK_conversations_type" CHECK (("type" = 'tenant' AND "tenantId" IS NOT NULL AND "directUserLowId" IS NULL AND "directUserHighId" IS NULL)
  OR ("type" = 'internal_group' AND "tenantId" IS NULL AND "directUserLowId" IS NULL AND "directUserHighId" IS NULL)
  OR ("type" = 'internal_direct' AND "tenantId" IS NULL AND "directUserLowId" IS NOT NULL AND "directUserHighId" IS NOT NULL AND "directUserLowId" < "directUserHighId"))`);
        await queryRunner.query(`ALTER TABLE "conversations" ADD CONSTRAINT "FK_66e099798b8acc89c684f9ac5e4" FOREIGN KEY ("directUserLowId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE NO ACTION`);
        await queryRunner.query(`ALTER TABLE "conversations" ADD CONSTRAINT "FK_959d3707185d819d71c4aeae128" FOREIGN KEY ("directUserHighId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE NO ACTION`);
    }

    public async down(queryRunner: QueryRunner): Promise<void> {
        // Bản cũ bắt buộc có người thuê nên không giữ được cuộc trò chuyện nội bộ.
        await queryRunner.query(`DELETE FROM "conversations" WHERE "type" <> 'tenant'`);
        await queryRunner.query(`ALTER TABLE "conversations" DROP CONSTRAINT "FK_959d3707185d819d71c4aeae128"`);
        await queryRunner.query(`ALTER TABLE "conversations" DROP CONSTRAINT "FK_66e099798b8acc89c684f9ac5e4"`);
        await queryRunner.query(`ALTER TABLE "conversations" DROP CONSTRAINT "CHK_conversations_type"`);
        await queryRunner.query(`DROP INDEX "public"."UQ_conversations_internal_group"`);
        await queryRunner.query(`DROP INDEX "public"."UQ_conversations_internal_direct"`);
        await queryRunner.query(`ALTER TABLE "conversations" ALTER COLUMN "tenantId" SET NOT NULL`);
        await queryRunner.query(`ALTER TABLE "conversations" DROP COLUMN "directUserHighId"`);
        await queryRunner.query(`ALTER TABLE "conversations" DROP COLUMN "directUserLowId"`);
        await queryRunner.query(`ALTER TABLE "conversations" DROP COLUMN "type"`);
        await queryRunner.query(`DROP TYPE "public"."conversations_type_enum"`);
    }

}
