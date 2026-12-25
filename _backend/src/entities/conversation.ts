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
import { ConversationType } from "../utils/constanst.js";
import { AuditableTrait } from "../mixins/auditableTrait.js";
import { User } from "./user.js";
import { Workspace } from "./workspace.js";

/** Cuộc trò chuyện trong 1 workspace: với 1 người thuê, nhóm chung nội bộ, hoặc 1-1 nội bộ. */
@Entity({ name: "conversations" })
@Index("UQ_conversations_workspace_tenant", ["workspaceId", "tenantId"], {
  unique: true,
})
@Index("IDX_conversations_workspace_last", ["workspaceId", "lastMessageSeq"])
@Index("IDX_conversations_tenant_last", ["tenantId", "lastPublicMessageSeq"])
@Index("IDX_conversations_workspace_awaiting", ["workspaceId"], {
  where: '"awaitingReply" = true',
})
@Index("UQ_conversations_internal_group", ["workspaceId"], {
  unique: true,
  where: `"type" = 'internal_group'`,
})
@Index(
  "UQ_conversations_internal_direct",
  ["workspaceId", "directUserLowId", "directUserHighId"],
  { unique: true, where: `"type" = 'internal_direct'` },
)
@Check(
  "CHK_conversations_type",
  `("type" = 'tenant' AND "tenantId" IS NOT NULL AND "directUserLowId" IS NULL AND "directUserHighId" IS NULL)
  OR ("type" = 'internal_group' AND "tenantId" IS NULL AND "directUserLowId" IS NULL AND "directUserHighId" IS NULL)
  OR ("type" = 'internal_direct' AND "tenantId" IS NULL AND "directUserLowId" IS NOT NULL AND "directUserHighId" IS NOT NULL AND "directUserLowId" < "directUserHighId")`,
)
export class Conversation extends Mixin(AuditableTrait) {
  @PrimaryGeneratedColumn("uuid")
  id: string;

  @Column({
    type: "enum",
    enum: ConversationType,
    default: ConversationType.TENANT,
  })
  type: ConversationType;

  @Column({ type: "uuid" })
  workspaceId: string;

  @ManyToOne(() => Workspace, { onDelete: "CASCADE" })
  @JoinColumn({ name: "workspaceId" })
  workspace: Relation<Workspace>;

  /** Chỉ có với cuộc trò chuyện của người thuê. */
  @Column({ type: "uuid", nullable: true })
  tenantId: string | null;

  @ManyToOne(() => User, { onDelete: "CASCADE" })
  @JoinColumn({ name: "tenantId" })
  tenant: Relation<User> | null;

  /** Hai người của cuộc trò chuyện 1-1, id nhỏ hơn ở cột này để mỗi cặp chỉ có 1 dòng. */
  @Column({ type: "uuid", nullable: true })
  directUserLowId: string | null;

  @ManyToOne(() => User, { onDelete: "CASCADE" })
  @JoinColumn({ name: "directUserLowId" })
  directUserLow: Relation<User> | null;

  @Column({ type: "uuid", nullable: true })
  directUserHighId: string | null;

  @ManyToOne(() => User, { onDelete: "CASCADE" })
  @JoinColumn({ name: "directUserHighId" })
  directUserHigh: Relation<User> | null;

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
