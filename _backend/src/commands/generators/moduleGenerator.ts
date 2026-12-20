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
  toWords,
} from "./naming.js";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const SRC_DIR = path.resolve(__dirname, "../..");
const ENTITIES_DIR = path.join(SRC_DIR, "entities");
const MODULES_DIR = path.join(SRC_DIR, "modules");
const REPOSITORIES_DIR = path.join(SRC_DIR, "repositories");
const TEMPLATES_DIR = path.resolve(__dirname, "../../../boilerplates/module");
const WORKSPACE_ROUTES_PATH = path.join(
  SRC_DIR,
  "modules/workspace/workspaceRoutes.ts",
);
const PERMISSION_CATALOG_PATH = path.join(SRC_DIR, "config/permissionCatalog.ts");
const REALTIME_TYPES_PATH = path.join(SRC_DIR, "realtime/realtimeTypes.ts");
const LOCALES_DIR = path.join(SRC_DIR, "locales");

const NAME_PATTERN = /^[A-Za-z][A-Za-z0-9]*$/;

export interface ModuleGeneratorOptions {
  name: string;
  entity?: string;
  force?: boolean;
}

interface ModuleContext {
  moduleName: string;
  ModuleName: string;
  ModuleNamePlural: string;
  moduleNameUpper: string;
  entityName: string;
  entityFile: string;
  entityVar: string;
  realtimeEntityKey: string;
  routePath: string;
}

function buildContext(name: string, entity?: string): ModuleContext {
  const ModuleName = toPascalCase(name);
  const moduleName = toCamelCase(ModuleName);
  const entityName = entity ? toPascalCase(entity) : ModuleName;
  const entityFile = toCamelCase(entityName);

  return {
    moduleName,
    ModuleName,
    ModuleNamePlural: pluralizeIdentifier(ModuleName),
    moduleNameUpper: toUpperSnakeCase(ModuleName),
    entityName,
    entityFile,
    entityVar: entityFile,
    realtimeEntityKey: toUpperSnakeCase(ModuleName),
    routePath: toKebabCase(pluralizeIdentifier(moduleName)),
  };
}

function renderTemplate(templateName: string, ctx: ModuleContext): string {
  const template = fs.readFileSync(
    path.join(TEMPLATES_DIR, templateName),
    "utf8",
  );

  return template
    .replaceAll("{{moduleName}}", ctx.moduleName)
    .replaceAll("{{ModuleName}}", ctx.ModuleName)
    .replaceAll("{{ModuleNamePlural}}", ctx.ModuleNamePlural)
    .replaceAll("{{moduleNameUpper}}", ctx.moduleNameUpper)
    .replaceAll("{{entityName}}", ctx.entityName)
    .replaceAll("{{entityFile}}", ctx.entityFile)
    .replaceAll("{{entityVar}}", ctx.entityVar)
    .replaceAll("{{realtimeEntityKey}}", ctx.realtimeEntityKey);
}

function writeFile(filePath: string, content: string, force: boolean): void {
  if (fs.existsSync(filePath) && !force) {
    throw new Error(
      `File đã tồn tại: ${path.relative(process.cwd(), filePath)}. Dùng --force để ghi đè.`,
    );
  }

  fs.mkdirSync(path.dirname(filePath), { recursive: true });
  fs.writeFileSync(filePath, content, "utf8");
}

function wireWorkspaceRoutes(ctx: ModuleContext): boolean {
  const content = fs.readFileSync(WORKSPACE_ROUTES_PATH, "utf8");
  const importLine = `import { ${ctx.ModuleName}Routes } from "../${ctx.moduleName}/${ctx.moduleName}Routes.js";`;

  if (content.includes(importLine)) return false;

  let updated = content.replace(
    `import { authMiddleware } from "../../middlewares/authMiddleware.js";`,
    `${importLine}\nimport { authMiddleware } from "../../middlewares/authMiddleware.js";`,
  );

  const ctorStart = updated.indexOf("constructor(");
  const ctorEnd = updated.indexOf(") {", ctorStart);
  const lastComma = updated.lastIndexOf(",", ctorEnd);
  updated =
    updated.slice(0, lastComma + 1) +
    `\n    private ${ctx.moduleName}Routes: ${ctx.ModuleName}Routes,` +
    updated.slice(lastComma + 1);

  updated = updated.replace(
    `    this.router.get("/", this.workspaceController.getWorkspaces);`,
    `    this.router.use(\n      "/:workspaceId/${ctx.routePath}",\n      this.${ctx.moduleName}Routes.router,\n    );\n\n    this.router.get("/", this.workspaceController.getWorkspaces);`,
  );

  fs.writeFileSync(WORKSPACE_ROUTES_PATH, updated, "utf8");
  return true;
}

