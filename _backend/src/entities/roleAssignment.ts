import {
  Entity,
  PrimaryGeneratedColumn,
  Column,
  ManyToOne,
  JoinColumn,
  Index,
  Check,
  type Relation,
} from "typeorm";
import { Mixin } from "ts-mixer";
import { AuditableTrait } from "../mixins/auditableTrait.js";
import { SoftDeletableTrait } from "../mixins/softDeletableTrait.js";
import type { AssignmentPermissions } from "../utils/permission.js";
import { User } from "./user.js";
import { Role } from "./role.js";

@Entity({ name: "role_assignments" })
@Index("IDX_role_assignments_user_primary_active", ["userId"], {
  unique: true,
  where: '"isPrimary" = true AND "deletedAt" IS NULL',
})
@Index("IDX_role_assignments_user_role_active", ["userId", "roleId"], {
  unique: true,
  where: '"deletedAt" IS NULL',
})
@Check(
  "CHK_role_assignments_expires_by_type",
  '("isPrimary" = true AND "expiresAt" IS NULL) OR ("isPrimary" = false AND "expiresAt" IS NOT NULL)',
)
export class RoleAssignment extends Mixin(AuditableTrait, SoftDeletableTrait) {
  @PrimaryGeneratedColumn("uuid")
  id: string;

  @Index("IDX_role_assignments_user_id")
  @Column({ type: "uuid" })
  userId: string;

  @ManyToOne(() => User, { onDelete: "CASCADE" })
  @JoinColumn({ name: "userId" })
  user: Relation<User>;

  @Index("IDX_role_assignments_role_id")
  @Column({ type: "uuid" })
  roleId: string;

  @ManyToOne(() => Role, { onDelete: "CASCADE" })
  @JoinColumn({ name: "roleId" })
  role: Relation<Role>;

  @Column({ type: "boolean", default: false })
  isPrimary: boolean;

  @Column({ type: "jsonb", default: () => "'{}'" })
  permissions: AssignmentPermissions;

  @Column({ type: "timestamp with time zone", default: () => "now()" })
  startsAt: Date;

  @Column({ type: "timestamp with time zone", nullable: true })
  expiresAt: Date | null;

  @Column({ type: "text", nullable: true })
  note: string | null;
}
