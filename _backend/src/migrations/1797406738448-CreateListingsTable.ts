import { MigrationInterface, QueryRunner } from "typeorm";

export class CreateListingsTable1797406738448 implements MigrationInterface {
    name = 'CreateListingsTable1797406738448'

    public async up(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`CREATE TYPE "public"."listings_genderpreference_enum" AS ENUM('any', 'male', 'female')`);
        await queryRunner.query(`CREATE TYPE "public"."listings_status_enum" AS ENUM('draft', 'published', 'hidden')`);
        await queryRunner.query(`CREATE TABLE "listings" ("id" uuid NOT NULL DEFAULT uuid_generate_v4(), "workspaceId" uuid NOT NULL, "roomId" uuid NOT NULL, "title" character varying(150), "description" text, "rentPrice" integer NOT NULL DEFAULT '0', "deposit" integer NOT NULL DEFAULT '0', "availableFrom" date, "minLeaseMonths" integer, "genderPreference" "public"."listings_genderpreference_enum" NOT NULL DEFAULT 'any', "status" "public"."listings_status_enum" NOT NULL DEFAULT 'draft', "publishedAt" TIMESTAMP WITH TIME ZONE, "pushedAt" TIMESTAMP WITH TIME ZONE, "createdAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "updatedAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "createdBy" uuid, "updatedBy" uuid, "deletedAt" TIMESTAMP WITH TIME ZONE, "deletedBy" uuid, CONSTRAINT "PK_520ecac6c99ec90bcf5a603cdcb" PRIMARY KEY ("id"))`);
        await queryRunner.query(`CREATE INDEX "IDX_listings_workspace_status_active" ON "listings"  ("workspaceId", "status") WHERE "deletedAt" IS NULL`);
        await queryRunner.query(`CREATE UNIQUE INDEX "UQ_listings_room_active" ON "listings"  ("roomId") WHERE "deletedAt" IS NULL`);
        await queryRunner.query(`ALTER TABLE "listings" ADD CONSTRAINT "FK_ee4969243828eddd7aee446680f" FOREIGN KEY ("workspaceId") REFERENCES "workspaces"("id") ON DELETE CASCADE ON UPDATE NO ACTION`);
        await queryRunner.query(`ALTER TABLE "listings" ADD CONSTRAINT "FK_a9e35de3885d4abfce431934b32" FOREIGN KEY ("roomId") REFERENCES "rooms"("id") ON DELETE CASCADE ON UPDATE NO ACTION`);
    }

    public async down(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`ALTER TABLE "listings" DROP CONSTRAINT "FK_a9e35de3885d4abfce431934b32"`);
        await queryRunner.query(`ALTER TABLE "listings" DROP CONSTRAINT "FK_ee4969243828eddd7aee446680f"`);
        await queryRunner.query(`DROP INDEX "public"."UQ_listings_room_active"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_listings_workspace_status_active"`);
        await queryRunner.query(`DROP TABLE "listings"`);
        await queryRunner.query(`DROP TYPE "public"."listings_status_enum"`);
        await queryRunner.query(`DROP TYPE "public"."listings_genderpreference_enum"`);
    }

}
