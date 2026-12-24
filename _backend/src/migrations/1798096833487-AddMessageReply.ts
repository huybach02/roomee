import { MigrationInterface, QueryRunner } from "typeorm";

export class AddMessageReply1798096833487 implements MigrationInterface {
    name = 'AddMessageReply1798096833487'

    public async up(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`ALTER TABLE "messages" ADD "replyToId" uuid`);
        await queryRunner.query(`ALTER TABLE "messages" ADD CONSTRAINT "FK_f550135b17eaf7c5452ae5fd4a8" FOREIGN KEY ("replyToId") REFERENCES "messages"("id") ON DELETE SET NULL ON UPDATE NO ACTION`);
    }

    public async down(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`ALTER TABLE "messages" DROP CONSTRAINT "FK_f550135b17eaf7c5452ae5fd4a8"`);
        await queryRunner.query(`ALTER TABLE "messages" DROP COLUMN "replyToId"`);
    }

}
