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
import { AuditableTrait } from "../mixins/auditableTrait.js";
import { Amenity } from "./amenity.js";
import { Room } from "./room.js";

@Entity({ name: "room_amenities" })
@Check(
  "CHK_room_amenities_source",
  '("amenityId" IS NOT NULL) <> ("customName" IS NOT NULL)',
)
@Index("UQ_room_amenities_room_amenity", ["roomId", "amenityId"], {
  unique: true,
  where: '"amenityId" IS NOT NULL',
})
@Index("IDX_room_amenities_amenity", ["amenityId"])
export class RoomAmenity extends Mixin(AuditableTrait) {
  @PrimaryGeneratedColumn("uuid")
  id: string;

  @Column({ type: "uuid" })
  roomId: string;

  @ManyToOne(() => Room, { onDelete: "CASCADE" })
  @JoinColumn({ name: "roomId" })
  room: Relation<Room>;

  @Column({ type: "uuid", nullable: true })
  amenityId: string | null;

  @ManyToOne(() => Amenity, { onDelete: "RESTRICT", nullable: true })
  @JoinColumn({ name: "amenityId" })
  amenity: Relation<Amenity> | null;

  @Column({ type: "varchar", length: 100, nullable: true })
  customName: string | null;

  @Column({ type: "integer", default: 0 })
  sortOrder: number;
}
