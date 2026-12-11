import { injectable } from "tsyringe";
import { Province } from "../../entities/province.js";
import { Ward } from "../../entities/ward.js";
import { ProvinceRepository } from "../../repositories/provinceRepository.js";
import { WardRepository } from "../../repositories/wardRepository.js";
import { PERMISSION_CATALOG } from "../../config/permissionCatalog.js";
import { t } from "../../utils/i18n.js";

export interface PermissionCatalogItem {
  module: string;
  label: string;
  actions: { key: string; label: string }[];
}

@injectable()
export class GeneralService {
  constructor(
    private provinceRepository: ProvinceRepository,
    private wardRepository: WardRepository,
  ) {}

  public async getProvinces(): Promise<Province[]> {
    return this.provinceRepository.find({
      order: { fullName: "ASC" },
    });
  }

  public async getWardsByProvince(provinceId: number): Promise<Ward[]> {
    return this.wardRepository.find({
      where: { provinceId },
      order: { fullName: "ASC" },
    });
  }

  public getPermissionCatalog(): PermissionCatalogItem[] {
    return Object.entries(PERMISSION_CATALOG).map(([module, actions]) => ({
      module,
      label: t(`permission.modules.${module}`),
      actions: actions.map((action) => ({
        key: action,
        label: t(`permission.actions.${action}`),
      })),
    }));
  }
}
