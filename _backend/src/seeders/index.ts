import { DataSource } from "typeorm";
import { DataUnitsSeeder } from "./dataUnitsSeeder.js";
import { AmenitySeeder } from "./amenitySeeder.js";
import { UserSeeder } from "./userSeeder.js";
import { WorkspaceSeeder } from "./workspaceSeeder.js";
import { RoomSeeder } from "./roomSeeder.js";
import { StaffSeeder } from "./staffSeeder.js";
import { RolePermissionSeeder } from "./rolePermissionSeeder.js";

export interface ISeeder {
  readonly name: string;
  run(dataSource: DataSource): Promise<void>;
}

export const seeders: ISeeder[] = [
  new DataUnitsSeeder(),
  new AmenitySeeder(),
  new UserSeeder(),
  new WorkspaceSeeder(),
  new RoomSeeder(),
  new StaffSeeder(),
  new RolePermissionSeeder(),
];

export {
  DataUnitsSeeder,
  AmenitySeeder,
  UserSeeder,
  WorkspaceSeeder,
  RoomSeeder,
  StaffSeeder,
  RolePermissionSeeder,
};
