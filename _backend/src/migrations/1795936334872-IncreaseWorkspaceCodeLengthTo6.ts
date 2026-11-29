import { MigrationInterface, QueryRunner } from "typeorm";

export class IncreaseWorkspaceCodeLengthTo61795936334872 implements MigrationInterface {
    name = 'IncreaseWorkspaceCodeLengthTo61795936334872'

    public async up(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`ALTER TABLE "workspaces" ALTER COLUMN "code" TYPE character varying(6)`);
    }

    public async down(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`ALTER TABLE "workspaces" ALTER COLUMN "code" TYPE character varying(5)`);
    }

}
