import { injectable } from "tsyringe";
import { EntityManager } from "typeorm";
import { Image } from "../entities/image.js";
import { ImageRepository } from "../repositories/imageRepository.js";
import { WorkspaceRepository } from "../repositories/workspaceRepository.js";
import {
  CloudinaryService,
  type CloudinaryUploadResult,
} from "./cloudinaryService.js";
import { PermissionService } from "./permissionService.js";
import { AppError } from "../utils/appError.js";
import { t } from "../utils/i18n.js";
import {
  ImageEntityType,
  ImageStatus,
  TEMP_IMAGE_TTL_HOURS,
  UPLOAD_MAX_FILES,
  UserRole,
} from "../utils/constanst.js";

export interface ImageDto {
  id: string;
  path: string;
  url: string;
  sortOrder: number;
}

export interface UploadTempImagesOptions {
  userEmail?: string;
  userRole?: string;
  workspaceId?: string;
  scope?: ImageEntityType.LISTING | ImageEntityType.MESSAGE;
}

export interface SyncImagesParams {
  entityType: string;
  entityId: string;
  paths: string[];
  userId: string;
  workspaceId?: string;
}

function sanitizeWorkspaceSegment(code: string, workspaceId: string): string {
  const cleanCode = code
    .trim()
    .toUpperCase()
    .replace(/[^A-Z0-9_-]/g, "");
  return cleanCode ? `${cleanCode}_${workspaceId}` : workspaceId;
}

/** Ảnh tin đăng sẽ hiển thị công khai nên thư mục không được chứa email. */
function listingImageFolder(workspaceId: string): string {
  return `listings/${workspaceId}`;
}

function sanitizeEmailSegment(email: string | undefined, fallbackUserId: string): string {
  const normalized = email?.trim().toLowerCase() ?? "";
  if (!normalized) return fallbackUserId;
  return normalized.replace(/[^a-z0-9._@-]/g, "_");
}

function hasValidImageMagicBytes(buffer: Buffer): boolean {
  if (buffer.length < 12) return false;

  // JPEG: FF D8 FF
  if (buffer[0] === 0xff && buffer[1] === 0xd8 && buffer[2] === 0xff) {
    return true;
  }

  // PNG: 89 50 4E 47 0D 0A 1A 0A
  if (
    buffer[0] === 0x89 &&
    buffer[1] === 0x50 &&
    buffer[2] === 0x4e &&
    buffer[3] === 0x47 &&
    buffer[4] === 0x0d &&
    buffer[5] === 0x0a &&
    buffer[6] === 0x1a &&
    buffer[7] === 0x0a
  ) {
    return true;
  }

  // GIF: GIF8
  if (
    buffer[0] === 0x47 &&
    buffer[1] === 0x49 &&
    buffer[2] === 0x46 &&
    buffer[3] === 0x38
  ) {
    return true;
  }

  // WEBP: RIFF....WEBP
  if (
    buffer[0] === 0x52 &&
    buffer[1] === 0x49 &&
    buffer[2] === 0x46 &&
    buffer[3] === 0x46 &&
    buffer[8] === 0x57 &&
    buffer[9] === 0x45 &&
    buffer[10] === 0x42 &&
    buffer[11] === 0x50
  ) {
    return true;
  }

  return false;
}

@injectable()
export class ImageService {
  constructor(
    private imageRepository: ImageRepository,
    private workspaceRepository: WorkspaceRepository,
    private cloudinaryService: CloudinaryService,
    private permissionService: PermissionService,
  ) {}

  public toDto(image: Image): ImageDto {
    return {
      id: image.id,
      path: image.path,
      url: this.cloudinaryService.buildUrl(image.path),
      sortOrder: image.sortOrder,
    };
  }

  public buildThumbnailUrl(path: string): string {
    return this.cloudinaryService.buildThumbnailUrl(path);
  }

