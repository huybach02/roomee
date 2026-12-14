import { MigrationInterface, QueryRunner } from "typeorm";

export class CreateAmenitiesAndRoomAmenitiesTables1797256722458 implements MigrationInterface {
    name = 'CreateAmenitiesAndRoomAmenitiesTables1797256722458'

    public async up(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`CREATE TYPE "public"."amenities_category_enum" AS ENUM('in_room', 'building', 'surrounding')`);
        await queryRunner.query(`CREATE TABLE "amenities" ("id" uuid NOT NULL DEFAULT uuid_generate_v4(), "code" character varying(50) NOT NULL, "name" character varying(100) NOT NULL, "nameEn" character varying(100), "icon" character varying(50), "category" "public"."amenities_category_enum" NOT NULL DEFAULT 'in_room', "sortOrder" integer NOT NULL DEFAULT '0', "isActive" boolean NOT NULL DEFAULT true, "createdAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "updatedAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "createdBy" uuid, "updatedBy" uuid, CONSTRAINT "PK_c0777308847b3556086f2fb233e" PRIMARY KEY ("id"))`);
        await queryRunner.query(`CREATE INDEX "IDX_amenities_active_sort" ON "amenities"  ("isActive", "sortOrder") `);
        await queryRunner.query(`CREATE UNIQUE INDEX "UQ_amenities_code" ON "amenities"  ("code") `);
        await queryRunner.query(`CREATE TABLE "room_amenities" ("id" uuid NOT NULL DEFAULT uuid_generate_v4(), "roomId" uuid NOT NULL, "amenityId" uuid, "customName" character varying(100), "sortOrder" integer NOT NULL DEFAULT '0', "createdAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "updatedAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "createdBy" uuid, "updatedBy" uuid, CONSTRAINT "CHK_room_amenities_source" CHECK (("amenityId" IS NOT NULL) <> ("customName" IS NOT NULL)), CONSTRAINT "PK_3812057aa7d58f8f6dd349c622e" PRIMARY KEY ("id"))`);
        await queryRunner.query(`CREATE INDEX "IDX_room_amenities_amenity" ON "room_amenities"  ("amenityId") `);
        await queryRunner.query(`CREATE UNIQUE INDEX "UQ_room_amenities_room_amenity" ON "room_amenities"  ("roomId", "amenityId") WHERE "amenityId" IS NOT NULL`);
        // Functional index: không cho trùng "Tiện nghi khác" (không phân biệt hoa/thường) trong cùng phòng.
        await queryRunner.query(`CREATE UNIQUE INDEX "UQ_room_amenities_room_custom_name" ON "room_amenities" ("roomId", lower("customName")) WHERE "amenityId" IS NULL`);
        await queryRunner.query(`ALTER TABLE "room_amenities" ADD CONSTRAINT "FK_19e2338246643324027e4f57d06" FOREIGN KEY ("roomId") REFERENCES "rooms"("id") ON DELETE CASCADE ON UPDATE NO ACTION`);
        await queryRunner.query(`ALTER TABLE "room_amenities" ADD CONSTRAINT "FK_e8cd72008eb4f6874402f61c6c4" FOREIGN KEY ("amenityId") REFERENCES "amenities"("id") ON DELETE RESTRICT ON UPDATE NO ACTION`);
    }

    public async down(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`ALTER TABLE "room_amenities" DROP CONSTRAINT "FK_e8cd72008eb4f6874402f61c6c4"`);
        await queryRunner.query(`ALTER TABLE "room_amenities" DROP CONSTRAINT "FK_19e2338246643324027e4f57d06"`);
        await queryRunner.query(`DROP INDEX "public"."UQ_room_amenities_room_custom_name"`);
        await queryRunner.query(`DROP INDEX "public"."UQ_room_amenities_room_amenity"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_room_amenities_amenity"`);
        await queryRunner.query(`DROP TABLE "room_amenities"`);
        await queryRunner.query(`DROP INDEX "public"."UQ_amenities_code"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_amenities_active_sort"`);
        await queryRunner.query(`DROP TABLE "amenities"`);
        await queryRunner.query(`DROP TYPE "public"."amenities_category_enum"`);
    }

}
