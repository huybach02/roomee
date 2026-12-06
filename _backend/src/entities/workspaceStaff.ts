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
import { StaffEmploymentStatus } from "../utils/constanst.js";
import { AuditableTrait } from "../mixins/auditableTrait.js";
import { SoftDeletableTrait } from "../mixins/softDeletableTrait.js";
import { Workspace } from "./workspace.js";
import { User } from "./user.js";

@Entity({ name: "workspace_staffs" })
@Index(
  "IDX_workspace_staffs_workspace_user_active",
  ["workspaceId", "userId"],
  {
    unique: true,
    where: '"deletedAt" IS NULL',
  },
)
@Index(
  "IDX_workspace_staffs_workspace_staff_code_active",
  ["workspaceId", "staffCode"],
  {
    unique: true,
    where: '"deletedAt" IS NULL',
  },
)
export class WorkspaceStaff extends Mixin(
  AuditableTrait,
  SoftDeletableTrait,
) {
  @PrimaryGeneratedColumn("uuid")
  id: string;

  @Index("IDX_workspace_staffs_workspace_id")
  @Column({ type: "uuid" })
  workspaceId: string;

  @ManyToOne(() => Workspace, { onDelete: "CASCADE" })
  @JoinColumn({ name: "workspaceId" })
  workspace: Relation<Workspace>;

  @Index("IDX_workspace_staffs_user_id")
  @Column({ type: "uuid" })
  userId: string;

  @ManyToOne(() => User, { onDelete: "CASCADE" })
  @JoinColumn({ name: "userId" })
  user: Relation<User>;

  @Column({ type: "varchar", length: 20 })
  staffCode: string;

  @Column({ type: "date" })
  joinedAt: string;

  @Column({
    type: "enum",
    enum: StaffEmploymentStatus,
    default: StaffEmploymentStatus.ACTIVE,
  })
  employeeStatus: StaffEmploymentStatus;

  @Column({ type: "text", nullable: true })
  notes: string | null;
}
