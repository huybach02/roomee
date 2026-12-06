import { MigrationInterface, QueryRunner } from "typeorm";

export class AddStaffProfileFields1796570362330 implements MigrationInterface {
    name = 'AddStaffProfileFields1796570362330'

    public async up(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`ALTER TABLE "users" ADD "lastLoginAt" TIMESTAMP WITH TIME ZONE`);
        await queryRunner.query(`ALTER TABLE "workspace_staffs" ADD "staffCode" character varying(20)`);
        await queryRunner.query(`ALTER TABLE "workspace_staffs" ADD "joinedAt" date`);
        await queryRunner.query(`CREATE TYPE "public"."workspace_staffs_employeestatus_enum" AS ENUM('probation', 'active', 'on_leave')`);
        await queryRunner.query(`ALTER TABLE "workspace_staffs" ADD "employeeStatus" "public"."workspace_staffs_employeestatus_enum" NOT NULL DEFAULT 'active'`);
        await queryRunner.query(`ALTER TABLE "workspace_staffs" ADD "notes" text`);

        // Backfill dữ liệu cũ trước khi đặt NOT NULL
        await queryRunner.query(`UPDATE "workspace_staffs" SET "joinedAt" = "createdAt"::date WHERE "joinedAt" IS NULL`);
        await queryRunner.query(`
            UPDATE "workspace_staffs" ws
            SET "staffCode" = x."staffCode"
            FROM (
                SELECT s."id",
                       w."code" || '-NV' || LPAD(
                           ROW_NUMBER() OVER (
                               PARTITION BY s."workspaceId"
                               ORDER BY s."createdAt" ASC
                           )::text,
                           2,
                           '0'
                       ) AS "staffCode"
                FROM "workspace_staffs" s
                INNER JOIN "workspaces" w ON w."id" = s."workspaceId"
                WHERE s."staffCode" IS NULL
            ) x
            WHERE ws."id" = x."id"
        `);

        await queryRunner.query(`ALTER TABLE "workspace_staffs" ALTER COLUMN "staffCode" SET NOT NULL`);
        await queryRunner.query(`ALTER TABLE "workspace_staffs" ALTER COLUMN "joinedAt" SET NOT NULL`);
        await queryRunner.query(`CREATE UNIQUE INDEX "IDX_workspace_staffs_workspace_staff_code_active" ON "workspace_staffs"  ("workspaceId", "staffCode") WHERE "deletedAt" IS NULL`);
    }

    public async down(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`DROP INDEX "public"."IDX_workspace_staffs_workspace_staff_code_active"`);
        await queryRunner.query(`ALTER TABLE "workspace_staffs" DROP COLUMN "notes"`);
        await queryRunner.query(`ALTER TABLE "workspace_staffs" DROP COLUMN "employeeStatus"`);
        await queryRunner.query(`DROP TYPE "public"."workspace_staffs_employeestatus_enum"`);
        await queryRunner.query(`ALTER TABLE "workspace_staffs" DROP COLUMN "joinedAt"`);
        await queryRunner.query(`ALTER TABLE "workspace_staffs" DROP COLUMN "staffCode"`);
        await queryRunner.query(`ALTER TABLE "users" DROP COLUMN "lastLoginAt"`);
    }

}
