import { injectable } from "tsyringe";
import { Workspace } from "../../entities/workspace.js";
import { WorkspaceRepository } from "../../repositories/workspaceRepository.js";
import { UserRepository } from "../../repositories/userRepository.js";
import { ProvinceRepository } from "../../repositories/provinceRepository.js";
import { WardRepository } from "../../repositories/wardRepository.js";
import { WorkspaceStaffRepository } from "../../repositories/workspaceStaffRepository.js";
import { RoleAssignmentRepository } from "../../repositories/roleAssignmentRepository.js";
import { ServiceFee } from "../../entities/serviceFee.js";
import { AppDataSource } from "../../config/data-source.js";
import { PermissionService } from "../../services/permissionService.js";
import {
  ImageEntityType,
  UserRole,
  DEFAULT_SERVICE_FEES,
} from "../../utils/constanst.js";
import { AppError } from "../../utils/appError.js";
import { t } from "../../utils/i18n.js";
import { QueryHelper, FilterSchema } from "../../utils/queryHelper.js";
import { ImageDto, ImageService } from "../../services/imageService.js";
import { RealtimeService } from "../../realtime/realtimeService.js";
import { Rooms } from "../../realtime/realtimeRooms.js";
import {
  RealtimeAction,
  RealtimeEntity,
} from "../../realtime/realtimeTypes.js";
import {
  CreateWorkspaceDto,
  UpdateWorkspaceDto,
  WorkspaceQueryDto,
} from "./workspaceSchema.js";

export type WorkspaceWithImages = Workspace & { images: ImageDto[] };

const WORKSPACE_SEARCH_FIELDS = [
  "workspace.name",
  "workspace.code",
  "workspace.address",
  "workspace.contactName",
  "workspace.contactPhone",
  "province.fullName",
  "ward.fullName",
];

const WORKSPACE_FILTER_SCHEMA: FilterSchema<WorkspaceQueryDto> = {
  type: { operator: "eq", field: "workspace.type" },
  status: { operator: "eq", field: "workspace.status" },
  provinceId: { operator: "eq", field: "workspace.provinceId" },
  wardId: { operator: "eq", field: "workspace.wardId" },
};

const WORKSPACE_SORT_MAP: Record<string, string> = {
  createdAt: "workspace.createdAt",
  name: "workspace.name",
  code: "workspace.code",
  area: "workspace.area",
  numberOfRooms: "workspace.numberOfRooms",
};

@injectable()
export class WorkspaceService {
  constructor(
    private workspaceRepository: WorkspaceRepository,
    private userRepository: UserRepository,
    private provinceRepository: ProvinceRepository,
    private wardRepository: WardRepository,
    private workspaceStaffRepository: WorkspaceStaffRepository,
    private imageService: ImageService,
    private realtimeService: RealtimeService,
    private roleAssignmentRepository: RoleAssignmentRepository,
    private permissionService: PermissionService,
  ) {}

  public async getWorkspaces(
    userId: string,
    userRole: string,
    query: WorkspaceQueryDto,
  ): Promise<{
    data: WorkspaceWithImages[];
    total: number;
    page: number;
    limit: number;
    totalPages: number;
  }> {
    const qb = this.workspaceRepository
      .createQueryBuilder("workspace")
      .leftJoinAndSelect("workspace.province", "province")
      .leftJoinAndSelect("workspace.ward", "ward");

    if (userRole !== UserRole.ADMIN) {
      const accessibleIds = Object.keys(
        await this.permissionService.getUserPermissions(userId),
      );
      if (accessibleIds.length === 0) {
        qb.andWhere("1 = 0");
      } else {
        qb.andWhere("workspace.id IN (:...accessibleIds)", { accessibleIds });
      }
    }

    QueryHelper.applySearch(qb, query.search, WORKSPACE_SEARCH_FIELDS);
    QueryHelper.applyFilters(qb, query, WORKSPACE_FILTER_SCHEMA);

    QueryHelper.applySorting(
      qb,
      QueryHelper.parseSort(
        query.sort,
        query.sortBy
          ? [{ field: query.sortBy, order: query.sortOrder }]
          : undefined,
      ),
      WORKSPACE_SORT_MAP,
      {},
      { field: "workspace.createdAt", order: "DESC" },
    );

    const paginated = await QueryHelper.paginate(
      qb,
      query.page,
      query.limit,
      query.all,
    );

    const imagesMap = await this.imageService.getImagesMap(
      ImageEntityType.WORKSPACE,
      paginated.data.map((w) => w.id),
    );

    return {
      ...paginated,
      data: paginated.data.map((workspace) => ({
        ...workspace,
        images: imagesMap.get(workspace.id) ?? [],
      })),
    };
  }