  private async resolveUploadFolder(
    userId: string,
    options?: UploadTempImagesOptions,
  ): Promise<string> {
    // Phía bên kia cuộc trò chuyện thấy link ảnh nên thư mục không được chứa email.
    if (options?.scope === ImageEntityType.MESSAGE) return `chat/${userId}`;

    const uploaderEmail = sanitizeEmailSegment(options?.userEmail, userId);
    const uploaderSegment =
      options?.userRole === UserRole.LANDLORD
        ? `landlord_${uploaderEmail}`
        : uploaderEmail;

    if (options?.workspaceId) {
      const workspace = await this.workspaceRepository.findByIdWithRelations(
        options.workspaceId,
      );
      if (!workspace) {
        throw AppError.notFound(t("workspace.notFound"));
      }
      if (
        options.userRole !== UserRole.ADMIN &&
        (await this.permissionService.getWorkspacePermissions(
          userId,
          workspace.id,
        )) === null
      ) {
        throw AppError.forbidden(t("workspace.forbidden"));
      }

      if (options.scope === ImageEntityType.LISTING) {
        return listingImageFolder(workspace.id);
      }

      const landlordSegment = sanitizeEmailSegment(
        workspace.user?.email,
        workspace.userId,
      );
      const workspaceSegment = sanitizeWorkspaceSegment(
        workspace.code,
        workspace.id,
      );
      return `${landlordSegment}/${workspaceSegment}/${uploaderSegment}`;
    }

    return `${uploaderEmail}/general/${uploaderSegment}`;
  }

  /**
   * Upload 1 hoặc nhiều ảnh tạm lên Cloudinary theo cấu trúc:
   * `<landlordEmail>/<WORKSPACE_CODE>_<UUID>/<uploaderEmail>` (thêm tiền tố `landlord_` nếu người upload là landlord)
   * bên trong folder gốc của project và lưu record `temp` vào DB.
   * Riêng `scope = listing` lưu vào `listings/<workspaceId>`, `scope = message` lưu vào `chat/<userId>`.
   */
  public async uploadTempImages(
    files: Express.Multer.File[],
    userId: string,
    options?: UploadTempImagesOptions,
  ): Promise<ImageDto[]> {
    if (!files || files.length === 0) {
      throw AppError.badRequest(t("upload.fileRequired"));
    }

    if (files.length > UPLOAD_MAX_FILES) {
      throw AppError.badRequest(
        t("upload.tooManyFiles", { max: UPLOAD_MAX_FILES }),
      );
    }

    for (const file of files) {
      if (!file.buffer || !hasValidImageMagicBytes(file.buffer)) {
        throw AppError.badRequest(t("upload.invalidFileType"));
      }
    }

    const targetFolder = await this.resolveUploadFolder(userId, options);

    const uploadedResults = await Promise.all(
      files.map((file) =>
        this.cloudinaryService.uploadBuffer(file.buffer, targetFolder),
      ),
    );

    try {
      const entities = uploadedResults.map((uploaded, index) =>
        this.imageRepository.create({
          entityType: null,
          entityId: null,
          path: uploaded.path,
          publicId: uploaded.publicId,
          sortOrder: index,
          status: ImageStatus.TEMP,
          mimeType: files[index]?.mimetype ?? null,
          size: uploaded.bytes || files[index]?.size || null,
          createdBy: userId,
          updatedBy: userId,
        }),
      );

      const savedImages = await this.imageRepository.save(entities);
      return savedImages.map((img) => this.toDto(img));
    } catch (error) {
      await this.cloudinaryService.deleteManyByPublicIds(
        uploadedResults.map((r) => r.publicId),
      );
      throw error;
    }
  }

  /**
   * Chuẩn hóa và kiểm tra quyền sử dụng các path ảnh trước khi lưu entity.
   */
  public async validatePaths({
    entityType,
    entityId,
    paths,
    userId,
  }: {
    entityType?: string;
    entityId?: string;
    paths: string[];
    userId: string;
  }): Promise<Image[]> {
    const normalizedPaths = Array.from(
      new Set(paths.map((p) => p.trim()).filter(Boolean)),
    );
    if (normalizedPaths.length === 0) return [];

    const foundImages =
      await this.imageRepository.findAvailableByPaths(normalizedPaths);
    const foundByPath = new Map(foundImages.map((img) => [img.path, img]));

    const validated: Image[] = [];
    for (const path of normalizedPaths) {
      const image = foundByPath.get(path);
      if (!image) {
        throw AppError.badRequest(t("upload.invalidImagePath"));
      }

      const isOwnTemp =
        image.status === ImageStatus.TEMP && image.createdBy === userId;
      const isOwnedByEntity =
        entityType &&
        entityId &&
        image.status === ImageStatus.ACTIVE &&
        image.entityType === entityType &&
        image.entityId === entityId;

      if (!isOwnTemp && !isOwnedByEntity) {
        throw AppError.badRequest(t("upload.invalidImagePath"));
      }

      validated.push(image);
    }

    return validated;
  }