function wirePermissionCatalog(ctx: ModuleContext): boolean {
  const content = fs.readFileSync(PERMISSION_CATALOG_PATH, "utf8");

  if (new RegExp(`\\b${ctx.moduleName}:`).test(content)) return false;

  const updated = content.replace(
    /\n\} as const;/,
    `\n  ${ctx.moduleName}: ["view", "create", "edit", "delete"],\n} as const;`,
  );

  fs.writeFileSync(PERMISSION_CATALOG_PATH, updated, "utf8");
  return true;
}

function wireRealtimeEntity(ctx: ModuleContext): boolean {
  const content = fs.readFileSync(REALTIME_TYPES_PATH, "utf8");

  if (new RegExp(`\\b${ctx.realtimeEntityKey}:`).test(content)) return false;

  const start = content.indexOf("export const RealtimeEntity = {");
  const end = content.indexOf("} as const;", start);
  const updated =
    content.slice(0, end) +
    `  ${ctx.realtimeEntityKey}: "${toSnakeCase(ctx.moduleName)}",\n` +
    content.slice(end);

  fs.writeFileSync(REALTIME_TYPES_PATH, updated, "utf8");
  return true;
}

function wireLocales(ctx: ModuleContext): boolean {
  const label = toWords(ctx.ModuleName);
  const messages = {
    vi: {
      createSuccess: `Tạo ${label} thành công.`,
      updateSuccess: `Cập nhật ${label} thành công.`,
      deleteSuccess: `Xóa ${label} thành công.`,
      notFound: `Không tìm thấy ${label} yêu cầu.`,
    },
    en: {
      createSuccess: `${label} created successfully.`,
      updateSuccess: `${label} updated successfully.`,
      deleteSuccess: `${label} deleted successfully.`,
      notFound: `Requested ${label} not found.`,
    },
  };

  let changed = false;

  for (const locale of ["vi", "en"] as const) {
    const filePath = path.join(LOCALES_DIR, `${locale}.json`);
    const dict = JSON.parse(fs.readFileSync(filePath, "utf8"));

    if (dict[ctx.moduleName]) continue;

    dict.permission ??= {};
    dict.permission.modules ??= {};
    dict.permission.modules[ctx.moduleName] = label;
    dict[ctx.moduleName] = messages[locale];

    fs.writeFileSync(
      filePath,
      `${JSON.stringify(dict, null, 2)}\n`,
      "utf8",
    );
    changed = true;
  }

  return changed;
}

export function generateModule(options: ModuleGeneratorOptions): void {
  const { name, entity, force = false } = options;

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
  const entityPath = path.join(ENTITIES_DIR, `${ctx.entityFile}.ts`);

  if (!fs.existsSync(entityPath)) {
    throw new Error(
      `Không tìm thấy entity "${ctx.entityName}" tại ${path.relative(process.cwd(), entityPath)}. Chạy "npm run make:entity ${ctx.entityName}" trước.`,
    );
  }

  const moduleDir = path.join(MODULES_DIR, ctx.moduleName);
  const files: Array<{ filePath: string; template: string }> = [
    {
      filePath: path.join(moduleDir, `${ctx.moduleName}Controller.ts`),
      template: "controller.template",
    },
    {
      filePath: path.join(moduleDir, `${ctx.moduleName}Service.ts`),
      template: "service.template",
    },
    {
      filePath: path.join(moduleDir, `${ctx.moduleName}Routes.ts`),
      template: "routes.template",
    },
    {
      filePath: path.join(moduleDir, `${ctx.moduleName}Schema.ts`),
      template: "schema.template",
    },
    {
      filePath: path.join(
        REPOSITORIES_DIR,
        `${ctx.entityFile}Repository.ts`,
      ),
      template: "repository.template",
    },
  ];

  if (!force) {
    const existing = files.find(({ filePath }) => fs.existsSync(filePath));
    if (existing) {
      throw new Error(
        `File đã tồn tại: ${path.relative(process.cwd(), existing.filePath)}. Dùng --force để ghi đè.`,
      );
    }
  }

  for (const { filePath, template } of files) {
    writeFile(filePath, renderTemplate(template, ctx), force);
  }

  const wired: string[] = [];
  if (wireWorkspaceRoutes(ctx)) wired.push("workspaceRoutes.ts");
  if (wirePermissionCatalog(ctx)) wired.push("permissionCatalog.ts");
  if (wireRealtimeEntity(ctx)) wired.push("realtimeTypes.ts");
  if (wireLocales(ctx)) wired.push("locales/vi.json, locales/en.json");

  console.log(`✨ Đã tạo module: ${ctx.ModuleName}`);
  for (const { filePath } of files) {
    console.log(`   - ${path.relative(process.cwd(), filePath)}`);
  }
  if (wired.length > 0) {
    console.log(`🔗 Đã nối tự động: ${wired.join(", ")}`);
  }
  console.log(
    `   Route: /api/v1/workspaces/:workspaceId/${ctx.routePath}`,
  );
}
