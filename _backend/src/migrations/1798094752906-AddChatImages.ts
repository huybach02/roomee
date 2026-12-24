import { MigrationInterface, QueryRunner } from "typeorm";

export class AddChatImages1798094752906 implements MigrationInterface {
    name = 'AddChatImages1798094752906'

    public async up(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`ALTER TYPE "public"."messages_type_enum" ADD VALUE 'image'`);
    }

    public async down(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`CREATE TYPE "public"."messages_type_enum_old" AS ENUM('text', 'listing', 'system')`);
        await queryRunner.query(`ALTER TABLE "messages" ALTER COLUMN "type" TYPE "public"."messages_type_enum_old" USING "type"::"text"::"public"."messages_type_enum_old"`);
        await queryRunner.query(`DROP TYPE "public"."messages_type_enum"`);
        await queryRunner.query(`ALTER TYPE "public"."messages_type_enum_old" RENAME TO "messages_type_enum"`);
    }

}
