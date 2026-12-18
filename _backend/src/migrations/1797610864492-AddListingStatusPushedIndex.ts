import { MigrationInterface, QueryRunner } from "typeorm";

export class AddListingStatusPushedIndex1797610864492 implements MigrationInterface {
    name = 'AddListingStatusPushedIndex1797610864492'

    public async up(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`CREATE INDEX "IDX_listings_status_pushed_active" ON "listings"  ("status", "pushedAt") WHERE "deletedAt" IS NULL`);
    }

    public async down(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`DROP INDEX "public"."IDX_listings_status_pushed_active"`);
    }

}