  /**
   * Nếu ảnh đang nằm ở folder `general` (upload trước khi workspace tồn tại)
   * và giờ đã xác định được workspace, tự động di chuyển ảnh trên Cloudinary
   * sang `<landlordEmail>/<WORKSPACE_CODE>_<UUID>/<uploaderSegment>`.
   */
  private async moveGeneralImageToWorkspaceIfNeeded(
    image: Image,
    entityType: string,
    entityId: string,
    workspaceId?: string,
  ): Promise<void> {
    const resolvedWorkspaceId =
      workspaceId ??
      (entityType === ImageEntityType.WORKSPACE ? entityId : undefined);
    if (!resolvedWorkspaceId) return;

    const parts = image.publicId.split("/");
    // Dạng chuẩn: <baseFolder>/<landlordOrUploader>/general/<uploaderSegment>/<fileName>
    const generalIdx = parts.indexOf("general");
    if (generalIdx === -1 || generalIdx + 2 >= parts.length) {
      return;
    }

    const workspace =
      await this.workspaceRepository.findByIdWithRelations(resolvedWorkspaceId);
    if (!workspace) return;

    const landlordSegment = sanitizeEmailSegment(
      workspace.user?.email,
      workspace.userId,
    );
    const workspaceSegment = sanitizeWorkspaceSegment(
      workspace.code,
      workspace.id,
    );
    const uploaderSegment = parts[generalIdx + 1];
    const targetSubFolder = `${landlordSegment}/${workspaceSegment}/${uploaderSegment}`;

    const moved = await this.cloudinaryService.moveToFolder(
      image.publicId,
      targetSubFolder,
    );
    if (moved) {
      image.publicId = moved.publicId;
      image.path = moved.path;
    }
  }

  /**
   * Đồng bộ danh sách ảnh cho 1 bản ghi nghiệp vụ (attach ảnh mới, sắp xếp lại, xóa ảnh bị gỡ).
   */
  public async syncImages({
    entityType,
    entityId,
    paths,
    userId,
    workspaceId,
  }: SyncImagesParams): Promise<ImageDto[]> {
    const currentImages = await this.imageRepository.findByEntity(
      entityType,
      entityId,
    );

    const validatedImages = await this.validatePaths({
      entityType,
      entityId,
      paths,
      userId,
    });

    if (validatedImages.length === 0) {
      if (currentImages.length > 0) {
        await this.imageRepository.softRemove(currentImages);
        await this.cloudinaryService.deleteManyByPublicIds(
          currentImages.map((img) => img.publicId),
        );
      }
      return [];
    }

    await Promise.all(
      validatedImages.map((image) =>
        this.moveGeneralImageToWorkspaceIfNeeded(
          image,
          entityType,
          entityId,
          workspaceId,
        ),
      ),
    );

    const toSave = validatedImages.map((image, index) => {
      image.entityType = entityType;
      image.entityId = entityId;
      image.status = ImageStatus.ACTIVE;
      image.sortOrder = index;
      image.updatedBy = userId;
      return image;
    });

    const keepPathSet = new Set(validatedImages.map((img) => img.path));
    const removedImages = currentImages.filter(
      (img) => !keepPathSet.has(img.path),
    );

    const saved = await this.imageRepository.save(toSave);

    if (removedImages.length > 0) {
      await this.imageRepository.softRemove(removedImages);
      await this.cloudinaryService.deleteManyByPublicIds(
        removedImages.map((img) => img.publicId),
      );
    }

    return saved.map((img) => this.toDto(img));
  }

  /** Gắn ảnh tạm của người gửi vào tin nhắn, trong cùng transaction lưu tin. */
  public async attachToMessage(
    manager: EntityManager,
    messageId: string,
    paths: string[],
    userId: string,
  ): Promise<void> {
    for (const [sortOrder, path] of paths.entries()) {
      const attached = await this.imageRepository.attachTemp(
        manager,
        path,
        userId,
        { entityType: ImageEntityType.MESSAGE, entityId: messageId, sortOrder },
      );
      if (!attached) throw AppError.badRequest(t("upload.invalidImagePath"));
    }
  }

