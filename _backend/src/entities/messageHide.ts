import {
  Entity,
  PrimaryColumn,
  ManyToOne,
  JoinColumn,
  type Relation,
} from "typeorm";
import { Mixin } from "ts-mixer";
import { AuditableTrait } from "../mixins/auditableTrait.js";
import { Message } from "./message.js";
import { User } from "./user.js";

/** Tin mà `userId` đã xoá ở phía mình; những người khác vẫn thấy. */
@Entity({ name: "message_hides" })
export class MessageHide extends Mixin(AuditableTrait) {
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
}
