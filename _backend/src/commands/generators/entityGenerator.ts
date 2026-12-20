import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import {
  pluralizeIdentifier,
  toCamelCase,
  toPascalCase,
  toSnakeCase,
} from "./naming.js";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const ENTITIES_DIR = path.resolve(__dirname, "../../entities");
const TEMPLATE_PATH = path.resolve(__dirname, "../../../boilerplates/entity.template");

const NAME_PATTERN = /^[A-Za-z][A-Za-z0-9]*$/;

export interface EntityGeneratorOptions {
  name: string;
  force?: boolean;
}

function renderEntityTemplate(className: string, tableName: string): string {
  const template = fs.readFileSync(TEMPLATE_PATH, "utf8");
  return template
    .replaceAll("{{className}}", className)
    .replaceAll("{{tableName}}", tableName);
}

export function generateEntity(options: EntityGeneratorOptions): void {
  const { name, force = false } = options;

  if (!NAME_PATTERN.test(name)) {
    throw new Error(
      `Tên entity không hợp lệ: "${name}". Chỉ chấp nhận chữ cái và số, bắt đầu bằng chữ cái.`,
    );
  }

  const className = toPascalCase(name);
  const fileName = `${toCamelCase(className)}.ts`;
  const tableName = pluralizeIdentifier(toSnakeCase(className));
  const filePath = path.join(ENTITIES_DIR, fileName);

  if (fs.existsSync(filePath) && !force) {
    throw new Error(
      `File đã tồn tại: ${path.relative(process.cwd(), filePath)}. Dùng --force để ghi đè.`,
    );
  }

  fs.mkdirSync(ENTITIES_DIR, { recursive: true });
  fs.writeFileSync(filePath, renderEntityTemplate(className, tableName), "utf8");

  console.log(`✨ Đã tạo entity: ${path.relative(process.cwd(), filePath)}`);
  console.log(`   - Class: ${className}`);
  console.log(`   - Table: ${tableName}`);
}
