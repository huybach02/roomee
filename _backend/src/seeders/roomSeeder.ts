import { DataSource } from "typeorm";
import { Room } from "../entities/room.js";
import { Workspace } from "../entities/workspace.js";
import { RoomStatus, WorkspaceType } from "../utils/constanst.js";
import type { ISeeder } from "./index.js";

const STATUS_PATTERN = [
  RoomStatus.OCCUPIED,
  RoomStatus.AVAILABLE,
  RoomStatus.OCCUPIED,
  RoomStatus.MAINTENANCE,
  RoomStatus.AVAILABLE,
  RoomStatus.OCCUPIED,
  RoomStatus.INACTIVE,
];

export class RoomSeeder implements ISeeder {
  public readonly name = "RoomSeeder";

  public async run(dataSource: DataSource): Promise<void> {
    const roomRepository = dataSource.getRepository(Room);
    const workspaceRepository = dataSource.getRepository(Workspace);

    const workspaces = await workspaceRepository
      .createQueryBuilder("workspace")
      .orderBy("workspace.userId", "ASC")
      .addOrderBy("workspace.code", "ASC")
      .getMany();

    if (workspaces.length === 0) {
      console.error(
        `[RoomSeeder] ❌ Không tìm thấy khu trọ nào. Vui lòng chạy UserSeeder và WorkspaceSeeder trước!`,
      );
      return;
    }

    console.log(
      `[RoomSeeder] 🗑️ Đang dọn dẹp toàn bộ phòng cũ của ${workspaces.length} khu trọ...`,
    );
    await roomRepository
      .createQueryBuilder()
      .delete()
      .from(Room)
      .execute();

    const rooms: Room[] = [];
    const roomCountByWorkspace = new Map<string, number>();

    for (const workspace of workspaces) {
      const roomCount = Math.min(
        Math.max(workspace.numberOfRooms || 0, 4),
        40,
      );
      roomCountByWorkspace.set(workspace.id, roomCount);

      for (let index = 0; index < roomCount; index++) {
        const floor = Math.floor(index / 10) + 1;
        const roomNumber = (index % 10) + 1;
        const code = `P-${floor}${String(roomNumber).padStart(2, "0")}`;

        const room = new Room();
        room.workspaceId = workspace.id;
        room.code = code;
        room.name = this.buildRoomName(workspace.type, code, index);
        room.floor = floor;
        room.area = this.buildArea(workspace.type, index);
        room.rentPrice = this.buildRentPrice(workspace.type, floor, index);
        room.deposit = room.rentPrice;
        room.maxOccupants =
          workspace.type === WorkspaceType.DORMITORY ? 1 : 2;
        room.status = STATUS_PATTERN[index % STATUS_PATTERN.length];
        room.description = this.buildDescription(
          workspace.type,
          room.status,
        );

        rooms.push(room);
      }
    }

    const batchSize = 100;
    for (let index = 0; index < rooms.length; index += batchSize) {
      await roomRepository.save(rooms.slice(index, index + batchSize));
    }

    for (const workspace of workspaces) {
      workspace.numberOfRooms =
        roomCountByWorkspace.get(workspace.id) ?? 0;
    }
    await workspaceRepository.save(workspaces);

    const landlordCount = new Set(
      workspaces.map((workspace) => workspace.userId),
    ).size;

    console.log(
      `[RoomSeeder] 🎉 Đã khởi tạo ${rooms.length} phòng cho ${workspaces.length} khu trọ của ${landlordCount} chủ trọ!`,
    );
  }

  private buildRoomName(
    type: WorkspaceType,
    code: string,
    index: number,
  ): string {
    const suffixes = ["Standard", "Deluxe", "Studio", "Ban công"];
    const prefix = getRoomNamePrefix(type);

    return `${prefix} ${code} - ${suffixes[index % suffixes.length]}`;
  }

  private buildArea(type: WorkspaceType, index: number): number {
    switch (type) {
      case WorkspaceType.APARTMENT_MINI_HOUSE:
        return 28 + (index % 5) * 3;
      case WorkspaceType.DORMITORY:
        return 12 + (index % 4) * 2;
      case WorkspaceType.RENTED_ROOM:
      default:
        return 18 + (index % 5) * 2;
    }
  }

  private buildRentPrice(
    type: WorkspaceType,
    floor: number,
    index: number,
  ): number {
    switch (type) {
      case WorkspaceType.APARTMENT_MINI_HOUSE:
        return 4_500_000 + floor * 200_000 + (index % 4) * 100_000;
      case WorkspaceType.DORMITORY:
        return 1_500_000 + floor * 50_000 + (index % 4) * 50_000;
      case WorkspaceType.RENTED_ROOM:
      default:
        return 2_500_000 + floor * 100_000 + (index % 4) * 50_000;
    }
  }

  private buildDescription(
    type: WorkspaceType,
    status: RoomStatus,
  ): string {
    const statusText = getStatusDescription(status);
    const typeText = getRoomNamePrefix(type).toLowerCase();

    return `${typeText} ${statusText}`;
  }
}

function getRoomNamePrefix(type: WorkspaceType): string {
  switch (type) {
    case WorkspaceType.APARTMENT_MINI_HOUSE:
      return "Căn hộ";
    case WorkspaceType.DORMITORY:
      return "Sleepbox";
    case WorkspaceType.RENTED_ROOM:
    default:
      return "Phòng trọ";
  }
}

function getStatusDescription(status: RoomStatus): string {
  switch (status) {
    case RoomStatus.OCCUPIED:
      return "đang có người thuê, hợp đồng còn hiệu lực.";
    case RoomStatus.MAINTENANCE:
      return "đang sửa chữa, chưa cho thuê.";
    case RoomStatus.INACTIVE:
      return "tạm ngưng sử dụng.";
    case RoomStatus.AVAILABLE:
    default:
      return "đang trống, sẵn sàng cho thuê.";
  }
}
