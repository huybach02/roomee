import { MigrationInterface, QueryRunner } from "typeorm";

export class AddConversationPins1798102800000 implements MigrationInterface {
    name = 'AddConversationPins1798102800000'

    public async up(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`ALTER TABLE "conversation_reads" ADD "pinnedAt" TIMESTAMP WITH TIME ZONE`);
    }

    public async down(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`ALTER TABLE "conversation_reads" DROP COLUMN "pinnedAt"`);
    }

}