  public async getWorkspaceById(
    id: string,
    userId: string,
    userRole: string,
  ): Promise<WorkspaceWithImages> {
    const workspace = await this.workspaceRepository.findByIdWithRelations(id);

    if (!workspace) {
      throw AppError.notFound(t("workspace.notFound"));
    }

    const images = await this.imageService.getImagesByEntity(
      ImageEntityType.WORKSPACE,
      workspace.id,
    );

    return {
      ...workspace,
      images,
    };
  }

  private async ensureUniqueCode(
    userId: string,
    code: string,
    excludeId?: string,
  ): Promise<void> {
    const qb = this.workspaceRepository
      .createQueryBuilder("workspace")
      .where("workspace.userId = :userId", { userId })
      .andWhere("workspace.code = :code", { code });

    if (excludeId) {
      qb.andWhere("workspace.id != :excludeId", { excludeId });
    }

    const exists = await qb.getExists();
    if (exists) {
      throw AppError.conflict(t("workspace.codeAlreadyExists", { code }));
    }
  }

  public async createWorkspace(
    userId: string,
    dto: CreateWorkspaceDto,
  ): Promise<WorkspaceWithImages> {
    const user = await this.userRepository.findOneBy({ id: userId });
    if (!user || !user.isActive) {
      throw AppError.forbidden(t("auth.accountInactive"));
    }
    if (user.role !== UserRole.LANDLORD && user.role !== UserRole.ADMIN) {
      throw AppError.forbidden(t("workspace.onlyLandlordCanCreate"));
    }

    await this.ensureUniqueCode(userId, dto.code);

    const province = await this.provinceRepository.findOneBy({
      id: dto.provinceId,
    });
    if (!province) {
      throw AppError.badRequest(t("workspace.provinceNotFound"));
    }

    const ward = await this.wardRepository.findOneBy({ id: dto.wardId });
    if (!ward) {
      throw AppError.badRequest(t("workspace.wardNotFound"));
    }
    if (ward.provinceId !== dto.provinceId) {
      throw AppError.badRequest(t("workspace.wardNotInProvince"));
    }

    if (dto.images && dto.images.length > 0) {
      await this.imageService.validatePaths({
        paths: dto.images,
        userId,
      });
    }

    const workspace = this.workspaceRepository.create({
      userId,
      name: dto.name,
      code: dto.code,
      icon: dto.icon ?? null,
      color: dto.color ?? null,
      type: dto.type,
      area: dto.area,
      numberOfRooms: 0,
      provinceId: dto.provinceId,
      wardId: dto.wardId,
      address: dto.address,
      description: dto.description ?? null,
      contactName: dto.contactName,
      contactPhone: dto.contactPhone,
      contactZalo: dto.contactZalo ?? null,
      status: dto.status ?? 1,
    });

    const savedWorkspace = await AppDataSource.transaction(async (manager) => {
      const saved = await manager.save(workspace);
      // Workspace mới luôn có đủ 4 phí mặc định (cùng transaction, không có trạng thái nửa vời).
      await manager.insert(
        ServiceFee,
        DEFAULT_SERVICE_FEES.map((fee) => ({
          workspaceId: saved.id,
          code: fee.code,
          name: fee.name,
          chargeType: fee.chargeType,
          unit: fee.unit,
          price: 0,
          isSystem: true,
          isActive: true,
        })),
      );
      return saved;
    });
    const images = dto.images?.length
      ? await this.imageService.syncImages({
          entityType: ImageEntityType.WORKSPACE,
          entityId: savedWorkspace.id,
          paths: dto.images,
          userId,
        })
      : [];

    const fullWorkspace = await this.workspaceRepository.findByIdWithRelations(
      savedWorkspace.id,
    );
    const result: WorkspaceWithImages = {
      ...(fullWorkspace ?? savedWorkspace),
      images,
    };

    await this.realtimeService.notifyPermissionChanged([userId], result.id);
    this.realtimeService.emit(Rooms.workspace(result.id), {
      entity: RealtimeEntity.WORKSPACE,
      action: RealtimeAction.CREATED,
      id: result.id,
      workspaceId: result.id,
      version: result.updatedAt,
    });

    return result;
  }