  /**
   * Gỡ ảnh khỏi tin bị thu hồi, trong cùng transaction. Trả về id ảnh để xoá file sau khi commit.
   */
  public async detachFromMessage(
    manager: EntityManager,
    messageId: string,
  ): Promise<string[]> {
    const images = await this.imageRepository.findByEntity(
      ImageEntityType.MESSAGE,
      messageId,
    );
    await this.imageRepository.detachToTemp(
      manager,
      ImageEntityType.MESSAGE,
      messageId,
    );
    return images.map((image) => image.id);
  }

  /**
   * Nhân bản toàn bộ ảnh của 1 bản ghi sang bản ghi khác (phục vụ duplicate).
   * Ảnh được upload lại trên Cloudinary dưới tên mới rồi gắn ACTIVE vào bản ghi đích.
   */
  public async duplicateImagesByEntity({
    sourceEntityType,
    sourceEntityId,
    targetEntityType,
    targetEntityId,
    userId,
  }: {
    sourceEntityType: string;
    sourceEntityId: string;
    targetEntityType: string;
    targetEntityId: string;
    userId: string;
  }): Promise<ImageDto[]> {
    const sourceImages = await this.imageRepository.findByEntity(
      sourceEntityType,
      sourceEntityId,
    );
    if (sourceImages.length === 0) return [];

    const duplicated: CloudinaryUploadResult[] = [];
    try {
      for (const image of sourceImages) {
        duplicated.push(
          await this.cloudinaryService.duplicateImage(image.path),
        );
      }

      const entities = sourceImages.map((image, index) =>
        this.imageRepository.create({
          entityType: targetEntityType,
          entityId: targetEntityId,
          path: duplicated[index].path,
          publicId: duplicated[index].publicId,
          sortOrder: image.sortOrder,
          status: ImageStatus.ACTIVE,
          mimeType: image.mimeType,
          size: duplicated[index].bytes || image.size,
          createdBy: userId,
          updatedBy: userId,
        }),
      );

      const saved = await this.imageRepository.save(entities);
      return saved.map((img) => this.toDto(img));
    } catch (error) {
      await this.cloudinaryService.deleteManyByPublicIds(
        duplicated.map((img) => img.publicId),
      );
      throw error;
    }
  }

  /**
   * Chuẩn bị ảnh cho tin đăng (truyền `listingId` khi sửa để giữ ảnh sẵn có): ảnh của phòng (và ảnh temp nằm ngoài thư mục tin đăng) được copy
   * sang `listings/<workspaceId>` thành ảnh `temp` mới. Trả về path theo đúng thứ tự đầu vào.
   */
  public async prepareListingImages({
    paths,
    roomId,
    listingId,
    workspaceId,
    userId,
  }: {
    paths: string[];
    roomId: string;
    listingId?: string;
    workspaceId: string;
    userId: string;
  }): Promise<string[]> {
    const uniquePaths = Array.from(new Set(paths));
    const foundImages =
      await this.imageRepository.findAvailableByPaths(uniquePaths);
    const foundByPath = new Map(foundImages.map((img) => [img.path, img]));

    const images = uniquePaths.map((path) => {
      const image = foundByPath.get(path);
      const isOwnTemp =
        image?.status === ImageStatus.TEMP && image.createdBy === userId;
      const isRoomImage =
        image?.status === ImageStatus.ACTIVE &&
        image.entityType === ImageEntityType.ROOM &&
        image.entityId === roomId;

      const isListingImage =
        listingId !== undefined &&
        image?.status === ImageStatus.ACTIVE &&
        image.entityType === ImageEntityType.LISTING &&
        image.entityId === listingId;

      if (!image || (!isOwnTemp && !isRoomImage && !isListingImage)) {
        throw AppError.badRequest(t("upload.invalidImagePath"));
      }
      return image;
    });

    const folder = listingImageFolder(workspaceId);
    const toCopy = images.filter(
      (image) => !image.publicId.includes(`/${folder}/`),
    );
    if (toCopy.length === 0) return uniquePaths;

    const results = await Promise.allSettled(
      toCopy.map((image) =>
        this.cloudinaryService.duplicateImage(image.path, folder),
      ),
    );
    const copies = results.flatMap((result) =>
      result.status === "fulfilled" ? [result.value] : [],
    );

    try {
      const failed = results.find((result) => result.status === "rejected");
      if (failed) throw failed.reason;

      await this.imageRepository.save(
        copies.map((copy, index) =>
          this.imageRepository.create({
            entityType: null,
            entityId: null,
            path: copy.path,
            publicId: copy.publicId,
            sortOrder: index,
            status: ImageStatus.TEMP,
            mimeType: toCopy[index].mimeType,
            size: copy.bytes || toCopy[index].size,
            createdBy: userId,
            updatedBy: userId,
          }),
        ),
      );
    } catch (error) {
      await this.cloudinaryService.deleteManyByPublicIds(
        copies.map((copy) => copy.publicId),
      );
      throw error;
    }

    const copiedPaths = new Map(
      toCopy.map((image, index) => [image.path, copies[index].path]),
    );
    return uniquePaths.map((path) => copiedPaths.get(path) ?? path);
  }

