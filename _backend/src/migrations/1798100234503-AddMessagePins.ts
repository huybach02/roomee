import { MigrationInterface, QueryRunner } from "typeorm";

export class AddMessagePins1798100234503 implements MigrationInterface {
    name = 'AddMessagePins1798100234503'

    public async up(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`ALTER TABLE "messages" ADD "pinnedAt" TIMESTAMP WITH TIME ZONE`);
        await queryRunner.query(`CREATE INDEX "IDX_messages_conversation_pinned" ON "messages"  ("conversationId") WHERE "pinnedAt" IS NOT NULL`);
    }

    public async down(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`DROP INDEX "public"."IDX_messages_conversation_pinned"`);
        await queryRunner.query(`ALTER TABLE "messages" DROP COLUMN "pinnedAt"`);
    }

}
