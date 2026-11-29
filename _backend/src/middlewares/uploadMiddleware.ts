import multer, { MulterError } from "multer";
import { NextFunction, Request, Response } from "express";
import {
  UPLOAD_ALLOWED_MIME_TYPES,
  UPLOAD_MAX_FILES,
  UPLOAD_MAX_FILE_SIZE_BYTES,
} from "../utils/constanst.js";
import { AppError } from "../utils/appError.js";
import { t } from "../utils/i18n.js";

const ALLOWED_MIME_SET = new Set<string>(UPLOAD_ALLOWED_MIME_TYPES);

const upload = multer({
  storage: multer.memoryStorage(),
  limits: {
    fileSize: UPLOAD_MAX_FILE_SIZE_BYTES,
    files: UPLOAD_MAX_FILES,
  },
  fileFilter: (_req, file, cb) => {
    if (!ALLOWED_MIME_SET.has(file.mimetype)) {
      cb(AppError.badRequest(t("upload.invalidFileType")));
      return;
    }
    cb(null, true);
  },
});

const uploadHandler = upload.fields([
  { name: "files", maxCount: UPLOAD_MAX_FILES },
  { name: "file", maxCount: 1 },
]);

/**
 * Middleware xử lý upload 1 hoặc nhiều ảnh qua field `file` hoặc `files`.
 * Chuẩn hóa toàn bộ file nhận được về `req.uploadedImages`.
 */
export const uploadImagesMiddleware = (
  req: Request,
  res: Response,
  next: NextFunction,
): void => {
  uploadHandler(req, res, (err: unknown) => {
    if (err) {
      if (err instanceof MulterError) {
        if (err.code === "LIMIT_FILE_SIZE") {
          const maxMb = Math.round(UPLOAD_MAX_FILE_SIZE_BYTES / (1024 * 1024));
          next(AppError.badRequest(t("upload.fileTooLarge", { maxMb })));
          return;
        }
        if (err.code === "LIMIT_FILE_COUNT" || err.code === "LIMIT_UNEXPECTED_FILE") {
          next(
            AppError.badRequest(
              t("upload.tooManyFiles", { max: UPLOAD_MAX_FILES }),
            ),
          );
          return;
        }
        next(AppError.badRequest(t("upload.uploadFailed")));
        return;
      }

      next(err);
      return;
    }

    const filesMap = req.files as
      | Record<string, Express.Multer.File[]>
      | undefined;
    const mergedFiles = [
      ...(filesMap?.files ?? []),
      ...(filesMap?.file ?? []),
    ];

    if (mergedFiles.length > UPLOAD_MAX_FILES) {
      next(
        AppError.badRequest(
          t("upload.tooManyFiles", { max: UPLOAD_MAX_FILES }),
        ),
      );
      return;
    }

    req.uploadedImages = mergedFiles;
    next();
  });
};
