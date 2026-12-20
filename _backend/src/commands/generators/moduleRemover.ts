import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import {
  pluralizeIdentifier,
  toCamelCase,
  toKebabCase,
  toPascalCase,
  toSnakeCase,
  toUpperSnakeCase,
} from "./naming.js";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const SRC_DIR = path.resolve(__dirname, "../..");
const MODULES_DIR = path.join(SRC_DIR, "modules");
const REPOSITORIES_DIR = path.join(SRC_DIR, "repositories");
const WORKSPACE_ROUTES_PATH = path.join(
  SRC_DIR,
  "modules/workspace/workspaceRoutes.ts",
);
const PERMISSION_CATALOG_PATH = path.join(SRC_DIR, "config/permissionCatalog.ts");
const REALTIME_TYPES_PATH = path.join(SRC_DIR, "realtime/realtimeTypes.ts");
const LOCALES_DIR = path.join(SRC_DIR, "locales");

const NAME_PATTERN = /^[A-Za-z][A-Za-z0-9]*$/;

export interface ModuleRemoverOptions {
  name: string;
  entity?: string;
}

interface ModuleContext {
  moduleName: string;
  ModuleName: string;
  entityFile: string;
  realtimeEntityKey: string;
  routePath: string;
}

function buildContext(name: string, entity?: string): ModuleContext {
  const ModuleName = toPascalCase(name);
  const moduleName = toCamelCase(ModuleName);
  const entityName = entity ? toPascalCase(entity) : ModuleName;

  return {
    moduleName,
    ModuleName,
    entityFile: toCamelCase(entityName),
    realtimeEntityKey: toUpperSnakeCase(ModuleName),
    routePath: toKebabCase(pluralizeIdentifier(moduleName)),
  };
}

/** Đọc repository mà service đang import để xóa đúng file kể cả khi module dùng --entity khác tên. */
function resolveRepositoryFile(moduleDir: string, ctx: ModuleContext): string {
  const servicePath = path.join(moduleDir, `${ctx.moduleName}Service.ts`);

  if (fs.existsSync(servicePath)) {
    const content = fs.readFileSync(servicePath, "utf8");
    const match = content.match(/repositories\/([A-Za-z0-9]+)Repository\.js/);
    if (match) return `${match[1]}Repository.ts`;
  }

  return `${ctx.entityFile}Repository.ts`;
}

function unwireWorkspaceRoutes(ctx: ModuleContext): boolean {
  const content = fs.readFileSync(WORKSPACE_ROUTES_PATH, "utf8");
  const importLine = `import { ${ctx.ModuleName}Routes } from "../${ctx.moduleName}/${ctx.moduleName}Routes.js";\n`;

  if (!content.includes(importLine)) return false;

  let updated = content.replace(importLine, "");
  updated = updated.replace(
    `\n    private ${ctx.moduleName}Routes: ${ctx.ModuleName}Routes,`,
    "",
  );
  updated = updated.replace(
    new RegExp(
      `\\n    this\\.router\\.use\\(\\n      "/:workspaceId/${ctx.routePath}",\\n      this\\.${ctx.moduleName}Routes\\.router,\\n    \\);\\n`,
    ),
    "",
  );
  updated = updated.replace(
    `    this.router.use("/:workspaceId/${ctx.routePath}", this.${ctx.moduleName}Routes.router);\n`,
    "",
  );

  fs.writeFileSync(WORKSPACE_ROUTES_PATH, updated, "utf8");
  return true;
}

function unwirePermissionCatalog(ctx: ModuleContext): boolean {
  const content = fs.readFileSync(PERMISSION_CATALOG_PATH, "utf8");
  const line = `  ${ctx.moduleName}: ["view", "create", "edit", "delete"],\n`;

  if (!content.includes(line)) return false;

  fs.writeFileSync(PERMISSION_CATALOG_PATH, content.replace(line, ""), "utf8");
  return true;
}

function unwireRealtimeEntity(ctx: ModuleContext): boolean {
  const content = fs.readFileSync(REALTIME_TYPES_PATH, "utf8");
  const line = `  ${ctx.realtimeEntityKey}: "${toSnakeCase(ctx.moduleName)}",\n`;

  if (!content.includes(line)) return false;

  fs.writeFileSync(REALTIME_TYPES_PATH, content.replace(line, ""), "utf8");
  return true;
}

function unwireLocales(ctx: ModuleContext): boolean {
  let changed = false;

  for (const locale of ["vi", "en"] as const) {
    const filePath = path.join(LOCALES_DIR, `${locale}.json`);
    const dict = JSON.parse(fs.readFileSync(filePath, "utf8"));
    let localeChanged = false;

    if (dict[ctx.moduleName]) {
      delete dict[ctx.moduleName];
      localeChanged = true;
    }

    if (dict.permission?.modules?.[ctx.moduleName]) {
      delete dict.permission.modules[ctx.moduleName];
      localeChanged = true;
    }

    if (!localeChanged) continue;

    fs.writeFileSync(filePath, `${JSON.stringify(dict, null, 2)}\n`, "utf8");
    changed = true;
  }

  return changed;
}

export function removeModule(options: ModuleRemoverOptions): void {
  const { name, entity } = options;

  if (!NAME_PATTERN.test(name)) {
    throw new Error(
      `Tên module không hợp lệ: "${name}". Chỉ chấp nhận chữ cái và số, bắt đầu bằng chữ cái.`,
    );
  }

  if (entity && !NAME_PATTERN.test(entity)) {
    throw new Error(
      `Tên entity không hợp lệ: "${entity}". Chỉ chấp nhận chữ cái và số, bắt đầu bằng chữ cái.`,
    );
  }

  const ctx = buildContext(name, entity);
  const moduleDir = path.join(MODULES_DIR, ctx.moduleName);

  if (!fs.existsSync(moduleDir)) {
    throw new Error(
      `Không tìm thấy module "${ctx.ModuleName}" tại ${path.relative(process.cwd(), moduleDir)}.`,
    );
  }

  const repositoryPath = path.join(
    REPOSITORIES_DIR,
    resolveRepositoryFile(moduleDir, ctx),
  );

  const hadRepository = fs.existsSync(repositoryPath);

  fs.rmSync(moduleDir, { recursive: true, force: true });
  if (hadRepository) fs.rmSync(repositoryPath);

  const unwired: string[] = [];
  if (unwireWorkspaceRoutes(ctx)) unwired.push("workspaceRoutes.ts");
  if (unwirePermissionCatalog(ctx)) unwired.push("permissionCatalog.ts");
  if (unwireRealtimeEntity(ctx)) unwired.push("realtimeTypes.ts");
  if (unwireLocales(ctx)) unwired.push("locales/vi.json, locales/en.json");

  console.log(`🗑️  Đã xóa module: ${ctx.ModuleName}`);
  console.log(`   - ${path.relative(process.cwd(), moduleDir)}/`);
  if (hadRepository) {
    console.log(`   - ${path.relative(process.cwd(), repositoryPath)}`);
  }
  if (unwired.length > 0) {
    console.log(`🔗 Đã gỡ nối tự động: ${unwired.join(", ")}`);
  }
}
