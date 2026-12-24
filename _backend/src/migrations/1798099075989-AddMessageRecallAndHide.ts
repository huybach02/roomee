import { MigrationInterface, QueryRunner } from "typeorm";

export class AddMessageRecallAndHide1798099075989 implements MigrationInterface {
    name = 'AddMessageRecallAndHide1798099075989'

    public async up(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`CREATE TABLE "message_hides" ("messageId" uuid NOT NULL, "userId" uuid NOT NULL, "createdAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "updatedAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "createdBy" uuid, "updatedBy" uuid, CONSTRAINT "PK_a79dd43fd09e828e8d77044c93b" PRIMARY KEY ("messageId", "userId"))`);
        await queryRunner.query(`ALTER TABLE "messages" ADD "recalledAt" TIMESTAMP WITH TIME ZONE`);
        await queryRunner.query(`ALTER TABLE "message_hides" ADD CONSTRAINT "FK_088242c536f003f35d06d25c16b" FOREIGN KEY ("messageId") REFERENCES "messages"("id") ON DELETE CASCADE ON UPDATE NO ACTION`);
        await queryRunner.query(`ALTER TABLE "message_hides" ADD CONSTRAINT "FK_08ebbe77183c7e9af60adbd2f4d" FOREIGN KEY ("userId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE NO ACTION`);
    }

    public async down(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`ALTER TABLE "message_hides" DROP CONSTRAINT "FK_08ebbe77183c7e9af60adbd2f4d"`);
        await queryRunner.query(`ALTER TABLE "message_hides" DROP CONSTRAINT "FK_088242c536f003f35d06d25c16b"`);
        await queryRunner.query(`ALTER TABLE "messages" DROP COLUMN "recalledAt"`);
        await queryRunner.query(`DROP TABLE "message_hides"`);
    }

}
