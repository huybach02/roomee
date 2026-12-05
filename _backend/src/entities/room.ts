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
import { RoomStatus } from "../utils/constanst.js";
import { AuditableTrait } from "../mixins/auditableTrait.js";
import { SoftDeletableTrait } from "../mixins/softDeletableTrait.js";
import { Workspace } from "./workspace.js";

@Entity({ name: "rooms" })
@Index("IDX_rooms_workspace_code_active", ["workspaceId", "code"], {
  unique: true,
  where: '"deletedAt" IS NULL',
})
@Index("IDX_rooms_workspace_status_active", ["workspaceId", "status"], {
  where: '"deletedAt" IS NULL',
})
export class Room extends Mixin(AuditableTrait, SoftDeletableTrait) {
  @PrimaryGeneratedColumn("uuid")
  id: string;

  @Column({ type: "uuid" })
  workspaceId: string;

  @ManyToOne(() => Workspace, (workspace) => workspace.rooms, {
    onDelete: "CASCADE",
  })
  @JoinColumn({ name: "workspaceId" })
  workspace: Relation<Workspace>;

  @Column({ type: "varchar", length: 20 })
  code: string;

  @Column({ type: "varchar", length: 100, nullable: true })
  name: string | null;

  @Column({ type: "integer", nullable: true })
  floor: number | null;

  @Column({ type: "double precision", nullable: true })
  area: number | null;

  @Column({ type: "integer", default: 0 })
  rentPrice: number;

  @Column({ type: "integer", default: 0 })
  deposit: number;

  @Column({ type: "integer", default: 1 })
  maxOccupants: number;

  @Column({
    type: "enum",
    enum: RoomStatus,
    default: RoomStatus.AVAILABLE,
  })
  status: RoomStatus;

  @Column({ type: "text", nullable: true })
  description: string | null;
}
