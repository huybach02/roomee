import { generateEntity } from "./generators/entityGenerator.js";
import { generateModule } from "./generators/moduleGenerator.js";
import { removeEntity } from "./generators/entityRemover.js";
import { removeModule } from "./generators/moduleRemover.js";

const SUBCOMMANDS = ["entity", "module", "remove:entity", "remove:module"] as const;
type Subcommand = (typeof SUBCOMMANDS)[number];

function printHelp(): void {
  console.log(`
🛠️  Roomee Code Generator CLI

Cách dùng:
  npm run make:entity <TênEntity> [--force]
  npm run make:module <TênModule> [--entity=<TênEntity>] [--force]
  npm run remove:entity <TênEntity>
  npm run remove:module <TênModule> [--entity=<TênEntity>]

Ví dụ:
  npm run make:entity Contract
  npm run make:module contract
  npm run make:module contract --entity=Contract
  npm run make:module contract --force
  npm run remove:entity Contract
  npm run remove:module contract
  npm run remove:module contract --entity=Contract

Tùy chọn:
  --entity=<TênEntity>  Chỉ định entity khác tên module (mặc định trùng tên module)
  --force, -f           Ghi đè nếu file đã tồn tại
  --help, -h            Hiển thị hướng dẫn
`);
}

function main(): void {
  const rawArgs = process.argv.slice(2);
  const [subcommand, ...rest] = rawArgs;

  if (!subcommand || subcommand === "--help" || subcommand === "-h") {
    printHelp();
    return;
  }

  if (!SUBCOMMANDS.includes(subcommand as Subcommand)) {
    console.error(`❌ Subcommand không hợp lệ: "${subcommand}".`);
    printHelp();
    process.exit(1);
  }

  let name: string | undefined;
  let entity: string | undefined;
  let force = false;

  // npm 10 consumes `--entity=...` / `--force` thành npm config (env) thay vì truyền vào script
  const envEntity = process.env.npm_config_entity;
  if (envEntity && envEntity !== "true") entity = envEntity;
  if (process.env.npm_config_force === "true") force = true;

  for (let i = 0; i < rest.length; i += 1) {
    const arg = rest[i];

    if (arg === "--force" || arg === "-f") {
      force = true;
    } else if (arg === "--help" || arg === "-h") {
      printHelp();
      return;
    } else if (arg.startsWith("--entity=")) {
      entity = arg.slice("--entity=".length);
    } else if (arg === "--entity") {
      entity = rest[i + 1];
      i += 1;
    } else if (!arg.startsWith("-")) {
      if (!name) name = arg;
      else if (!entity) entity = arg;
    }
  }

  if (!name) {
    const example = subcommand.endsWith("entity") ? "Contract" : "contract";
    console.error(
      `❌ Thiếu tên ${subcommand}. Ví dụ: npm run ${subcommand} ${example}`,
    );
    process.exit(1);
  }

  try {
    switch (subcommand as Subcommand) {
      case "entity":
        generateEntity({ name, force });
        break;
      case "module":
        generateModule({ name, entity, force });
        break;
      case "remove:entity":
        removeEntity({ name });
        break;
      case "remove:module":
        removeModule({ name, entity });
        break;
    }
  } catch (error) {
    console.error(
      `❌ ${error instanceof Error ? error.message : String(error)}`,
    );
    process.exit(1);
  }
}

main();
