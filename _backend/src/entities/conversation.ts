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

/** Cuộc trò chuyện giữa 1 người thuê và 1 workspace. */
@Entity({ name: "conversations" })
@Index("UQ_conversations_workspace_tenant", ["workspaceId", "tenantId"], {
  unique: true,
})
@Index("IDX_conversations_workspace_last", ["workspaceId", "lastMessageSeq"])
@Index("IDX_conversations_tenant_last", ["tenantId", "lastPublicMessageSeq"])
@Index("IDX_conversations_workspace_awaiting", ["workspaceId"], {
  where: '"awaitingReply" = true',
})
export class Conversation extends Mixin(AuditableTrait) {
  @PrimaryGeneratedColumn("uuid")
  id: string;

  @Column({ type: "uuid" })
  workspaceId: string;

  @ManyToOne(() => Workspace, { onDelete: "CASCADE" })
  @JoinColumn({ name: "workspaceId" })
  workspace: Relation<Workspace>;

  @Column({ type: "uuid" })
  tenantId: string;

  @ManyToOne(() => User, { onDelete: "CASCADE" })
  @JoinColumn({ name: "tenantId" })
  tenant: Relation<User>;

  /** Tin cuối phía khu trọ thấy, gồm cả tin nội bộ. */
  @Column({ type: "uuid", nullable: true })
  lastMessageId: string | null;

  /** bigint: driver trả về dạng chuỗi. */
  @Column({ type: "bigint", default: 0 })
  lastMessageSeq: string;

  /** Tin cuối người thuê thấy. */
  @Column({ type: "uuid", nullable: true })
  lastPublicMessageId: string | null;

  @Column({ type: "bigint", default: 0 })
  lastPublicMessageSeq: string;

  /** Tin cuối (không tính tin hệ thống) là của người thuê. */
  @Column({ type: "boolean", default: false })
  awaitingReply: boolean;
}
