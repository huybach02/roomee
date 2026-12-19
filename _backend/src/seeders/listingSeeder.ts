import { DataSource } from "typeorm";
import { Image } from "../entities/image.js";
import { Listing } from "../entities/listing.js";
import { Room } from "../entities/room.js";
import {
  ImageEntityType,
  ImageStatus,
  LISTING_DESCRIPTION_MAX_LENGTH,
  LISTING_TITLE_MAX_LENGTH,
  ListingGenderPreference,
  ListingStatus,
  RoomStatus,
  WorkspaceType,
} from "../utils/constanst.js";
import type { ISeeder } from "./index.js";

const GENDER_PATTERN = [
  ListingGenderPreference.ANY,
  ListingGenderPreference.ANY,
  ListingGenderPreference.MALE,
  ListingGenderPreference.ANY,
  ListingGenderPreference.FEMALE,
];

const LEASE_PATTERN = [3, 6, 12];

const REAL_ROOM_PHOTOS = [
  "https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?auto=format&fit=crop&w=800&h=600&q=80",
  "https://images.unsplash.com/photo-1522708323590-d24dbb6b0267?auto=format&fit=crop&w=800&h=600&q=80",
  "https://images.unsplash.com/photo-1560448204-e02f11c3d0e2?auto=format&fit=crop&w=800&h=600&q=80",
  "https://images.unsplash.com/photo-1560185007-c5ca9d2c014d?auto=format&fit=crop&w=800&h=600&q=80",
  "https://images.unsplash.com/photo-1616594039964-ae9021a400a0?auto=format&fit=crop&w=800&h=600&q=80",
  "https://images.unsplash.com/photo-1616486338812-3dadae4b4ace?auto=format&fit=crop&w=800&h=600&q=80",
  "https://images.unsplash.com/photo-1502672260266-1c1ef2d93688?auto=format&fit=crop&w=800&h=600&q=80",
  "https://images.unsplash.com/photo-1493809842364-78817add7ffb?auto=format&fit=crop&w=800&h=600&q=80",
  "https://images.unsplash.com/photo-1554995207-c18c203602cb?auto=format&fit=crop&w=800&h=600&q=80",
  "https://images.unsplash.com/photo-1600585154340-be6161a56a0c?auto=format&fit=crop&w=800&h=600&q=80",
  "https://images.unsplash.com/photo-1600607687939-ce8a6c25118c?auto=format&fit=crop&w=800&h=600&q=80",
  "https://images.unsplash.com/photo-1598928506311-c55ded91a20c?auto=format&fit=crop&w=800&h=600&q=80",
];

/** Ngày (YYYY-MM-DD) cách hôm nay `offsetDays` ngày theo giờ Việt Nam. */
function dateOffsetInVietnam(offsetDays: number): string {
  const target = new Date(Date.now() + offsetDays * 24 * 60 * 60 * 1000);
  return new Intl.DateTimeFormat("en-CA", {
    timeZone: "Asia/Ho_Chi_Minh",
  }).format(target);
}

function roomTypeLabel(type: WorkspaceType): string {
  switch (type) {
    case WorkspaceType.APARTMENT_MINI_HOUSE:
      return "Căn hộ";
    case WorkspaceType.DORMITORY:
      return "Ký túc xá";
    case WorkspaceType.RENTED_ROOM:
    default:
      return "Phòng trọ";
  }
}

function buildStatus(index: number): ListingStatus {
  const mod = index % 10;
  if (mod === 8) return ListingStatus.DRAFT;
  if (mod === 9) return ListingStatus.HIDDEN;
  return ListingStatus.PUBLISHED;
}

function buildAvailableFrom(room: Room, index: number): string | null {
  if (room.status === RoomStatus.AVAILABLE) return null;
  if (room.status === RoomStatus.INACTIVE) return null;
  // Phòng đang thuê / bảo trì: 2/3 số tin có ngày trống tương lai (VISIBLE),
  // 1/3 có ngày trống đã qua (bị ẩn khỏi feed để test điều kiện VISIBLE).
  const isFuture = index % 3 !== 0;
  const offset = isFuture ? (index % 7) + 1 : -((index % 3) + 1);
  return dateOffsetInVietnam(offset);
}

export class ListingSeeder implements ISeeder {
  public readonly name = "ListingSeeder";

