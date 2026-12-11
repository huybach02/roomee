import { MigrationInterface, QueryRunner } from "typeorm";

export class CreateRolesTable1796955904127 implements MigrationInterface {
    name = 'CreateRolesTable1796955904127'

    public async up(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`CREATE TABLE "roles" ("id" uuid NOT NULL DEFAULT uuid_generate_v4(), "workspaceId" uuid NOT NULL, "name" character varying(100) NOT NULL, "description" text, "permissions" jsonb NOT NULL DEFAULT '{}', "createdAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "updatedAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "createdBy" uuid, "updatedBy" uuid, "deletedAt" TIMESTAMP WITH TIME ZONE, "deletedBy" uuid, CONSTRAINT "PK_c1433d71a4838793a49dcad46ab" PRIMARY KEY ("id"))`);
        await queryRunner.query(`CREATE INDEX "IDX_roles_workspace_id" ON "roles"  ("workspaceId") `);
        await queryRunner.query(`CREATE UNIQUE INDEX "IDX_roles_workspace_name_active" ON "roles"  ("workspaceId", "name") WHERE "deletedAt" IS NULL`);
        await queryRunner.query(`ALTER TABLE "roles" ADD CONSTRAINT "FK_0cb01b8db12e6ea34af355dabc0" FOREIGN KEY ("workspaceId") REFERENCES "workspaces"("id") ON DELETE CASCADE ON UPDATE NO ACTION`);
    }

    public async down(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`ALTER TABLE "roles" DROP CONSTRAINT "FK_0cb01b8db12e6ea34af355dabc0"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_roles_workspace_name_active"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_roles_workspace_id"`);
        await queryRunner.query(`DROP TABLE "roles"`);
    }

}
