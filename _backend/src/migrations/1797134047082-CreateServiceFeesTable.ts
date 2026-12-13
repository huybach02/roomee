import { MigrationInterface, QueryRunner } from "typeorm";

export class CreateServiceFeesTable1797134047082 implements MigrationInterface {
    name = 'CreateServiceFeesTable1797134047082'

    public async up(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`CREATE TYPE "public"."service_fees_chargetype_enum" AS ENUM('by_meter', 'by_quantity', 'per_person', 'per_room')`);
        await queryRunner.query(`CREATE TABLE "service_fees" ("id" uuid NOT NULL DEFAULT uuid_generate_v4(), "workspaceId" uuid NOT NULL, "code" character varying(50), "name" character varying(100) NOT NULL, "chargeType" "public"."service_fees_chargetype_enum" NOT NULL DEFAULT 'per_room', "unit" character varying(20), "price" integer NOT NULL DEFAULT '0', "note" text, "isSystem" boolean NOT NULL DEFAULT false, "isActive" boolean NOT NULL DEFAULT true, "createdAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "updatedAt" TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(), "createdBy" uuid, "updatedBy" uuid, "deletedAt" TIMESTAMP WITH TIME ZONE, "deletedBy" uuid, CONSTRAINT "PK_f289d96abe036ed8221bb40257d" PRIMARY KEY ("id"))`);
        await queryRunner.query(`CREATE UNIQUE INDEX "IDX_service_fees_workspace_code_active" ON "service_fees"  ("workspaceId", "code") WHERE "deletedAt" IS NULL AND code IS NOT NULL`);
        await queryRunner.query(`CREATE UNIQUE INDEX "IDX_service_fees_workspace_name_active" ON "service_fees"  ("workspaceId", "name") WHERE "deletedAt" IS NULL`);
        await queryRunner.query(`ALTER TABLE "service_fees" ADD CONSTRAINT "FK_cd20508ec04516ca9b52e9d3c37" FOREIGN KEY ("workspaceId") REFERENCES "workspaces"("id") ON DELETE CASCADE ON UPDATE NO ACTION`);
        // Backfill 4 phí mặc định cho mọi workspace chưa xoá. Dùng WHERE NOT EXISTS để chạy lại vẫn idempotent.
        await queryRunner.query(`INSERT INTO "service_fees"
            ("workspaceId", "code", "name", "chargeType", "unit", "price", "isSystem", "isActive", "createdAt", "updatedAt")
            SELECT w.id, v.code, v.name, v.charge_type::"public"."service_fees_chargetype_enum", v.unit, 0, true, true, now(), now()
            FROM "workspaces" w
            CROSS JOIN (
                VALUES
                    ('electricity', 'Tiền điện',  'by_meter', 'kWh'),
                    ('water',       'Tiền nước',  'by_meter', 'm³'),
                    ('wifi',        'Wifi',       'per_room', NULL),
                    ('garbage',     'Phí đổ rác', 'per_room', NULL)
            ) AS v(code, name, charge_type, unit)
            WHERE w."deletedAt" IS NULL
              AND NOT EXISTS (
                  SELECT 1 FROM "service_fees" f
                  WHERE f."workspaceId" = w.id AND f.code = v.code AND f."deletedAt" IS NULL
              )`);
    }

    public async down(queryRunner: QueryRunner): Promise<void> {
        await queryRunner.query(`ALTER TABLE "service_fees" DROP CONSTRAINT "FK_cd20508ec04516ca9b52e9d3c37"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_service_fees_workspace_name_active"`);
        await queryRunner.query(`DROP INDEX "public"."IDX_service_fees_workspace_code_active"`);
        await queryRunner.query(`DROP TABLE "service_fees"`);
        await queryRunner.query(`DROP TYPE "public"."service_fees_chargetype_enum"`);
    }

}
