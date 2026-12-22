import {
  Entity,
  PrimaryColumn,
  Column,
  ManyToOne,
  JoinColumn,
  Index,
  type Relation,
} from "typeorm";
import { Mixin } from "ts-mixer";
import { AuditableTrait } from "../mixins/auditableTrait.js";
import { Message } from "./message.js";
import { User } from "./user.js";

/** Người được nhắc trong tin. `conversationId`, `seq` chép từ tin để đếm không cần join. */
@Entity({ name: "message_mentions" })
@Index("IDX_message_mentions_user_conversation_seq", [
  "userId",
  "conversationId",
  "seq",
])
export class MessageMention extends Mixin(AuditableTrait) {
  @PrimaryColumn({ type: "uuid" })
  messageId: string;

  @ManyToOne(() => Message, { onDelete: "CASCADE" })
  @JoinColumn({ name: "messageId" })
  message: Relation<Message>;

  @PrimaryColumn({ type: "uuid" })
  userId: string;

  @ManyToOne(() => User, { onDelete: "CASCADE" })
  @JoinColumn({ name: "userId" })
  user: Relation<User>;

  @Column({ type: "uuid" })
  conversationId: string;

  @Column({ type: "bigint" })
  seq: string;
}
