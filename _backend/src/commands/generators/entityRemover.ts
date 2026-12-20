import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { toCamelCase, toPascalCase } from "./naming.js";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const SRC_DIR = path.resolve(__dirname, "../..");
const ENTITIES_DIR = path.join(SRC_DIR, "entities");
const REPOSITORIES_DIR = path.join(SRC_DIR, "repositories");

const NAME_PATTERN = /^[A-Za-z][A-Za-z0-9]*$/;

export interface EntityRemoverOptions {
  name: string;
}

export function removeEntity(options: EntityRemoverOptions): void {
  const { name } = options;

  if (!NAME_PATTERN.test(name)) {
    throw new Error(
      `Tên entity không hợp lệ: "${name}". Chỉ chấp nhận chữ cái và số, bắt đầu bằng chữ cái.`,
    );
  }

  const className = toPascalCase(name);
  const entityFile = toCamelCase(className);
  const filePath = path.join(ENTITIES_DIR, `${entityFile}.ts`);

  if (!fs.existsSync(filePath)) {
    throw new Error(
      `Không tìm thấy entity "${className}" tại ${path.relative(process.cwd(), filePath)}.`,
    );
  }

  fs.rmSync(filePath);

  console.log(`🗑️  Đã xóa entity: ${path.relative(process.cwd(), filePath)}`);

  const repositoryPath = path.join(REPOSITORIES_DIR, `${entityFile}Repository.ts`);
  if (fs.existsSync(repositoryPath)) {
    console.log(
      `⚠️  Vẫn còn repository: ${path.relative(process.cwd(), repositoryPath)}. Chạy "npm run remove:module <TênModule>" nếu muốn xóa kèm module.`,
    );
  }
}
