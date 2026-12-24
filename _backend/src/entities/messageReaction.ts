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
import { Message } from "./message.js";
import { User } from "./user.js";

/** Mỗi người có tối đa một reaction cho mỗi tin. */
@Entity({ name: "message_reactions" })
export class MessageReaction extends Mixin(AuditableTrait) {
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

  @Column({ type: "varchar", length: 16 })
  emoji: string;
}
