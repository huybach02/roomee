import { MigrationInterface, QueryRunner } from "typeorm";

export class CreateRoleAssignmentsTable1796962797471 implements MigrationInterface {
    name = 'CreateRoleAssignmentsTable1796962797471'

    public async up(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`CREATE TABLE "role_assignments" ("id" uuid NOT NULL DEFAULT uuid_generate_v4(), "userId" uuid NOT NULL, "roleId" uuid NOT NULL, "isPrimary" boolean NOT NULL DEFAULT false, "permissions" jsonb NOT NULL DEFAULT '{}', "startsAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "expiresAt" TIMESTAMP WITH TIME ZONE, "note" text, "createdAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "updatedAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "createdBy" uuid, "updatedBy" uuid, "deletedAt" TIMESTAMP WITH TIME ZONE, "deletedBy" uuid, CONSTRAINT "CHK_role_assignments_expires_by_type" CHECK (("isPrimary" = true AND "expiresAt" IS NULL) OR ("isPrimary" = false AND "expiresAt" IS NOT NULL)), CONSTRAINT "PK_fc2df9835ac1d2a34839f113783" PRIMARY KEY ("id"))`);
        await queryRunner.query(`CREATE INDEX "IDX_role_assignments_user_id" ON "role_assignments"  ("userId") `);
        await queryRunner.query(`CREATE INDEX "IDX_role_assignments_role_id" ON "role_assignments"  ("roleId") `);
        await queryRunner.query(`CREATE UNIQUE INDEX "IDX_role_assignments_user_role_active" ON "role_assignments"  ("userId", "roleId") WHERE "deletedAt" IS NULL`);
        await queryRunner.query(`CREATE UNIQUE INDEX "IDX_role_assignments_user_primary_active" ON "role_assignments"  ("userId") WHERE "isPrimary" = true AND "deletedAt" IS NULL`);
        await queryRunner.query(`ALTER TABLE "role_assignments" ADD CONSTRAINT "FK_4c31464b76da5895e211a5d2099" FOREIGN KEY ("userId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE NO ACTION`);
        await queryRunner.query(`ALTER TABLE "role_assignments" ADD CONSTRAINT "FK_6000ca1e3e8add1eb504f139a7b" FOREIGN KEY ("roleId") REFERENCES "roles"("id") ON DELETE CASCADE ON UPDATE NO ACTION`);
    }

    public async down(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`ALTER TABLE "role_assignments" DROP CONSTRAINT "FK_6000ca1e3e8add1eb504f139a7b"`);
        await queryRunner.query(`ALTER TABLE "role_assignments" DROP CONSTRAINT "FK_4c31464b76da5895e211a5d2099"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_role_assignments_user_primary_active"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_role_assignments_user_role_active"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_role_assignments_role_id"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_role_assignments_user_id"`);
        await queryRunner.query(`DROP TABLE "role_assignments"`);
    }

}
