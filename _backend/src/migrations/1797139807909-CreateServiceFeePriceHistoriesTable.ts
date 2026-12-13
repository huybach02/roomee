import { MigrationInterface, QueryRunner } from "typeorm";

export class CreateServiceFeePriceHistoriesTable1797139807909 implements MigrationInterface {
    name = 'CreateServiceFeePriceHistoriesTable1797139807909'

    public async up(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`CREATE TYPE "public"."service_fee_price_histories_chargetypebefore_enum" AS ENUM('by_meter', 'by_quantity', 'per_person', 'per_room')`);
        await queryRunner.query(`CREATE TYPE "public"."service_fee_price_histories_chargetypeafter_enum" AS ENUM('by_meter', 'by_quantity', 'per_person', 'per_room')`);
        await queryRunner.query(`CREATE TABLE "service_fee_price_histories" ("id" uuid NOT NULL DEFAULT uuid_generate_v4(), "serviceFeeId" uuid NOT NULL, "priceBefore" integer NOT NULL, "priceAfter" integer NOT NULL, "unitBefore" character varying(20), "unitAfter" character varying(20), "chargeTypeBefore" "public"."service_fee_price_histories_chargetypebefore_enum" NOT NULL, "chargeTypeAfter" "public"."service_fee_price_histories_chargetypeafter_enum" NOT NULL, "changedBy" uuid, "createdAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), CONSTRAINT "PK_458c8e127aa0f502ac04ef9823a" PRIMARY KEY ("id"))`);
        await queryRunner.query(`CREATE INDEX "IDX_service_fee_price_histories_fee_created" ON "service_fee_price_histories"  ("serviceFeeId", "createdAt") `);
        await queryRunner.query(`ALTER TABLE "service_fee_price_histories" ADD CONSTRAINT "FK_f74937a5b7dc17e7b9376fe61a2" FOREIGN KEY ("serviceFeeId") REFERENCES "service_fees"("id") ON DELETE CASCADE ON UPDATE NO ACTION`);
        await queryRunner.query(`ALTER TABLE "service_fee_price_histories" ADD CONSTRAINT "FK_5a428ba8821bf9aa578874f0041" FOREIGN KEY ("changedBy") REFERENCES "users"("id") ON DELETE SET NULL ON UPDATE NO ACTION`);
    }

    public async down(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`ALTER TABLE "service_fee_price_histories" DROP CONSTRAINT "FK_5a428ba8821bf9aa578874f0041"`);
        await queryRunner.query(`ALTER TABLE "service_fee_price_histories" DROP CONSTRAINT "FK_f74937a5b7dc17e7b9376fe61a2"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_service_fee_price_histories_fee_created"`);
        await queryRunner.query(`DROP TABLE "service_fee_price_histories"`);
        await queryRunner.query(`DROP TYPE "public"."service_fee_price_histories_chargetypeafter_enum"`);
        await queryRunner.query(`DROP TYPE "public"."service_fee_price_histories_chargetypebefore_enum"`);
    }

}
