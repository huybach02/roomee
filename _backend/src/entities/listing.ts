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
  LISTING_TITLE_MAX_LENGTH,
  ListingGenderPreference,
  ListingStatus,
} from "../utils/constanst.js";
import { AuditableTrait } from "../mixins/auditableTrait.js";
import { SoftDeletableTrait } from "../mixins/softDeletableTrait.js";
import { Room } from "./room.js";
import { Workspace } from "./workspace.js";

@Entity({ name: "listings" })
@Index("UQ_listings_room_active", ["roomId"], {
  unique: true,
  where: '"deletedAt" IS NULL',
})
@Index("IDX_listings_workspace_status_active", ["workspaceId", "status"], {
  where: '"deletedAt" IS NULL',
})
@Index("IDX_listings_status_pushed_active", ["status", "pushedAt"], {
  where: '"deletedAt" IS NULL',
})
export class Listing extends Mixin(AuditableTrait, SoftDeletableTrait) {
  @PrimaryGeneratedColumn("uuid")
  id: string;

  @Column({ type: "uuid" })
  workspaceId: string;

  @ManyToOne(() => Workspace, { onDelete: "CASCADE" })
  @JoinColumn({ name: "workspaceId" })
  workspace: Relation<Workspace>;

  @Column({ type: "uuid" })
  roomId: string;

  @ManyToOne(() => Room, { onDelete: "CASCADE" })
  @JoinColumn({ name: "roomId" })
  room: Relation<Room>;

  /** Tin nháp được để trống. */
  @Column({ type: "varchar", length: LISTING_TITLE_MAX_LENGTH, nullable: true })
  title: string | null;

  /** Tin nháp được để trống. */
  @Column({ type: "text", nullable: true })
  description: string | null;

  @Column({ type: "integer", default: 0 })
  rentPrice: number;

  @Column({ type: "integer", default: 0 })
  deposit: number;

  /** Ngày có thể dọn vào (YYYY-MM-DD). */
  @Column({ type: "date", nullable: true })
  availableFrom: string | null;

  @Column({ type: "integer", nullable: true })
  minLeaseMonths: number | null;

  @Column({
    type: "enum",
    enum: ListingGenderPreference,
    default: ListingGenderPreference.ANY,
  })
  genderPreference: ListingGenderPreference;

  @Column({
    type: "enum",
    enum: ListingStatus,
    default: ListingStatus.DRAFT,
  })
  status: ListingStatus;

  /** Lần đăng đầu tiên, không đổi về sau. */
  @Column({ type: "timestamp with time zone", nullable: true })
  publishedAt: Date | null;

  /** Lần lên đầu gần nhất (đăng lần đầu / đẩy tin), dùng để sắp xếp. */
  @Column({ type: "timestamp with time zone", nullable: true })
  pushedAt: Date | null;
}
