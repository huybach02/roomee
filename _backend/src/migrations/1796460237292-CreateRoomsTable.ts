import { MigrationInterface, QueryRunner } from "typeorm";

export class CreateRoomsTable1796460237292 implements MigrationInterface {
    name = 'CreateRoomsTable1796460237292'

    public async up(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`CREATE TYPE "public"."rooms_status_enum" AS ENUM('available', 'occupied', 'maintenance', 'inactive')`);
        await queryRunner.query(`CREATE TABLE "rooms" ("id" uuid NOT NULL DEFAULT uuid_generate_v4(), "workspaceId" uuid NOT NULL, "code" character varying(20) NOT NULL, "name" character varying(100), "floor" integer, "area" double precision, "rentPrice" integer NOT NULL DEFAULT '0', "deposit" integer NOT NULL DEFAULT '0', "maxOccupants" integer NOT NULL DEFAULT '1', "status" "public"."rooms_status_enum" NOT NULL DEFAULT 'available', "description" text, "createdAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "updatedAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "createdBy" uuid, "updatedBy" uuid, "deletedAt" TIMESTAMP WITH TIME ZONE, "deletedBy" uuid, CONSTRAINT "PK_0368a2d7c215f2d0458a54933f2" PRIMARY KEY ("id"))`);
        await queryRunner.query(`CREATE INDEX "IDX_rooms_workspace_status_active" ON "rooms"  ("workspaceId", "status") WHERE "deletedAt" IS NULL`);
        await queryRunner.query(`CREATE UNIQUE INDEX "IDX_rooms_workspace_code_active" ON "rooms"  ("workspaceId", "code") WHERE "deletedAt" IS NULL`);
        await queryRunner.query(`ALTER TABLE "rooms" ADD CONSTRAINT "FK_10e4cd0f063077d6dde96161236" FOREIGN KEY ("workspaceId") REFERENCES "workspaces"("id") ON DELETE CASCADE ON UPDATE NO ACTION`);
    }

    public async down(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`ALTER TABLE "rooms" DROP CONSTRAINT "FK_10e4cd0f063077d6dde96161236"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_rooms_workspace_code_active"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_rooms_workspace_status_active"`);
        await queryRunner.query(`DROP TABLE "rooms"`);
        await queryRunner.query(`DROP TYPE "public"."rooms_status_enum"`);
    }

}