  /**
   * Lấy danh sách ảnh của 1 bản ghi nghiệp vụ.
   */
  public async getImagesByEntity(
    entityType: string,
    entityId: string,
  ): Promise<ImageDto[]> {
    const images = await this.imageRepository.findByEntity(
      entityType,
      entityId,
    );
    return images.map((img) => this.toDto(img));
  }

  /**
   * Lấy batch Map<entityId, ImageDto[]> cho danh sách nhiều bản ghi (tránh N+1 query).
   */
  public async getImagesMap(
    entityType: string,
    entityIds: string[],
  ): Promise<Map<string, ImageDto[]>> {
    const result = new Map<string, ImageDto[]>();
    if (entityIds.length === 0) return result;

    const images = await this.imageRepository.findByEntities(
      entityType,
      entityIds,
    );

    for (const img of images) {
      if (!img.entityId) continue;
      const list = result.get(img.entityId) ?? [];
      list.push(this.toDto(img));
      result.set(img.entityId, list);
    }

    return result;
  }

  /**
   * Xóa ảnh gắn với bản ghi khi bản ghi bị xóa.
   * Mặc định (`hardDelete = false`) chỉ soft-delete trong DB và giữ nguyên ảnh trên Cloudinary
   * để đồng bộ với cơ chế Soft Delete (phục vụ khôi phục / audit).
   */
  public async removeByEntity(
    entityType: string,
    entityId: string,
    hardDelete: boolean = false,
  ): Promise<void> {
    if (!hardDelete) {
      const images = await this.imageRepository.findByEntity(
        entityType,
        entityId,
      );
      if (images.length === 0) return;

      await this.imageRepository.softRemove(images);
      return;
    }

    const images = await this.imageRepository
      .createQueryBuilder("image")
      .withDeleted()
      .where("image.entityType = :entityType", { entityType })
      .andWhere("image.entityId = :entityId", { entityId })
      .getMany();
    if (images.length === 0) return;

    await this.cloudinaryService.deleteManyByPublicIds(
      images.map((img) => img.publicId),
    );
    await this.imageRepository.remove(images);
  }

  /**
   * Dọn dẹp các ảnh tạm chưa được gắn vào module nào quá TTL.
   */
  public async cleanExpiredTempImages(
    olderThanHours: number = TEMP_IMAGE_TTL_HOURS,
  ): Promise<number> {
    const cutoffDate = new Date(Date.now() - olderThanHours * 60 * 60 * 1000);
    const expiredImages =
      await this.imageRepository.findExpiredTempImages(cutoffDate);

    if (expiredImages.length === 0) return 0;

    const failedCount = await this.deleteFiles(expiredImages);
    return expiredImages.length - failedCount;
  }

  /** Xoá các ảnh tạm trong `ids`; ném lỗi nếu còn ảnh chưa xoá được để hàng đợi thử lại. */
  public async deleteTempImages(ids: string[]): Promise<void> {
    const failedCount = await this.deleteFiles(
      await this.imageRepository.findTempByIds(ids),
    );
    if (failedCount > 0) {
      throw new Error(`Failed to delete ${failedCount} image file(s)`);
    }
  }

  /** Chỉ xoá bản ghi khi file đã mất, nếu không sẽ không còn gì để biết mà xoá file. Trả về số ảnh lỗi. */
  private async deleteFiles(images: Image[]): Promise<number> {
    const results = await Promise.allSettled(
      images.map((image) =>
        this.cloudinaryService.deleteOrThrow(image.publicId),
      ),
    );
    for (const [index, result] of results.entries()) {
      if (result.status === "rejected") {
        console.error(
          `[ImageService] Failed to delete file "${images[index].publicId}":`,
          result.reason,
        );
      }
    }

    const deleted = images.filter(
      (_, index) => results[index].status === "fulfilled",
    );
    await this.imageRepository.remove(deleted);
    return images.length - deleted.length;
  }
}