  public async updateWorkspace(
    id: string,
    userId: string,
    userRole: string,
    dto: UpdateWorkspaceDto,
  ): Promise<WorkspaceWithImages> {
    const workspace = await this.workspaceRepository.findOneBy({ id });

    if (!workspace) {
      throw AppError.notFound(t("workspace.notFound"));
    }

    if (userRole !== UserRole.ADMIN && workspace.userId !== userId) {
      throw AppError.forbidden(t("workspace.forbidden"));
    }

    if (dto.code && dto.code !== workspace.code) {
      await this.ensureUniqueCode(workspace.userId, dto.code, workspace.id);
    }

    const targetProvinceId = dto.provinceId ?? workspace.provinceId;
    const targetWardId = dto.wardId ?? workspace.wardId;

    if (dto.provinceId) {
      const province = await this.provinceRepository.findOneBy({
        id: dto.provinceId,
      });
      if (!province) {
        throw AppError.badRequest(t("workspace.provinceNotFound"));
      }
    }

    if (dto.wardId || dto.provinceId) {
      const ward = await this.wardRepository.findOneBy({
        id: targetWardId,
      });
      if (!ward) {
        throw AppError.badRequest(t("workspace.wardNotFound"));
      }
      if (ward.provinceId !== targetProvinceId) {
        throw AppError.badRequest(t("workspace.wardNotInProvince"));
      }
    }

    const { images, ...workspaceData } = dto;

    if (images !== undefined) {
      await this.imageService.validatePaths({
        entityType: ImageEntityType.WORKSPACE,
        entityId: workspace.id,
        paths: images,
        userId,
      });
    }

    this.workspaceRepository.merge(workspace, workspaceData);

    await this.workspaceRepository.save(workspace);

    if (images !== undefined) {
      await this.imageService.syncImages({
        entityType: ImageEntityType.WORKSPACE,
        entityId: workspace.id,
        paths: images,
        userId,
      });
    }

    const updatedWorkspace = await this.getWorkspaceById(id, userId, userRole);

    this.realtimeService.emit(Rooms.workspace(updatedWorkspace.id), {
      entity: RealtimeEntity.WORKSPACE,
      action: RealtimeAction.UPDATED,
      id: updatedWorkspace.id,
      workspaceId: updatedWorkspace.id,
      version: updatedWorkspace.updatedAt,
    });

    return updatedWorkspace;
  }

  public async deleteWorkspace(id: string, userId: string): Promise<boolean> {
    const workspace = await this.workspaceRepository.findOneBy({ id });

    if (!workspace) {
      throw AppError.notFound(t("workspace.notFound"));
    }

    if (workspace.userId !== userId) {
      throw AppError.forbidden(t("workspace.forbidden"));
    }

    // Lấy trước khi xoá: sau khi xoá mềm, query join workspace không còn thấy các bản ghi này.
    const [staffs, holders] = await Promise.all([
      this.workspaceStaffRepository.findBy({ workspaceId: workspace.id }),
      this.roleAssignmentRepository.listByWorkspace(workspace.id),
    ]);

    await this.workspaceRepository.softRemove(workspace);
    await this.imageService.removeByEntity(
      ImageEntityType.WORKSPACE,
      workspace.id,
    );

    this.realtimeService.emit(Rooms.workspace(workspace.id), {
      entity: RealtimeEntity.WORKSPACE,
      action: RealtimeAction.DELETED,
      id: workspace.id,
      workspaceId: workspace.id,
    });
    await this.realtimeService.notifyPermissionChanged(
      [
        workspace.userId,
        ...staffs.map((staff) => staff.userId),
        ...holders.map((holder) => holder.userId),
      ],
      workspace.id,
    );

    return true;
  }
}
