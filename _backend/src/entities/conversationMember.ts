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
import { ConversationJoinedVia } from "../utils/constanst.js";
import { AuditableTrait } from "../mixins/auditableTrait.js";
import { Conversation } from "./conversation.js";
import { User } from "./user.js";

/** Người phía khu trọ tham gia trả lời. Còn quyền trả lời hay không thì kiểm tra lúc đọc. */
@Entity({ name: "conversation_members" })
@Index("UQ_conversation_members_conversation_user", ["conversationId", "userId"], {
  unique: true,
})
@Index("IDX_conversation_members_user", ["userId"])
export class ConversationMember extends Mixin(AuditableTrait) {
  @PrimaryGeneratedColumn("uuid")
  id: string;

  @Column({ type: "uuid" })
  conversationId: string;

  @ManyToOne(() => Conversation, { onDelete: "CASCADE" })
  @JoinColumn({ name: "conversationId" })
  conversation: Relation<Conversation>;

  @Column({ type: "uuid" })
  userId: string;

  @ManyToOne(() => User, { onDelete: "CASCADE" })
  @JoinColumn({ name: "userId" })
  user: Relation<User>;

  @Column({ type: "enum", enum: ConversationJoinedVia })
  joinedVia: ConversationJoinedVia;
}
