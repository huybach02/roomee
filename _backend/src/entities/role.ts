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
import { AuditableTrait } from "../mixins/auditableTrait.js";
import { SoftDeletableTrait } from "../mixins/softDeletableTrait.js";
import type { RolePermissions } from "../utils/permission.js";
import { Workspace } from "./workspace.js";

@Entity({ name: "roles" })
@Index("IDX_roles_workspace_name_active", ["workspaceId", "name"], {
  unique: true,
  where: '"deletedAt" IS NULL',
})
export class Role extends Mixin(AuditableTrait, SoftDeletableTrait) {
  @PrimaryGeneratedColumn("uuid")
  id: string;

  @Index("IDX_roles_workspace_id")
  @Column({ type: "uuid" })
  workspaceId: string;

  @ManyToOne(() => Workspace, { onDelete: "CASCADE" })
  @JoinColumn({ name: "workspaceId" })
  workspace: Relation<Workspace>;

  @Column({ type: "varchar", length: 100 })
  name: string;

  @Column({ type: "text", nullable: true })
  description: string | null;

  @Column({ type: "jsonb", default: () => "'{}'" })
  permissions: RolePermissions;

  @Column({ type: "boolean", default: true })
  isActive: boolean;
}
