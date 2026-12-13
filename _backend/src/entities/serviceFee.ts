import {
  Entity,
  PrimaryGeneratedColumn,
  Column,
  ManyToOne,
  JoinColumn,
  Index,
  type Relation,
} from "typeorm";
import { Mixin } from "ts-mixer";
import { ServiceFeeChargeType } from "../utils/constanst.js";
import { AuditableTrait } from "../mixins/auditableTrait.js";
import { SoftDeletableTrait } from "../mixins/softDeletableTrait.js";
import { Workspace } from "./workspace.js";

@Entity({ name: "service_fees" })
@Index("IDX_service_fees_workspace_name_active", ["workspaceId", "name"], {
  unique: true,
  where: '"deletedAt" IS NULL',
})
@Index("IDX_service_fees_workspace_code_active", ["workspaceId", "code"], {
  unique: true,
  where: '"deletedAt" IS NULL AND code IS NOT NULL',
})
export class ServiceFee extends Mixin(AuditableTrait, SoftDeletableTrait) {
  @PrimaryGeneratedColumn("uuid")
  id: string;

  @Column({ type: "uuid" })
  workspaceId: string;

  @ManyToOne(() => Workspace, { onDelete: "CASCADE" })
  @JoinColumn({ name: "workspaceId" })
  workspace: Relation<Workspace>;

  /** Chỉ phí hệ thống mới có code (định danh cố định để backfill idempotent). */
  @Column({ type: "varchar", length: 50, nullable: true })
  code: string | null;

  @Column({ type: "varchar", length: 100 })
  name: string;

  @Column({
    type: "enum",
    enum: ServiceFeeChargeType,
    default: ServiceFeeChargeType.PER_ROOM,
  })
  chargeType: ServiceFeeChargeType;

  @Column({ type: "varchar", length: 20, nullable: true })
  unit: string | null;

  @Column({ type: "integer", default: 0 })
  price: number;

  @Column({ type: "text", nullable: true })
  note: string | null;

  @Column({ type: "boolean", default: false })
  isSystem: boolean;

  @Column({ type: "boolean", default: true })
  isActive: boolean;
}
