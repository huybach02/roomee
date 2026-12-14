import { Entity, PrimaryGeneratedColumn, Column, Index } from "typeorm";
import { Mixin } from "ts-mixer";
import { AmenityCategory } from "../utils/constanst.js";
import { AuditableTrait } from "../mixins/auditableTrait.js";

@Entity({ name: "amenities" })
@Index("UQ_amenities_code", ["code"], { unique: true })
@Index("IDX_amenities_active_sort", ["isActive", "sortOrder"])
export class Amenity extends Mixin(AuditableTrait) {
  @PrimaryGeneratedColumn("uuid")
  id: string;

  @Column({ type: "varchar", length: 50 })
  code: string;

  @Column({ type: "varchar", length: 100 })
  name: string;

  @Column({ type: "varchar", length: 100, nullable: true })
  nameEn: string | null;

  @Column({ type: "varchar", length: 50, nullable: true })
  icon: string | null;

  @Column({
    type: "enum",
    enum: AmenityCategory,
    default: AmenityCategory.IN_ROOM,
  })
  category: AmenityCategory;

  @Column({ type: "integer", default: 0 })
  sortOrder: number;

  @Column({ type: "boolean", default: true })
  isActive: boolean;
}
