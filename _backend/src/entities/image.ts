import {
  Entity,
  PrimaryGeneratedColumn,
  Column,
  Index,
} from "typeorm";
import { Mixin } from "ts-mixer";
import { AuditableTrait } from "../mixins/auditableTrait.js";
import { SoftDeletableTrait } from "../mixins/softDeletableTrait.js";
import { ImageStatus } from "../utils/constanst.js";

@Entity({ name: "images" })
@Index("IDX_images_entity", ["entityType", "entityId"], {
  where: '"deletedAt" IS NULL',
})
@Index("IDX_images_path_active", ["path"], {
  unique: true,
  where: '"deletedAt" IS NULL',
})
@Index("IDX_images_status_created_at", ["status", "createdAt"], {
  where: '"deletedAt" IS NULL',
})
export class Image extends Mixin(AuditableTrait, SoftDeletableTrait) {
  @PrimaryGeneratedColumn("uuid")
  id: string;

  @Column({ type: "varchar", length: 50, nullable: true })
  entityType: string | null;

  @Column({ type: "uuid", nullable: true })
  entityId: string | null;

  @Column({ type: "varchar", length: 500 })
  path: string;

  @Column({ type: "varchar", length: 500 })
  publicId: string;

  @Column({ type: "integer", default: 0 })
  sortOrder: number;

  @Column({
    type: "enum",
    enum: ImageStatus,
    default: ImageStatus.TEMP,
  })
  status: ImageStatus;

  @Column({ type: "varchar", length: 100, nullable: true })
  mimeType: string | null;

  @Column({ type: "integer", nullable: true })
  size: number | null;
}
