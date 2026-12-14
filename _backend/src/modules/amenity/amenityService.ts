import { injectable } from "tsyringe";
import { Amenity } from "../../entities/amenity.js";
import { AmenityRepository } from "../../repositories/amenityRepository.js";
import { AmenityCategory } from "../../utils/constanst.js";

export interface AmenityDto {
  id: string;
  code: string;
  name: string;
  nameEn: string | null;
  icon: string | null;
  category: AmenityCategory;
  sortOrder: number;
}

@injectable()
export class AmenityService {
  constructor(private amenityRepository: AmenityRepository) {}

  public toDto(amenity: Amenity): AmenityDto {
    return {
      id: amenity.id,
      code: amenity.code,
      name: amenity.name,
      nameEn: amenity.nameEn,
      icon: amenity.icon,
      category: amenity.category,
      sortOrder: amenity.sortOrder,
    };
  }

  public async getAmenities(): Promise<AmenityDto[]> {
    const amenities = await this.amenityRepository.findActive();
    return amenities.map((amenity) => this.toDto(amenity));
  }
}
