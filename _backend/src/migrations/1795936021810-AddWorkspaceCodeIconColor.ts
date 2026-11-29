import { MigrationInterface, QueryRunner } from "typeorm";

export class AddWorkspaceCodeIconColor1795936021810 implements MigrationInterface {
    name = 'AddWorkspaceCodeIconColor1795936021810'

    public async up(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`ALTER TABLE "workspaces" ADD "code" character varying(5)`);
        await queryRunner.query(`
            UPDATE "workspaces" AS w
            SET "code" = sub.generated_code
            FROM (
                SELECT id, 'KT' || LPAD(ROW_NUMBER() OVER (PARTITION BY "userId" ORDER BY "createdAt", "id")::text, 3, '0') AS generated_code
                FROM "workspaces"
                WHERE "code" IS NULL
            ) AS sub
            WHERE w.id = sub.id
        `);
        await queryRunner.query(`ALTER TABLE "workspaces" ALTER COLUMN "code" SET NOT NULL`);
        await queryRunner.query(`ALTER TABLE "workspaces" ADD "icon" character varying(50)`);
        await queryRunner.query(`ALTER TABLE "workspaces" ADD "color" character varying(7)`);
        await queryRunner.query(`CREATE UNIQUE INDEX "IDX_workspaces_user_code_active" ON "workspaces" ("userId", "code") WHERE "deletedAt" IS NULL`);
    }

    public async down(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`DROP INDEX "public"."IDX_workspaces_user_code_active"`);
        await queryRunner.query(`ALTER TABLE "workspaces" DROP COLUMN "color"`);
        await queryRunner.query(`ALTER TABLE "workspaces" DROP COLUMN "icon"`);
        await queryRunner.query(`ALTER TABLE "workspaces" DROP COLUMN "code"`);
    }

}
