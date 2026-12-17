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
import { User } from "./user.js";
import { Workspace } from "./workspace.js";

export type NotificationParams = Record<string, string | number>;

@Entity({ name: "notifications" })
@Index("UQ_notifications_event_user", ["eventId", "userId"], { unique: true })
@Index("IDX_notifications_user_created", ["userId", "createdAt"])
@Index("IDX_notifications_user_unread", ["userId"], {
  where: '"readAt" IS NULL',
})
@Index("IDX_notifications_created", ["createdAt"])
export class Notification extends Mixin(AuditableTrait) {
  @PrimaryGeneratedColumn("uuid")
  id: string;

  @Column({ type: "uuid" })
  eventId: string;

  @Column({ type: "uuid" })
  userId: string;

  @ManyToOne(() => User, { onDelete: "CASCADE" })
  @JoinColumn({ name: "userId" })
  user: Relation<User>;

  @Column({ type: "varchar", length: 64 })
  type: string;

  @Column({ type: "uuid", nullable: true })
  workspaceId: string | null;

  @ManyToOne(() => Workspace, { onDelete: "CASCADE" })
  @JoinColumn({ name: "workspaceId" })
  workspace: Relation<Workspace> | null;

  @Column({ type: "varchar", length: 64, nullable: true })
  entityId: string | null;

  @Column({ type: "jsonb", default: () => "'{}'" })
  params: NotificationParams;

  @Column({ type: "timestamp with time zone", nullable: true })
  readAt: Date | null;
}