  public async run(dataSource: DataSource): Promise<void> {
    const listingRepository = dataSource.getRepository(Listing);
    const roomRepository = dataSource.getRepository(Room);
    const imageRepository = dataSource.getRepository(Image);

    const rooms = await roomRepository
      .createQueryBuilder("room")
      .innerJoinAndSelect("room.workspace", "workspace")
      .innerJoinAndSelect("workspace.ward", "ward")
      .where("room.deletedAt IS NULL")
      .andWhere("workspace.deletedAt IS NULL")
      .orderBy("workspace.code", "ASC")
      .addOrderBy("room.code", "ASC")
      .getMany();

    if (rooms.length === 0) {
      console.error(
        `[ListingSeeder] ❌ Không tìm thấy phòng nào. Vui lòng chạy UserSeeder, WorkspaceSeeder và RoomSeeder trước!`,
      );
      return;
    }

    console.log(
      `[ListingSeeder] 🗑️ Đang dọn dẹp tin đăng và ảnh tin đăng cũ...`,
    );
    await imageRepository
      .createQueryBuilder()
      .delete()
      .from(Image)
      .where("entityType = :entityType", {
        entityType: ImageEntityType.LISTING,
      })
      .execute();
    await listingRepository.createQueryBuilder().delete().from(Listing).execute();

    const now = Date.now();
    const listings: Listing[] = [];
    const metas: {
      room: Room;
      status: ListingStatus;
    }[] = [];

    for (let index = 0; index < rooms.length; index++) {
      const room = rooms[index];
      const workspace = room.workspace;
      const status = buildStatus(index);
      const areaText = room.area ? `${room.area}m²` : "";
      const typeLabel = roomTypeLabel(workspace.type);
      const wardName = workspace.ward.fullName;

      const titleTemplates = [
        `${typeLabel} ${areaText} gần ${wardName}`,
        `${typeLabel} ${areaText} - ${workspace.name}`,
        `${typeLabel} ban công thoáng mát - ${wardName}`,
        `${typeLabel} full nội thất - ${workspace.name}`,
      ];
      const title = titleTemplates[index % titleTemplates.length]
        .replace(/\s+/g, " ")
        .trim()
        .slice(0, LISTING_TITLE_MAX_LENGTH);

      const description = [
        room.description,
        workspace.description,
        `Địa chỉ: ${workspace.address}, ${wardName}.`,
      ]
        .filter((part): part is string => Boolean(part && part.trim()))
        .join(" ")
        .slice(0, LISTING_DESCRIPTION_MAX_LENGTH);

      const pushedAt =
        status === ListingStatus.DRAFT
          ? null
          : new Date(now - index * 37 * 60 * 1000);

      const listing = listingRepository.create({
        workspaceId: workspace.id,
        roomId: room.id,
        title,
        description,
        rentPrice: room.rentPrice,
        deposit: room.deposit,
        availableFrom: buildAvailableFrom(room, index),
        minLeaseMonths: LEASE_PATTERN[index % LEASE_PATTERN.length],
        genderPreference: GENDER_PATTERN[index % GENDER_PATTERN.length],
        status,
        publishedAt: pushedAt,
        pushedAt,
        createdBy: workspace.userId,
        updatedBy: workspace.userId,
      });

      listings.push(listing);
      metas.push({ room, status });
    }

    const batchSize = 100;
    const savedListings: Listing[] = [];
    for (let index = 0; index < listings.length; index += batchSize) {
      const saved = await listingRepository.save(
        listings.slice(index, index + batchSize),
      );
      savedListings.push(...saved);
    }

    const images: Image[] = [];
    for (let index = 0; index < savedListings.length; index++) {
      const listing = savedListings[index];
      const { room, status } = metas[index];
      if (status === ListingStatus.DRAFT) continue;

      const workspace = room.workspace;
      const imageCount = 2 + (index % 2);
      for (let imageIndex = 0; imageIndex < imageCount; imageIndex++) {
        const photo =
          REAL_ROOM_PHOTOS[
            (index * 2 + imageIndex) % REAL_ROOM_PHOTOS.length
          ];
        images.push(
          imageRepository.create({
            entityType: ImageEntityType.LISTING,
            entityId: listing.id,
            path: `${photo}&roomee=${workspace.code}-${room.code}-${imageIndex}`,
            publicId: `seed/listing/${workspace.code}/${room.code}/${imageIndex}`,
            sortOrder: imageIndex,
            status: ImageStatus.ACTIVE,
            mimeType: "image/jpeg",
            size: null,
            createdBy: workspace.userId,
            updatedBy: workspace.userId,
          }),
        );
      }
    }

    for (let index = 0; index < images.length; index += batchSize) {
      await imageRepository.save(images.slice(index, index + batchSize));
    }

    const publishedCount = metas.filter(
      (meta) => meta.status === ListingStatus.PUBLISHED,
    ).length;
    const hiddenCount = metas.filter(
      (meta) => meta.status === ListingStatus.HIDDEN,
    ).length;
    const draftCount = metas.filter(
      (meta) => meta.status === ListingStatus.DRAFT,
    ).length;

    console.log(
      `[ListingSeeder] 🎉 Đã khởi tạo ${savedListings.length} tin đăng (${publishedCount} published, ${hiddenCount} hidden, ${draftCount} draft) kèm ${images.length} ảnh mẫu!`,
    );
  }
}
