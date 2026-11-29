import { v2 as cloudinary, type UploadApiResponse } from "cloudinary";
import { AppError } from "../utils/appError.js";
import { t } from "../utils/i18n.js";

export interface CloudinaryUploadResult {
  publicId: string;
  path: string;
  url: string;
  bytes: number;
  format: string;
}

export class CloudinaryService {
  private isConfigured = false;

  private get cloudName(): string {
    return process.env.CLOUDINARY_CLOUD_NAME?.trim() || "";
  }

  private get apiKey(): string {
    return process.env.CLOUDINARY_API_KEY?.trim() || "";
  }

  private get apiSecret(): string {
    return process.env.CLOUDINARY_API_SECRET?.trim() || "";
  }

  private get baseFolder(): string {
    return process.env.CLOUDINARY_FOLDER?.trim() || "roomee";
  }

  private ensureConfigured(): void {
    if (!this.cloudName || !this.apiKey || !this.apiSecret) {
      throw AppError.internal(t("upload.cloudinaryNotConfigured"));
    }

    if (!this.isConfigured) {
      cloudinary.config({
        cloud_name: this.cloudName,
        api_key: this.apiKey,
        api_secret: this.apiSecret,
        secure: true,
      });
      this.isConfigured = true;
    }
  }

  /**
   * Trích xuất relative path sau `/image/upload/` từ secure_url của Cloudinary
   * để không phụ thuộc domain/cloud_name khi lưu DB.
   */
  private extractRelativePath(result: UploadApiResponse): string {
    const marker = "/image/upload/";
    const idx = result.secure_url.indexOf(marker);
    if (idx !== -1) {
      return result.secure_url.slice(idx + marker.length);
    }
    return result.format
      ? `${result.public_id}.${result.format}`
      : result.public_id;
  }

  /**
   * Tạo URL hiển thị đầy đủ từ path lưu trong DB.
   */
  public buildUrl(path: string): string {
    const trimmed = path.trim();
    if (!trimmed) return "";
    if (/^https?:\/\//i.test(trimmed)) {
      return trimmed;
    }
    if (!this.cloudName) {
      return trimmed;
    }
    return `https://res.cloudinary.com/${this.cloudName}/image/upload/${trimmed.replace(/^\/+/, "")}`;
  }

  /**
   * Upload buffer ảnh lên Cloudinary.
   */
  public async uploadBuffer(
    buffer: Buffer,
    subFolder: string = "uploads",
  ): Promise<CloudinaryUploadResult> {
    this.ensureConfigured();

    const cleanSubFolder = subFolder.replace(/^\/+|\/+$/g, "");
    const folder = cleanSubFolder
      ? `${this.baseFolder}/${cleanSubFolder}`
      : this.baseFolder;

    return new Promise((resolve, reject) => {
      const stream = cloudinary.uploader.upload_stream(
        {
          folder,
          asset_folder: folder,
          resource_type: "image",
          use_filename: false,
          unique_filename: true,
        },
        (error, result) => {
          if (error || !result) {
            console.error("[CloudinaryService] Upload error:", error);
            reject(AppError.internal(t("upload.uploadFailed")));
            return;
          }

          const path = this.extractRelativePath(result);
          resolve({
            publicId: result.public_id,
            path,
            url: result.secure_url,
            bytes: result.bytes,
            format: result.format,
          });
        },
      );

      stream.end(buffer);
    });
  }

  /**
   * Di chuyển ảnh đã upload sang thư mục đích (dùng khi gắn ảnh `general` vào workspace vừa tạo).
   */
  public async moveToFolder(
    currentPublicId: string,
    subFolder: string,
  ): Promise<{ publicId: string; path: string; url: string } | null> {
    if (!currentPublicId) return null;
    this.ensureConfigured();

    const cleanSubFolder = subFolder.replace(/^\/+|\/+$/g, "");
    const targetFolder = cleanSubFolder
      ? `${this.baseFolder}/${cleanSubFolder}`
      : this.baseFolder;

    const fileName = currentPublicId.split("/").pop() || currentPublicId;
    const targetPublicId = `${targetFolder}/${fileName}`;

    if (currentPublicId === targetPublicId) {
      return null;
    }

    try {
      const renamed = (await cloudinary.uploader.rename(
        currentPublicId,
        targetPublicId,
        {
          resource_type: "image",
          overwrite: true,
          invalidate: true,
        },
      )) as UploadApiResponse;

      // Đồng bộ asset_folder cho Cloudinary Dynamic Folder Mode
      try {
        await cloudinary.api.update(renamed.public_id, {
          resource_type: "image",
          asset_folder: targetFolder,
        });
      } catch (folderError) {
        console.warn(
          `[CloudinaryService] Could not update asset_folder for "${renamed.public_id}":`,
          folderError,
        );
      }

      return {
        publicId: renamed.public_id,
        path: this.extractRelativePath(renamed),
        url: renamed.secure_url,
      };
    } catch (error) {
      console.error(
        `[CloudinaryService] Failed to move "${currentPublicId}" -> "${targetPublicId}":`,
        error,
      );
      return null;
    }
  }

  /**
   * Xóa 1 ảnh trên Cloudinary (best-effort, không ném lỗi làm hỏng luồng DB).
   */
  public async deleteByPublicId(publicId: string): Promise<void> {
    if (!publicId || !this.cloudName || !this.apiKey || !this.apiSecret) {
      return;
    }

    try {
      this.ensureConfigured();
      await cloudinary.uploader.destroy(publicId, {
        resource_type: "image",
        invalidate: true,
      });
    } catch (error) {
      console.error(
        `[CloudinaryService] Failed to delete publicId="${publicId}":`,
        error,
      );
    }
  }

  /**
   * Xóa nhiều ảnh trên Cloudinary theo batch.
   */
  public async deleteManyByPublicIds(publicIds: string[]): Promise<void> {
    const uniqueIds = Array.from(new Set(publicIds.filter(Boolean)));
    if (uniqueIds.length === 0) return;

    await Promise.all(uniqueIds.map((id) => this.deleteByPublicId(id)));
  }
}
