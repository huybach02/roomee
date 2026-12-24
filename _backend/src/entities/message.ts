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
import {
  MessageSenderRole,
  MessageType,
  MessageVisibility,
} from "../utils/constanst.js";
import { AuditableTrait } from "../mixins/auditableTrait.js";
import { Conversation } from "./conversation.js";
import { User } from "./user.js";

/** Bản chụp thông tin công khai của tin đăng tại lúc gửi. */
export interface ListingCardPayload {
  listingId: string;
  title: string | null;
  rentPrice: number;
  coverImageUrl: string | null;
  area: number | null;
}

export interface SystemMessagePayload {
  event: "joined" | "added" | "left" | "removed" | "pinned" | "unpinned";
  targetUserId: string;
  /** Chỉ có khi ghim hoặc bỏ ghim, vì người thuê cũng làm được. */
  targetRole?: MessageSenderRole;
}

@Entity({ name: "messages" })
@Index("IDX_messages_conversation_pinned", ["conversationId"], {
  where: '"pinnedAt" IS NOT NULL',
})
@Index("IDX_messages_conversation_seq", ["conversationId", "seq"])
@Index("UQ_messages_conversation_client", ["conversationId", "clientId"], {
  unique: true,
  where: '"clientId" IS NOT NULL',
})
export class Message extends Mixin(AuditableTrait) {
  @PrimaryGeneratedColumn("uuid")
  id: string;

  /**
   * Thứ tự tin. Không dùng `createdAt` vì các tin trong cùng transaction có giờ trùng nhau.
   * bigint: driver trả về dạng chuỗi.
   */
  @Column({
    type: "bigint",
    unique: true,
    generated: "identity",
    generatedIdentity: "ALWAYS",
  })
  seq: string;

  @Column({ type: "uuid" })
  conversationId: string;

  @ManyToOne(() => Conversation, { onDelete: "CASCADE" })
  @JoinColumn({ name: "conversationId" })
  conversation: Relation<Conversation>;

  /** null với tin hệ thống. */
  @Column({ type: "uuid", nullable: true })
  senderId: string | null;

  @ManyToOne(() => User, { onDelete: "SET NULL" })
  @JoinColumn({ name: "senderId" })
  sender: Relation<User> | null;

  /** Vai trò tại lúc gửi, không đổi về sau. */
  @Column({ type: "enum", enum: MessageSenderRole })
  senderRole: MessageSenderRole;

  @Column({ type: "enum", enum: MessageType })
  type: MessageType;

  @Column({
    type: "enum",
    enum: MessageVisibility,
    default: MessageVisibility.ALL,
  })
  visibility: MessageVisibility;

  /** Chỉ có với tin văn bản và tin ảnh có kèm chữ. */
  @Column({ type: "text", nullable: true })
  content: string | null;

  /** Dữ liệu của thẻ tin đăng hoặc tin hệ thống. */
  @Column({ type: "jsonb", nullable: true })
  payload: ListingCardPayload | SystemMessagePayload | null;

  /** Mã do thiết bị gửi sinh ra, dùng để chống gửi trùng. */
  @Column({ type: "uuid", nullable: true })
  clientId: string | null;

  /** Khác null là đã thu hồi: nội dung, ảnh và phần trích đã bị xoá hẳn. */
  @Column({ type: "timestamptz", nullable: true })
  recalledAt: Date | null;

  @Column({ type: "timestamptz", nullable: true })
  pinnedAt: Date | null;

  /**
   * Tin được trả lời, trong cùng cuộc trò chuyện. Tin công khai chỉ trả lời tin công khai.
   * Với tin hệ thống ghim / bỏ ghim thì là tin được ghim.
   */
  @Column({ type: "uuid", nullable: true })
  replyToId: string | null;

  @ManyToOne(() => Message, { onDelete: "SET NULL" })
  @JoinColumn({ name: "replyToId" })
  replyTo: Relation<Message> | null;
}
