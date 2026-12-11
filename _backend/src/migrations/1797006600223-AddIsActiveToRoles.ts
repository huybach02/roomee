import { MigrationInterface, QueryRunner } from "typeorm";

export class AddIsActiveToRoles1797006600223 implements MigrationInterface {
    name = 'AddIsActiveToRoles1797006600223'

    public async up(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`ALTER TABLE "roles" ADD "isActive" boolean NOT NULL DEFAULT true`);
    }

    public async down(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`ALTER TABLE "roles" DROP COLUMN "isActive"`);
    }

}
