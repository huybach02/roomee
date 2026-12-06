import { MigrationInterface, QueryRunner } from "typeorm";

export class CreateWorkspaceStaffsTable1796549220551 implements MigrationInterface {
    name = 'CreateWorkspaceStaffsTable1796549220551'

    public async up(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`CREATE TABLE "workspace_staffs" ("id" uuid NOT NULL DEFAULT uuid_generate_v4(), "workspaceId" uuid NOT NULL, "userId" uuid NOT NULL, "createdAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "updatedAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "createdBy" uuid, "updatedBy" uuid, "deletedAt" TIMESTAMP WITH TIME ZONE, "deletedBy" uuid, CONSTRAINT "PK_0aa296056e2c7ad0ce62ba8b9a2" PRIMARY KEY ("id"))`);
        await queryRunner.query(`CREATE INDEX "IDX_workspace_staffs_workspace_id" ON "workspace_staffs"  ("workspaceId") `);
        await queryRunner.query(`CREATE INDEX "IDX_workspace_staffs_user_id" ON "workspace_staffs"  ("userId") `);
        await queryRunner.query(`CREATE UNIQUE INDEX "IDX_workspace_staffs_workspace_user_active" ON "workspace_staffs"  ("workspaceId", "userId") WHERE "deletedAt" IS NULL`);
        await queryRunner.query(`ALTER TABLE "workspace_staffs" ADD CONSTRAINT "FK_d059e0fc4de7a96a587842c9e14" FOREIGN KEY ("workspaceId") REFERENCES "workspaces"("id") ON DELETE CASCADE ON UPDATE NO ACTION`);
        await queryRunner.query(`ALTER TABLE "workspace_staffs" ADD CONSTRAINT "FK_89a2cab70ae0f1338d3e71cac5f" FOREIGN KEY ("userId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE NO ACTION`);
    }

    public async down(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`ALTER TABLE "workspace_staffs" DROP CONSTRAINT "FK_89a2cab70ae0f1338d3e71cac5f"`);
        await queryRunner.query(`ALTER TABLE "workspace_staffs" DROP CONSTRAINT "FK_d059e0fc4de7a96a587842c9e14"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_workspace_staffs_workspace_user_active"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_workspace_staffs_user_id"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_workspace_staffs_workspace_id"`);
        await queryRunner.query(`DROP TABLE "workspace_staffs"`);
    }

}
