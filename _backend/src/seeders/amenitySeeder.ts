import { DataSource } from "typeorm";
import { Amenity } from "../entities/amenity.js";
import { DEFAULT_AMENITIES } from "../utils/constanst.js";
import type { ISeeder } from "./index.js";

/**
 * Seed 30 tiện nghi có sẵn (idempotent theo `code`): chạy lại chỉ cập nhật nội dung,
 * không nhân đôi và không bật lại các tiện nghi đã bị ẩn thủ công.
 */
export class AmenitySeeder implements ISeeder {
  public readonly name = "AmenitySeeder";

  public async run(dataSource: DataSource): Promise<void> {
    const repository = dataSource.getRepository(Amenity);
    const existing = await repository.find();
    const byCode = new Map(existing.map((amenity) => [amenity.code, amenity]));

    const amenities = DEFAULT_AMENITIES.map((item) => {
      const amenity =
        byCode.get(item.code) ??
        repository.create({ code: item.code, isActive: true });

      amenity.name = item.name;
      amenity.nameEn = item.nameEn;
      amenity.icon = item.icon;
      amenity.category = item.category;
      amenity.sortOrder = item.sortOrder;

      return amenity;
    });

    await repository.save(amenities);
    console.log(
      `[AmenitySeeder] ✅ Đã seed ${amenities.length} tiện nghi có sẵn.`,
    );
  }
}
