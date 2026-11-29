import { MigrationInterface, QueryRunner } from "typeorm";

export class CreateImagesTable1795941904269 implements MigrationInterface {
    name = 'CreateImagesTable1795941904269'

    public async up(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`CREATE TYPE "public"."images_status_enum" AS ENUM('temp', 'active')`);
        await queryRunner.query(`CREATE TABLE "images" ("id" uuid NOT NULL DEFAULT uuid_generate_v4(), "entityType" character varying(50), "entityId" uuid, "path" character varying(500) NOT NULL, "publicId" character varying(500) NOT NULL, "sortOrder" integer NOT NULL DEFAULT '0', "status" "public"."images_status_enum" NOT NULL DEFAULT 'temp', "mimeType" character varying(100), "size" integer, "createdAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "updatedAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "createdBy" uuid, "updatedBy" uuid, "deletedAt" TIMESTAMP WITH TIME ZONE, "deletedBy" uuid, CONSTRAINT "PK_1fe148074c6a1a91b63cb9ee3c9" PRIMARY KEY ("id"))`);
        await queryRunner.query(`CREATE INDEX "IDX_images_status_created_at" ON "images"  ("status", "createdAt") WHERE "deletedAt" IS NULL`);
        await queryRunner.query(`CREATE UNIQUE INDEX "IDX_images_path_active" ON "images"  ("path") WHERE "deletedAt" IS NULL`);
        await queryRunner.query(`CREATE INDEX "IDX_images_entity" ON "images"  ("entityType", "entityId") WHERE "deletedAt" IS NULL`);
    }

    public async down(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`DROP INDEX "public"."IDX_images_entity"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_images_path_active"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_images_status_created_at"`);
        await queryRunner.query(`DROP TABLE "images"`);
        await queryRunner.query(`DROP TYPE "public"."images_status_enum"`);
    }

}
