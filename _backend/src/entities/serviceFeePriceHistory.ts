import {
  Entity,
  PrimaryGeneratedColumn,
  Column,
  ManyToOne,
  JoinColumn,
  Index,
  CreateDateColumn,
  type Relation,
} from "typeorm";
import { ServiceFeeChargeType } from "../utils/constanst.js";
import { ServiceFee } from "./serviceFee.js";
import { User } from "./user.js";

@Entity({ name: "service_fee_price_histories" })
@Index("IDX_service_fee_price_histories_fee_created", [
  "serviceFeeId",
  "createdAt",
])
export class ServiceFeePriceHistory {
  @PrimaryGeneratedColumn("uuid")
  id: string;

  @Column({ type: "uuid" })
  serviceFeeId: string;

  @ManyToOne(() => ServiceFee, { onDelete: "CASCADE" })
  @JoinColumn({ name: "serviceFeeId" })
  serviceFee: Relation<ServiceFee>;

  @Column({ type: "integer" })
  priceBefore: number;

  @Column({ type: "integer" })
  priceAfter: number;

  @Column({ type: "varchar", length: 20, nullable: true })
  unitBefore: string | null;

  @Column({ type: "varchar", length: 20, nullable: true })
  unitAfter: string | null;

  @Column({ type: "enum", enum: ServiceFeeChargeType })
  chargeTypeBefore: ServiceFeeChargeType;

  @Column({ type: "enum", enum: ServiceFeeChargeType })
  chargeTypeAfter: ServiceFeeChargeType;

  @Column({ type: "uuid", nullable: true })
  changedBy: string | null;

  @ManyToOne(() => User, { onDelete: "SET NULL" })
  @JoinColumn({ name: "changedBy" })
  changedByUser: Relation<User> | null;

  @CreateDateColumn({ type: "timestamp with time zone" })
  createdAt: Date;
}
