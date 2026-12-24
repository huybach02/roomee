import {
  Entity,
  PrimaryColumn,
  Column,
  ManyToOne,
  JoinColumn,
  type Relation,
} from "typeorm";
import { Mixin } from "ts-mixer";
import { AuditableTrait } from "../mixins/auditableTrait.js";
import { Conversation } from "./conversation.js";
import { User } from "./user.js";

/** Vị trí đã đọc và trạng thái ghim của từng người, gồm cả người thuê và người chỉ có quyền xem. */
@Entity({ name: "conversation_reads" })
export class ConversationRead extends Mixin(AuditableTrait) {
  @PrimaryColumn({ type: "uuid" })
  conversationId: string;

  @ManyToOne(() => Conversation, { onDelete: "CASCADE" })
  @JoinColumn({ name: "conversationId" })
  conversation: Relation<Conversation>;

  @PrimaryColumn({ type: "uuid" })
  userId: string;

  @ManyToOne(() => User, { onDelete: "CASCADE" })
  @JoinColumn({ name: "userId" })
  user: Relation<User>;

  /** Chỉ tăng, không giảm. */
  @Column({ type: "bigint", default: 0 })
  lastReadSeq: string;

  /** Khác null là `userId` đã ghim cuộc trò chuyện; chỉ người đó thấy. */
  @Column({ type: "timestamptz", nullable: true })
  pinnedAt: Date | null;
}
