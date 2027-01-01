/**
 * Zero-dependency Structural Reference Analyzer for TypeScript (_backend/src) & Dart (lib/)
 *
 * Extracts:
 *  - Files, Classes, Methods (including TS arrow-property handlers & Dart => methods), Top-level functions
 *  - Imports & Constructor DI / Field types (tsyringe in TS, final fields in Dart)
 *  - Outgoing references (direct call, DI method call, static call, Express route handler, BLoC event -> handler)
 *  - Incoming references (callers across the entire codebase)
 */

import fs from "node:fs";
import path from "node:path";

const IGNORE_DIRS = new Set([
  "node_modules",
  "dist",
  "build",
  ".dart_tool",
  ".git",
  "migrations",
]);

const DEF_KEYWORDS = new Set([
  "if", "for", "while", "switch", "catch", "return", "throw", "new",
  "await", "typeof", "super", "this", "function", "class", "import",
  "export", "case", "default", "try", "else", "do", "constructor",
]);

const IGNORE_CALL_NAMES = new Set([
  "if",
  "for",
  "while",
  "switch",
  "catch",
  "return",
  "throw",
  "new",
  "await",
  "typeof",
  "super",
  "this",
  "function",
  "class",
  "import",
  "export",
  "case",
  "default",
  "try",
  "else",
  "do",
  "in",
  "of",
  "as",
  "is",
  "void",
  "const",
  "final",
  "var",
  "let",
  // Common noisy built-ins / collection methods
  "map",
  "filter",
  "reduce",
  "forEach",
  "find",
  "some",
  "every",
  "includes",
  "push",
  "pop",
  "slice",
  "splice",
  "join",
  "split",
  "trim",
  "replace",
  "toLowerCase",
  "toUpperCase",
  "startsWith",
  "endsWith",
  "toString",
  "valueOf",
  "keys",
  "values",
  "entries",
  "assign",
  "all",
  "resolve",
  "reject",
  "then",
  "log",
  "error",
  "warn",
  "info",
  "stringify",
  "parse",
  "where",
  "toList",
  "toSet",
  "firstOrNull",
  "copyWith",
  "emit",
  "setState",
  "print",
  "max",
  "min",
  "abs",
  "floor",
  "ceil",
  "round",
  "now",
  "from",
  "of",
  "cancel",
  "listen",
  "dispose",
  "close",
  "clear",
  "contains",
  "isEmpty",
  "isNotEmpty",
  "any",
  "fold",
  "take",
  "skip",
  "sort",
  "reverse",
  "flatMap",
  "addAll",
  "removeWhere",
  "get",
  "set",
  "has",
  "delete",
  "t",
  "BigInt",
  "Number",
  "String",
  "Boolean",
  "Date",
  "Error",
  "Set",
  "Map",
  "Array",
  "Promise",
  "RegExp",
  "Duration",
  "Timer",
  "DateTime",
  "Text",
  "Container",
  "Column",
  "Row",
  "SizedBox",
  "Padding",
  "Center",
  "Expanded",
  "Flexible",
  "Icon",
  "EdgeInsets",
  "BorderRadius",
  "BoxDecoration",
  "TextStyle",
  "Widget",
  "BuildContext",
]);

function walkFiles(rootDir, exts, out = []) {
  if (!fs.existsSync(rootDir)) return out;
  for (const entry of fs.readdirSync(rootDir, { withFileTypes: true })) {
    if (IGNORE_DIRS.has(entry.name)) continue;
    const full = path.join(rootDir, entry.name);
    if (entry.isDirectory()) {
      walkFiles(full, exts, out);
    } else if (exts.some((ext) => entry.name.endsWith(ext))) {
      out.push(full);
    }
  }
  return out;
}

/**
 * Replaces comments and string literal contents with spaces (preserving line breaks & character indices!)
 * so brace matching and regexes never get confused by strings/comments.
 */
function maskCode(src, isDart = false) {
  const chars = src.split("");
  const n = chars.length;
  let i = 0;

  while (i < n) {
    const c = chars[i];
    const next = chars[i + 1];

    // Line comment
    if (c === "/" && next === "/") {
      chars[i] = " ";
      chars[i + 1] = " ";
      i += 2;
      while (i < n && chars[i] !== "\n") {
        chars[i++] = " ";
      }
      continue;
    }

    // Block comment
    if (c === "/" && next === "*") {
      chars[i] = " ";
      chars[i + 1] = " ";
      i += 2;
      while (i < n && !(chars[i] === "*" && chars[i + 1] === "/")) {
        if (chars[i] !== "\n") chars[i] = " ";
        i++;
      }
      if (i < n) {
        chars[i++] = " ";
        if (i < n) chars[i++] = " ";
      }
      continue;
    }

    // Triple quotes in Dart
    if (isDart && ((c === "'" && next === "'" && chars[i + 2] === "'") || (c === '"' && next === '"' && chars[i + 2] === '"'))) {
      const q = c;
      chars[i] = chars[i + 1] = chars[i + 2] = " ";
      i += 3;
      while (i < n && !(chars[i] === q && chars[i + 1] === q && chars[i + 2] === q)) {
        if (chars[i] !== "\n") chars[i] = " ";
        i++;
      }
      for (let k = 0; k < 3 && i < n; k++) chars[i++] = " ";
      continue;
    }

    // Quoted strings (', ", `)
    if (c === "'" || c === '"' || (!isDart && c === "`")) {
      const q = c;
      chars[i++] = " ";
      while (i < n && chars[i] !== q) {
        if (chars[i] === "\\") {
          chars[i++] = " ";
          if (i < n && chars[i] !== "\n") chars[i++] = " ";
          continue;
        }
        if (chars[i] !== "\n") chars[i] = " ";
        i++;
      }
      if (i < n) chars[i++] = " ";
      continue;
    }

    i++;
  }

  return chars.join("");
}

function buildLineStarts(src) {
  const starts = [0];
  for (let i = 0; i < src.length; i++) {
    if (src.charCodeAt(i) === 10) starts.push(i + 1);
  }
  return starts;
}

function offsetToLine(lineStarts, offset) {
  let lo = 0;
  let hi = lineStarts.length - 1;
  while (lo <= hi) {
    const mid = (lo + hi) >> 1;
    if (lineStarts[mid] <= offset) lo = mid + 1;
    else hi = mid - 1;
  }
  return Math.max(1, hi + 1);
}

function findMatchingBrace(masked, openIdx) {
  let depth = 0;
  for (let i = openIdx; i < masked.length; i++) {
    const ch = masked[i];
    if (ch === "{") depth++;
    else if (ch === "}") {
      depth--;
      if (depth === 0) return i;
    }
  }
  return masked.length - 1;
}

function findStatementEnd(masked, startIdx) {
  let pDepth = 0;
  let bDepth = 0;
  let sDepth = 0;
  for (let i = startIdx; i < masked.length; i++) {
    const ch = masked[i];
    if (ch === "(") pDepth++;
    else if (ch === ")") pDepth = Math.max(0, pDepth - 1);
    else if (ch === "{") bDepth++;
    else if (ch === "}") bDepth = Math.max(0, bDepth - 1);
    else if (ch === "[") sDepth++;
    else if (ch === "]") sDepth = Math.max(0, sDepth - 1);
    else if (ch === ";" && pDepth === 0 && bDepth === 0 && sDepth === 0) {
      return i;
    }
  }
  return masked.length - 1;
}

function findMatchingParen(masked, openIdx) {
  let depth = 0;
  for (let i = openIdx; i < masked.length; i++) {
    const ch = masked[i];
    if (ch === "(") depth++;
    else if (ch === ")") {
      depth--;
      if (depth === 0) return i;
    }
  }
  return -1;
}

function findTypeAliasEnd(masked, startIdx) {
  let pDepth = 0;
  let bDepth = 0;
  let sDepth = 0;
  let aDepth = 0;
  let seenToken = false;
  for (let i = startIdx; i < masked.length; i++) {
    const ch = masked[i];
    if (ch === "(") { pDepth++; seenToken = true; }
    else if (ch === ")") pDepth = Math.max(0, pDepth - 1);
    else if (ch === "{") { bDepth++; seenToken = true; }
    else if (ch === "}") {
      bDepth = Math.max(0, bDepth - 1);
      if (bDepth === 0 && pDepth === 0 && sDepth === 0 && aDepth === 0) {
        const rest = masked.slice(i + 1, i + 40);
        const nextCharMatch = rest.match(/^\s*(\S)/);
        if (!nextCharMatch) return i;
        const nc = nextCharMatch[1];
        if (nc === ";") return i + 1 + rest.indexOf(";");
        if (nc !== "|" && nc !== "&" && nc !== "[" && nc !== "?") return i;
      }
    }
    else if (ch === "[") { sDepth++; seenToken = true; }
    else if (ch === "]") sDepth = Math.max(0, sDepth - 1);
    else if (ch === "<") { aDepth++; seenToken = true; }
    else if (ch === ">" && masked[i - 1] !== "=") aDepth = Math.max(0, aDepth - 1);
    else if (ch === ";" && pDepth === 0 && bDepth === 0 && sDepth === 0 && aDepth === 0) {
      return i;
    } else if (ch === "\n" && seenToken && pDepth === 0 && bDepth === 0 && sDepth === 0 && aDepth === 0) {
      const nextLine = masked.slice(i + 1, i + 60);
      if (/^[ \t]*(?:export|import|interface|type|class|enum|function|const|let|var)\b/.test(nextLine)) {
        return i - 1;
      }
    } else if (!/\s/.test(ch)) {
      seenToken = true;
    }
  }
  return masked.length - 1;
}

// ─── TypeScript Parser ─────────────────────────────────────────

function parseTypeScriptFile(relFile, src) {
  const masked = maskCode(src, false);
  const lineStarts = buildLineStarts(src);
  const rawLines = src.split(/\r?\n/);

  // 1. Imports
  const imports = []; // { localName, importedName, targetRel }
  const dir = path.posix.dirname(relFile);
  const importRe = /import\s+(?:type\s+)?([\s\S]*?)\s+from\s+["']([^"']+)["']/g;
  let im;
  while ((im = importRe.exec(src)) !== null) {
    const spec = im[1].trim();
    const fromPath = im[2];
    if (!fromPath.startsWith(".")) continue;
    let resolved = path.posix.normalize(path.posix.join(dir, fromPath));
    if (resolved.endsWith(".js")) resolved = resolved.slice(0, -3) + ".ts";
    else if (!resolved.endsWith(".ts")) resolved += ".ts";

    const braceMatch = spec.match(/\{([\s\S]*?)\}/);
    if (braceMatch) {
      for (const part of braceMatch[1].split(",")) {
        const cleaned = part.replace(/\btype\s+/g, "").trim();
        if (!cleaned) continue;
        const asMatch = cleaned.match(/^(\w+)\s+as\s+(\w+)$/);
        if (asMatch) {
          imports.push({ importedName: asMatch[1], localName: asMatch[2], targetRel: resolved });
        } else {
          imports.push({ importedName: cleaned, localName: cleaned, targetRel: resolved });
        }
      }
    }
    const defaultPart = spec.replace(/\{[\s\S]*?\}/, "").replace(/,/g, "").trim();
    if (defaultPart && /^\w+$/.test(defaultPart)) {
      imports.push({ importedName: "default", localName: defaultPart, targetRel: resolved });
    }
  }

  const classes = [];
  const symbols = [];

  // 2. Classes & their members
  const classRe = /\bclass\s+([A-Z]\w*)(?:\s+extends\s+([A-Z]\w*))?(?:\s+implements\s+([A-Z]\w*(?:\s*,\s*[A-Z]\w*)*))?[^{]*\{/g;
  let cm;
  while ((cm = classRe.exec(masked)) !== null) {
    const className = cm[1];
    const parents = [];
    if (cm[2]) parents.push(cm[2]);
    if (cm[3]) {
      for (const p of cm[3].split(",")) {
        const clean = p.trim().split(/[\s<]/)[0];
        if (clean) parents.push(clean);
      }
    }
    const openBrace = cm.index + cm[0].length - 1;
    const closeBrace = findMatchingBrace(masked, openBrace);
    const startLine = offsetToLine(lineStarts, cm.index);
    const endLine = offsetToLine(lineStarts, closeBrace);

    const fieldTypes = new Map();
    const classSliceRaw = src.slice(openBrace + 1, closeBrace);

    // Constructor DI parameters: private fooService: FooService
    const ctorMatch = masked.slice(openBrace + 1, closeBrace).match(/\bconstructor\s*\(/);
    if (ctorMatch) {
      const ctorParenStart = openBrace + 1 + ctorMatch.index + ctorMatch[0].length - 1;
      const ctorParenEnd = findMatchingParen(masked, ctorParenStart);
      if (ctorParenEnd !== -1) {
        const paramsText = src.slice(ctorParenStart + 1, ctorParenEnd);
        const paramRe = /(?:private|public|protected|readonly)\s+(?:readonly\s+)?(\w+)\s*:\s*([A-Z]\w*)/g;
        let pm;
        while ((pm = paramRe.exec(paramsText)) !== null) {
          fieldTypes.set(pm[1], pm[2]);
        }
      }
    }

    // Class field declarations: private foo: FooType;
    const fieldRe = /^\s*(?:private|public|protected)?\s*(?:readonly\s+)?(\w+)\s*[!?]?\s*:\s*([A-Z]\w*)/gm;
    let fm;
    while ((fm = fieldRe.exec(classSliceRaw)) !== null) {
      if (!fieldTypes.has(fm[1])) fieldTypes.set(fm[1], fm[2]);
    }

    classes.push({ name: className, parents, startLine, endLine, openBrace, closeBrace, fieldTypes });

    // Scan top-level members inside class body (depth === 0 relative to class)
    let depth = 0;
    let pos = openBrace + 1;
    while (pos < closeBrace) {
      const ch = masked[pos];
      if (ch === "{") {
        depth++;
        pos++;
        continue;
      }
      if (ch === "}") {
        depth = Math.max(0, depth - 1);
        pos++;
        continue;
      }
      if (depth === 0) {
        // Check line start at pos
        const lineEnd = masked.indexOf("\n", pos);
        const endPos = lineEnd === -1 || lineEnd > closeBrace ? closeBrace : lineEnd;
        const lineMasked = masked.slice(pos, endPos);

        // Pattern A: arrow property method (Express controllers): `public sendMessage = async (`
        const arrowMatch = lineMasked.match(
          /^\s*(?:public|private|protected)?\s*(?:readonly\s+)?([a-zA-Z_]\w*)\s*=\s*(?:async\s*)?\(/
        );
        if (arrowMatch) {
          const mName = arrowMatch[1];
          const arrowIdx = masked.indexOf("=>", pos);
          if (arrowIdx !== -1 && arrowIdx < closeBrace) {
            const afterArrow = masked.slice(arrowIdx + 2, closeBrace);
            const firstNonWs = afterArrow.search(/\S/);
            if (firstNonWs !== -1) {
              const bodyStart = arrowIdx + 2 + firstNonWs;
              const bodyEnd =
                masked[bodyStart] === "{"
                  ? findMatchingBrace(masked, bodyStart)
                  : findStatementEnd(masked, bodyStart);
              const sLine = offsetToLine(lineStarts, pos);
              const eLine = offsetToLine(lineStarts, bodyEnd);
              symbols.push({
                id: `${relFile}::${className}.${mName}`,
                lang: "ts",
                file: relFile,
                className,
                name: mName,
                label: `${className}.${mName}`,
                kind: "method",
                startLine: sLine,
                endLine: eLine,
                signature: (rawLines[sLine - 1] || "").trim(),
                bodyStart,
                bodyEnd,
                fieldTypes,
              });
              pos = bodyEnd + 1;
              continue;
            }
          }
        }

        // Pattern B: standard method: `public async sendMessage(`
        const methodMatch = lineMasked.match(
          /^\s*(?:public|private|protected)?\s*(?:static\s+)?(?:async\s+)?(?:get\s+|set\s+)?([a-zA-Z_]\w*)\s*(?:<[^>]*>)?\s*\(/
        );
        if (methodMatch) {
          const mName = methodMatch[1];
          if (!DEF_KEYWORDS.has(mName)) {
            const parenOpen = masked.indexOf("(", pos);
            const parenClose = findMatchingParen(masked, parenOpen);
            if (parenClose !== -1 && parenClose < closeBrace) {
              // Find the opening `{` of the method body (skip return type annotation)
              let k = parenClose + 1;
              let foundBrace = -1;
              let angleDepth = 0;
              let braceSearchLimit = Math.min(closeBrace, parenClose + 400);
              while (k < braceSearchLimit) {
                const c2 = masked[k];
                if (c2 === "<") angleDepth++;
                else if (c2 === ">") angleDepth = Math.max(0, angleDepth - 1);
                else if (c2 === ";" && angleDepth === 0) break;
                else if (c2 === "{" && angleDepth === 0) {
                  // Ensure it's not an object type inside return type `): Promise<{ a: number }> {`
                  // Peek: if preceded by `:` or `=>` or `<`, it might be return type literal; check if after matching `}` there's another `{`
                  const maybeClose = findMatchingBrace(masked, k);
                  const after = masked.slice(maybeClose + 1, Math.min(closeBrace, maybeClose + 40)).trimStart();
                  if (after.startsWith(">") || after.startsWith("|") || after.startsWith("&") || after.startsWith("[")) {
                    k = maybeClose + 1;
                    continue;
                  }
                  foundBrace = k;
                  break;
                }
                k++;
              }
              if (foundBrace !== -1) {
                const bodyEnd = findMatchingBrace(masked, foundBrace);
                const sLine = offsetToLine(lineStarts, pos);
                const eLine = offsetToLine(lineStarts, bodyEnd);
                symbols.push({
                  id: `${relFile}::${className}.${mName}`,
                  lang: "ts",
                  file: relFile,
                  className,
                  name: mName,
                  label: `${className}.${mName}`,
                  kind: "method",
                  startLine: sLine,
                  endLine: eLine,
                  signature: (rawLines[sLine - 1] || "").trim(),
                  bodyStart: foundBrace,
                  bodyEnd,
                  fieldTypes,
                });
                pos = bodyEnd + 1;
                continue;
              }
            }
          }
        }
        pos = endPos + 1;
      } else {
        pos++;
      }
    }
  }

  // 3. Top-level functions, arrow functions (middlewares) & config objects outside any class
  const inAnyClass = (idx) => classes.some((c) => idx >= c.openBrace && idx <= c.closeBrace);
  const existingTopNames = new Set();

  const fnRe = /(?:^|\n)\s*(?:export\s+)?(?:async\s+)?function\s+([a-zA-Z_]\w*)\s*(?:<[^>]*>)?\s*\(/g;
  let fnm;
  while ((fnm = fnRe.exec(masked)) !== null) {
    if (inAnyClass(fnm.index)) continue;
    const fName = fnm[1];
    const parenOpen = masked.indexOf("(", fnm.index);
    const parenClose = findMatchingParen(masked, parenOpen);
    if (parenClose === -1) continue;
    const braceIdx = masked.indexOf("{", parenClose);
    if (braceIdx === -1) continue;
    const bodyEnd = findMatchingBrace(masked, braceIdx);
    const sLine = offsetToLine(lineStarts, fnm.index + (fnm[0].startsWith("\n") ? 1 : 0));
    const eLine = offsetToLine(lineStarts, bodyEnd);
    existingTopNames.add(fName);
    symbols.push({
      id: `${relFile}::${fName}`,
      lang: "ts",
      file: relFile,
      className: null,
      name: fName,
      label: fName,
      kind: "function",
      startLine: sLine,
      endLine: eLine,
      signature: (rawLines[sLine - 1] || "").trim(),
      bodyStart: braceIdx,
      bodyEnd,
      fieldTypes: new Map(),
    });
  }

  // 3b. Top-level exported arrow functions (Express middlewares, helpers): export const foo = (async)? (...) => { ... }
  const topArrowRe = /(?:^|\n)\s*(?:export\s+)?const\s+([a-zA-Z_]\w*)(?:\s*:[^=]+)?\s*=\s*(?:async\s*)?\(/g;
  let am;
  while ((am = topArrowRe.exec(masked)) !== null) {
    if (inAnyClass(am.index)) continue;
    const name = am[1];
    if (existingTopNames.has(name)) continue;
    const parenOpen = masked.indexOf("(", am.index + am[0].length - 1);
    const parenClose = findMatchingParen(masked, parenOpen);
    if (parenClose === -1) continue;
    const tail = masked.slice(parenClose + 1, parenClose + 140);
    const arrowRel = tail.indexOf("=>");
    if (arrowRel === -1) continue;
    const afterArrow = parenClose + 1 + arrowRel + 2;
    const nonWs = masked.slice(afterArrow).search(/\S/);
    if (nonWs === -1) continue;
    const bodyStart = afterArrow + nonWs;
    const bodyEnd =
      masked[bodyStart] === "{"
        ? findMatchingBrace(masked, bodyStart)
        : findStatementEnd(masked, bodyStart);
    const sLine = offsetToLine(lineStarts, am.index + (am[0].startsWith("\n") ? 1 : 0));
    const eLine = offsetToLine(lineStarts, bodyEnd);
    existingTopNames.add(name);
    symbols.push({
      id: `${relFile}::${name}`,
      lang: "ts",
      file: relFile,
      className: null,
      name,
      label: name,
      kind: "middleware",
      startLine: sLine,
      endLine: eLine,
      signature: (rawLines[sLine - 1] || "").trim(),
      bodyStart,
      bodyEnd,
      fieldTypes: new Map(),
    });
  }

  // 3c. Top-level exported config objects / instances (AppDataSource, redis, rateLimiters, etc.)
  const topCfgRe = /(?:^|\n)\s*export\s+const\s+([a-zA-Z_]\w*)\s*=\s*(?:new\s+[A-Z]\w*\s*\(|[a-zA-Z_]\w*\s*\(|\{)/g;
  let cfgm;
  while ((cfgm = topCfgRe.exec(masked)) !== null) {
    if (inAnyClass(cfgm.index)) continue;
    const name = cfgm[1];
    if (existingTopNames.has(name)) continue;
    const startPos = cfgm.index + (cfgm[0].startsWith("\n") ? 1 : 0);
    const endPos = findStatementEnd(masked, cfgm.index + cfgm[0].length - 1);
    const sLine = offsetToLine(lineStarts, startPos);
    const eLine = offsetToLine(lineStarts, endPos);
    // Only index meaningful multi-line configs or config/middleware files
    if (eLine - sLine < 1 && !relFile.includes("/config/") && !relFile.includes("/middlewares/")) continue;
    existingTopNames.add(name);
    symbols.push({
      id: `${relFile}::${name}`,
      lang: "ts",
      file: relFile,
      className: null,
      name,
      label: name,
      kind: "config",
      startLine: sLine,
      endLine: eLine,
      signature: (rawLines[sLine - 1] || "").trim(),
      bodyStart: startPos,
      bodyEnd: endPos,
      fieldTypes: new Map(),
    });
  }

  // 4. Type definitions (interface, type, enum, class) for interactive type tooltip
  const types = [];
  for (const cls of classes) {
    types.push({
      name: cls.name,
      kind: "class",
      lang: "ts",
      file: relFile,
      startLine: cls.startLine,
      endLine: cls.endLine,
    });
  }

  const ifaceRe = /(?:^|\n)[ \t]*(?:export\s+)?interface\s+([A-Z]\w*)[^{;]*\{/g;
  let tm;
  while ((tm = ifaceRe.exec(masked)) !== null) {
    const startOff = tm.index + (tm[0].startsWith("\n") ? 1 : 0);
    if (inAnyClass(startOff)) continue;
    const openBrace = tm.index + tm[0].length - 1;
    const closeBrace = findMatchingBrace(masked, openBrace);
    types.push({
      name: tm[1],
      kind: "interface",
      lang: "ts",
      file: relFile,
      startLine: offsetToLine(lineStarts, startOff),
      endLine: offsetToLine(lineStarts, closeBrace),
    });
  }

  const typeAliasRe = /(?:^|\n)[ \t]*(?:export\s+)?type\s+([A-Z]\w*)(?:\s*<[^>]*>)?\s*=/g;
  while ((tm = typeAliasRe.exec(masked)) !== null) {
    const startOff = tm.index + (tm[0].startsWith("\n") ? 1 : 0);
    if (inAnyClass(startOff)) continue;
    const eqEnd = tm.index + tm[0].length;
    const endOff = findTypeAliasEnd(masked, eqEnd);
    types.push({
      name: tm[1],
      kind: "type",
      lang: "ts",
      file: relFile,
      startLine: offsetToLine(lineStarts, startOff),
      endLine: offsetToLine(lineStarts, endOff),
    });
  }

  const enumRe = /(?:^|\n)[ \t]*(?:export\s+)?(?:const\s+)?enum\s+([A-Z]\w*)\s*\{/g;
  while ((tm = enumRe.exec(masked)) !== null) {
    const startOff = tm.index + (tm[0].startsWith("\n") ? 1 : 0);
    if (inAnyClass(startOff)) continue;
    const openBrace = tm.index + tm[0].length - 1;
    const closeBrace = findMatchingBrace(masked, openBrace);
    types.push({
      name: tm[1],
      kind: "enum",
      lang: "ts",
      file: relFile,
      startLine: offsetToLine(lineStarts, startOff),
      endLine: offsetToLine(lineStarts, closeBrace),
    });
  }

  return { file: relFile, lang: "ts", src, masked, lineStarts, rawLines, imports, classes, symbols, types, blocHandlers: new Map() };
}

// ─── Dart Parser ───────────────────────────────────────────────

function parseDartFile(relFile, src) {
  const masked = maskCode(src, true);
  const lineStarts = buildLineStarts(src);
  const rawLines = src.split(/\r?\n/);

  // 1. Imports & Dart `part` files (so part files like conversation_state.dart count as same library)
  const imports = [];
  const dir = path.posix.dirname(relFile);
  const importRe = /(?:import|part(?:\s+of)?)\s+['"]([^'"]+)['"]/g;
  let im;
  while ((im = importRe.exec(src)) !== null) {
    const uri = im[1];
    if (uri.startsWith("package:roomee/")) {
      imports.push({ targetRel: "lib/" + uri.slice("package:roomee/".length) });
    } else if (!uri.includes(":")) {
      imports.push({ targetRel: path.posix.normalize(path.posix.join(dir, uri)) });
    }
  }

  const classes = [];
  const symbols = [];
  const blocHandlers = new Map(); // EventType -> symbolId

  // 2. Classes (include Dart private classes like _ChatComposerState)
  const classRe = /\b(?:abstract\s+|sealed\s+|base\s+|final\s+)?class\s+(_?[A-Z]\w*)([^{;]*)\{/g;
  let cm;
  while ((cm = classRe.exec(masked)) !== null) {
    const className = cm[1];
    const headerTail = cm[2] || "";
    const parents = [];
    const extMatch = headerTail.match(/\bextends\s+([A-Z]\w*)/);
    if (extMatch) parents.push(extMatch[1]);
    const implMatch = headerTail.match(/\bimplements\s+([A-Z]\w*(?:<[^>]+>)?(?:\s*,\s*[A-Z]\w*(?:<[^>]+>)?)*)/);
    if (implMatch) {
      for (const p of implMatch[1].split(",")) {
        const clean = p.trim().split(/[\s<]/)[0];
        if (clean) parents.push(clean);
      }
    }
    const openBrace = cm.index + cm[0].length - 1;
    const closeBrace = findMatchingBrace(masked, openBrace);
    const startLine = offsetToLine(lineStarts, cm.index);
    const endLine = offsetToLine(lineStarts, closeBrace);

    const fieldTypes = new Map();
    // Inherit `state` type for Flutter Bloc<Event, State> and Cubit<State>
    const blocStateMatch = headerTail.match(/\bextends\s+Bloc\s*<[^,>]+,\s*([A-Z]\w*)/);
    if (blocStateMatch) fieldTypes.set("state", blocStateMatch[1]);
    const cubitStateMatch = headerTail.match(/\bextends\s+Cubit\s*<\s*([A-Z]\w*)/);
    if (cubitStateMatch) fieldTypes.set("state", cubitStateMatch[1]);

    const classRaw = src.slice(openBrace + 1, closeBrace);
    const fieldRe = /^\s*(?:late\s+)?(?:final\s+)?([A-Z]\w*)(?:<[^>]+>)?\??\s+(_?[a-z]\w*)\s*[;=]/gm;
    let fm;
    while ((fm = fieldRe.exec(classRaw)) !== null) {
      fieldTypes.set(fm[2], fm[1]);
    }

    // Detect BLoC event registrations inside class: on<SomeEvent>(_handler)
    const onRe = /\bon<\s*([A-Z]\w*)\s*>\s*\(\s*(_?[a-zA-Z]\w*)/g;
    let om;
    while ((om = onRe.exec(classRaw)) !== null) {
      blocHandlers.set(om[1], `${relFile}::${className}.${om[2]}`);
    }

    classes.push({ name: className, parents, startLine, endLine, openBrace, closeBrace, fieldTypes });

    // Scan methods at depth 0 inside class
    let depth = 0;
    let pos = openBrace + 1;
    while (pos < closeBrace) {
      const ch = masked[pos];
      if (ch === "{") {
        depth++;
        pos++;
        continue;
      }
      if (ch === "}") {
        depth = Math.max(0, depth - 1);
        pos++;
        continue;
      }
      if (depth === 0) {
        const lineEnd = masked.indexOf("\n", pos);
        const endPos = lineEnd === -1 || lineEnd > closeBrace ? closeBrace : lineEnd;
        const lineMasked = masked.slice(pos, endPos);

        // Dart method header (supports return types, generics, static, async, block {} or => ;)
        const mMatch = lineMasked.match(
          /^\s*(?:static\s+)?(?:[\w<>?,\s]+\s+)?(_?[a-zA-Z]\w*)\s*(?:<[^>]*>)?\s*\(/
        );
        if (mMatch) {
          const mName = mMatch[1];
          if (
            !DEF_KEYWORDS.has(mName) &&
            mName !== className &&
            !lineMasked.trimStart().startsWith("@") &&
            !lineMasked.trimStart().startsWith("return ")
          ) {
            const parenOpen = masked.indexOf("(", pos);
            const parenClose = findMatchingParen(masked, parenOpen);
            if (parenClose !== -1 && parenClose < closeBrace) {
              const tail = masked.slice(parenClose + 1, Math.min(closeBrace, parenClose + 60));
              const bodyMatch = tail.match(/^\s*(?:async\s*\*?\s*|sync\s*\*\s*)?(\{|=>)/);
              if (bodyMatch) {
                const tokenOffset = parenClose + 1 + bodyMatch.index + bodyMatch[0].length - bodyMatch[1].length;
                const bodyStart = tokenOffset;
                const bodyEnd =
                  bodyMatch[1] === "{"
                    ? findMatchingBrace(masked, bodyStart)
                    : findStatementEnd(masked, bodyStart + 2);
                const sLine = offsetToLine(lineStarts, pos);
                const eLine = offsetToLine(lineStarts, bodyEnd);
                symbols.push({
                  id: `${relFile}::${className}.${mName}`,
                  lang: "dart",
                  file: relFile,
                  className,
                  name: mName,
                  label: `${className}.${mName}`,
                  kind: "method",
                  startLine: sLine,
                  endLine: eLine,
                  signature: (rawLines[sLine - 1] || "").trim(),
                  bodyStart,
                  bodyEnd,
                  fieldTypes,
                });
                pos = bodyEnd + 1;
                continue;
              }
            }
          }
        }
        pos = endPos + 1;
      } else {
        pos++;
      }
    }
  }

  // 3. Top-level Dart functions (main(), createAppRouter(), permissionRedirect(), etc.)
  const inAnyDartClass = (idx) => classes.some((c) => idx >= c.openBrace && idx <= c.closeBrace);
  const dartTopFnRe = /(?:^|\n)(?:Future<[^>]+>|[\w<>?]+)\s+(_?[a-zA-Z]\w*)\s*(?:<[^>]*>)?\s*\(/g;
  let dfm;
  while ((dfm = dartTopFnRe.exec(masked)) !== null) {
    const startOffset = dfm.index + (dfm[0].startsWith("\n") ? 1 : 0);
    if (inAnyDartClass(startOffset)) continue;
    const fName = dfm[1];
    if (IGNORE_CALL_NAMES.has(fName)) continue;
    const parenOpen = masked.indexOf("(", startOffset);
    const parenClose = findMatchingParen(masked, parenOpen);
    if (parenClose === -1) continue;
    const tail = masked.slice(parenClose + 1, parenClose + 60);
    const bodyMatch = tail.match(/^\s*(?:async\s*\*?\s*|sync\s*\*\s*)?(\{|=>)/);
    if (!bodyMatch) continue;
    const bodyStart = parenClose + 1 + bodyMatch.index + bodyMatch[0].length - bodyMatch[1].length;
    const bodyEnd =
      bodyMatch[1] === "{"
        ? findMatchingBrace(masked, bodyStart)
        : findStatementEnd(masked, bodyStart + 2);
    const sLine = offsetToLine(lineStarts, startOffset);
    const eLine = offsetToLine(lineStarts, bodyEnd);
    symbols.push({
      id: `${relFile}::${fName}`,
      lang: "dart",
      file: relFile,
      className: null,
      name: fName,
      label: fName,
      kind: "function",
      startLine: sLine,
      endLine: eLine,
      signature: (rawLines[sLine - 1] || "").trim(),
      bodyStart,
      bodyEnd,
      fieldTypes: new Map(),
    });
  }

  // 4. Dart type definitions (class, enum, mixin, typedef) for interactive type tooltip
  const types = [];
  for (const cls of classes) {
    types.push({
      name: cls.name,
      kind: "class",
      lang: "dart",
      file: relFile,
      startLine: cls.startLine,
      endLine: cls.endLine,
    });
  }

  const dartEnumRe = /(?:^|\n)[ \t]*enum\s+(_?[A-Z]\w*)[^{;]*\{/g;
  let dtm;
  while ((dtm = dartEnumRe.exec(masked)) !== null) {
    const startOff = dtm.index + (dtm[0].startsWith("\n") ? 1 : 0);
    if (inAnyDartClass(startOff)) continue;
    const openBrace = dtm.index + dtm[0].length - 1;
    const closeBrace = findMatchingBrace(masked, openBrace);
    types.push({
      name: dtm[1],
      kind: "enum",
      lang: "dart",
      file: relFile,
      startLine: offsetToLine(lineStarts, startOff),
      endLine: offsetToLine(lineStarts, closeBrace),
    });
  }

  const dartMixinRe = /(?:^|\n)[ \t]*(?:base\s+)?mixin\s+(_?[A-Z]\w*)[^{;]*\{/g;
  while ((dtm = dartMixinRe.exec(masked)) !== null) {
    const startOff = dtm.index + (dtm[0].startsWith("\n") ? 1 : 0);
    if (inAnyDartClass(startOff)) continue;
    const openBrace = dtm.index + dtm[0].length - 1;
    const closeBrace = findMatchingBrace(masked, openBrace);
    types.push({
      name: dtm[1],
      kind: "mixin",
      lang: "dart",
      file: relFile,
      startLine: offsetToLine(lineStarts, startOff),
      endLine: offsetToLine(lineStarts, closeBrace),
    });
  }

  const dartTypedefRe = /(?:^|\n)[ \t]*typedef\s+(_?[A-Z]\w*)[^;]*;/g;
  while ((dtm = dartTypedefRe.exec(masked)) !== null) {
    const startOff = dtm.index + (dtm[0].startsWith("\n") ? 1 : 0);
    if (inAnyDartClass(startOff)) continue;
    const endOff = dtm.index + dtm[0].length - 1;
    types.push({
      name: dtm[1],
      kind: "typedef",
      lang: "dart",
      file: relFile,
      startLine: offsetToLine(lineStarts, startOff),
      endLine: offsetToLine(lineStarts, endOff),
    });
  }

  return { file: relFile, lang: "dart", src, masked, lineStarts, rawLines, imports, classes, symbols, types, blocHandlers };
}

// ─── Reference Resolution across Workspace ─────────────────────

export class CodebaseAnalyzer {
  constructor(repoRoot) {
    this.repoRoot = repoRoot;
    this.cache = null;
  }

  invalidate() {
    this.cache = null;
  }

  buildIndex() {
    if (this.cache) return this.cache;

    const tsRoot = path.join(this.repoRoot, "_backend", "src");
    const dartRoot = path.join(this.repoRoot, "lib");

    const tsFiles = walkFiles(tsRoot, [".ts"]);
    const dartFiles = walkFiles(dartRoot, [".dart"]);

    const parsedFiles = new Map();
    const symbolsById = new Map();
    const classMethods = new Map(); // className -> Map<methodName, symbol[]>
    const interfaceImpls = new Map(); // parentOrInterface -> Set<childClassName>
    const topLevelByFile = new Map(); // relFile -> Map<fnName, symbol>
    const globalBlocHandlers = new Map(); // EventType -> symbolId
    const typesByName = new Map(); // TypeName -> TypeDef[]

    const registerParsed = (parsed) => {
      parsedFiles.set(parsed.file, parsed);
      for (const td of parsed.types || []) {
        if (!typesByName.has(td.name)) typesByName.set(td.name, []);
        typesByName.get(td.name).push(td);
      }
      for (const cls of parsed.classes) {
        for (const p of cls.parents || []) {
          if (!interfaceImpls.has(p)) interfaceImpls.set(p, new Set());
          interfaceImpls.get(p).add(cls.name);
        }
      }
      for (const [ev, symId] of parsed.blocHandlers.entries()) {
        globalBlocHandlers.set(ev, symId);
      }
      for (const sym of parsed.symbols) {
        // Also extract local/nested functions declared inside this function's body
        const nestedSyms = extractNestedFunctions(parsed, sym);
        sym.nestedByName = new Map();
        for (const ns of nestedSyms) {
          sym.nestedByName.set(ns.name, ns);
          symbolsById.set(ns.id, ns);
        }
        symbolsById.set(sym.id, sym);
        if (sym.className) {
          if (!classMethods.has(sym.className)) classMethods.set(sym.className, new Map());
          const mMap = classMethods.get(sym.className);
          if (!mMap.has(sym.name)) mMap.set(sym.name, []);
          mMap.get(sym.name).push(sym);
        } else {
          if (!topLevelByFile.has(parsed.file)) topLevelByFile.set(parsed.file, new Map());
          topLevelByFile.get(parsed.file).set(sym.name, sym);
        }
      }
      // Append nested symbols so they also get outgoing/incoming resolved
      for (const sym of [...parsed.symbols]) {
        if (sym.nestedByName?.size) {
          for (const ns of sym.nestedByName.values()) {
            parsed.symbols.push(ns);
          }
        }
      }
    };

    for (const abs of tsFiles) {
      const rel = path.relative(this.repoRoot, abs).replace(/\\/g, "/");
      try {
        registerParsed(parseTypeScriptFile(rel, fs.readFileSync(abs, "utf8")));
      } catch {
        // Ignore unparseable edge file
      }
    }

    for (const abs of dartFiles) {
      const rel = path.relative(this.repoRoot, abs).replace(/\\/g, "/");
      try {
        registerParsed(parseDartFile(rel, fs.readFileSync(abs, "utf8")));
      } catch {
        // Ignore unparseable edge file
      }
    }

    // Resolve outgoing & incoming references
    const outgoingById = new Map();
    const incomingById = new Map();
    for (const id of symbolsById.keys()) {
      outgoingById.set(id, []);
      incomingById.set(id, []);
    }

    const pickBestMethod = (candidates, preferredFiles) => {
      if (!candidates || candidates.length === 0) return null;
      if (candidates.length === 1) return candidates[0];
      const byImport = candidates.find((c) => preferredFiles.has(c.file));
      return byImport || candidates[0];
    };

    const resolveClassMethod = (typeName, methodName, preferredFiles) => {
      const direct = pickBestMethod(classMethods.get(typeName)?.get(methodName), preferredFiles);
      if (direct) return direct;
      const impls = interfaceImpls.get(typeName);
      if (impls) {
        for (const implClass of impls) {
          const hit = pickBestMethod(classMethods.get(implClass)?.get(methodName), preferredFiles);
          if (hit) return hit;
        }
      }
      return null;
    };

    const localTypesBySymId = new Map();

    for (const parsed of parsedFiles.values()) {
      const importedFiles = new Set(parsed.imports.map((i) => i.targetRel));
      const importByLocal = new Map();
      for (const imp of parsed.imports) {
        if (imp.localName) importByLocal.set(imp.localName, imp);
      }

      for (const sym of parsed.symbols) {
        const bodyMasked = parsed.masked.slice(sym.bodyStart, sym.bodyEnd + 1);
        const bodyRaw = parsed.src.slice(sym.bodyStart, sym.bodyEnd + 1);
        const seenKey = new Set();

        // Build local variable type table: parent closure locals + class fields + `state` + typed params + local vars
        const inheritedTypes = sym.parentId ? localTypesBySymId.get(sym.parentId) : null;
        const localTypes = buildLocalTypeMap(parsed, sym, bodyRaw, inheritedTypes);
        localTypesBySymId.set(sym.id, localTypes);

        const addRef = (offsetInBody, callText, mechanism, targetSym) => {
          if (!targetSym || targetSym.id === sym.id) return;
          const absOffset = sym.bodyStart + offsetInBody;
          const line = offsetToLine(parsed.lineStarts, absOffset);
          // Skip self-declaration line of a nested function
          if (targetSym.kind === "nested" && line === targetSym.startLine) return;
          const key = `${line}::${targetSym.id}`;
          if (seenKey.has(key)) return;
          seenKey.add(key);

          const rawLine = (parsed.rawLines[line - 1] || "").trim();
          const callArgs = extractCallArgsAt(parsed, absOffset, callText.length);
          outgoingById.get(sym.id).push({
            line,
            callText,
            lineText: rawLine,
            mechanism,
            callArgs,
            targetId: targetSym.id,
            targetLabel: targetSym.label,
            targetFile: targetSym.file,
            targetLine: targetSym.startLine,
          });
          incomingById.get(targetSym.id).push({
            line,
            callText,
            lineText: rawLine,
            mechanism,
            sourceId: sym.id,
            sourceLabel: sym.label,
            sourceFile: sym.file,
            sourceLine: sym.startLine,
          });
        };

        if (parsed.lang === "ts") {
          // 1. this.field.method(  OR  this.field.handler (supports multiline chaining)
          const diRe = /\bthis\.(\w+)\s*\.\s*(\w+)\b/g;
          let m;
          while ((m = diRe.exec(bodyMasked)) !== null) {
            const [, field, method] = m;
            if (IGNORE_CALL_NAMES.has(method)) continue;
            const fieldType = sym.fieldTypes.get(field);
            if (!fieldType) continue;
            const target = resolveClassMethod(fieldType, method, importedFiles);
            if (target) {
              const after = bodyMasked.slice(m.index + m[0].length, m.index + m[0].length + 4).trimStart();
              const mech = after.startsWith("(") ? "di" : "route";
              addRef(m.index, `this.${field}.${method}`, mech, target);
            }
          }

          // 1b. localVar.method( / param.method( (e.g. realtimeService.setServer, mailWorker.start)
          const localCallRe = /(?<![.\w])([a-z_]\w*)\s*\??\.\s*(\w+)\s*\(/g;
          while ((m = localCallRe.exec(bodyMasked)) !== null) {
            const [, varName, method] = m;
            if (varName === "this" || IGNORE_CALL_NAMES.has(method)) continue;
            const varType = localTypes.get(varName);
            if (!varType) continue;
            const target = resolveClassMethod(varType, method, importedFiles);
            if (target) addRef(m.index, `${varName}.${method}()`, "direct", target);
          }

          // 2. this.method(
          const selfRe = /\bthis\.(\w+)\s*\(/g;
          while ((m = selfRe.exec(bodyMasked)) !== null) {
            const method = m[1];
            if (!sym.className || IGNORE_CALL_NAMES.has(method)) continue;
            const target = symbolsById.get(`${parsed.file}::${sym.className}.${method}`);
            if (target) addRef(m.index, `this.${method}()`, "direct", target);
          }

          // 3. ClassName.staticMethod(
          const staticRe = /\b([A-Z]\w*)\.(\w+)\s*\(/g;
          while ((m = staticRe.exec(bodyMasked)) !== null) {
            const [, cls, method] = m;
            if (IGNORE_CALL_NAMES.has(cls) || IGNORE_CALL_NAMES.has(method)) continue;
            const target = pickBestMethod(classMethods.get(cls)?.get(method), importedFiles);
            if (target) addRef(m.index, `${cls}.${method}()`, "static", target);
          }

          // 4. Nested local function call, same-file function, or imported function call: foo(
          const fnCallRe = /(?<![.\w])([a-zA-Z_]\w*)\s*\(/g;
          while ((m = fnCallRe.exec(bodyMasked)) !== null) {
            const name = m[1];
            if (IGNORE_CALL_NAMES.has(name)) continue;
            const nestedFn = sym.nestedByName?.get(name);
            if (nestedFn) {
              addRef(m.index, `${name}()`, "nested", nestedFn);
              continue;
            }
            const sameFileFn = topLevelByFile.get(parsed.file)?.get(name);
            if (sameFileFn) {
              addRef(m.index, `${name}()`, "direct", sameFileFn);
              continue;
            }
            const imp = importByLocal.get(name);
            if (imp) {
              const target = topLevelByFile.get(imp.targetRel)?.get(imp.importedName);
              if (target) addRef(m.index, `${name}()`, "direct", target);
            }
          }

          // 5. Imported middleware/config symbol passed as identifier (e.g. app.use(i18nMiddleware), AppDataSource.initialize)
          for (const [localName, imp] of importByLocal.entries()) {
            const target = topLevelByFile.get(imp.targetRel)?.get(imp.importedName);
            if (!target) continue;
            const idRe = new RegExp(`(?<![.\\w])${localName}(?![\\w(])`, "g");
            let im2;
            while ((im2 = idRe.exec(bodyMasked)) !== null) {
              addRef(im2.index, localName, target.kind === "config" ? "config" : "route", target);
            }
          }
        } else {
          // Dart references
          // 1. field / state / param / localVar .method( (supports multiline chaining, copyWith(...).foo(), & interface -> impl)
          const diRe = /(?<![.\w])(_?[a-z]\w*)\s*[?!]?\.\s*(\w+)\s*\(/g;
          let m;
          while ((m = diRe.exec(bodyMasked)) !== null) {
            const [, varName, method] = m;
            const varType = localTypes.get(varName);
            if (!varType) continue;
            const mech = sym.fieldTypes.has(varName) && varName !== "state" ? "di" : "direct";
            if (!IGNORE_CALL_NAMES.has(method)) {
              const target = resolveClassMethod(varType, method, importedFiles);
              if (target) addRef(m.index, `${varName}.${method}()`, mech, target);
            }
            // Follow fluent same-type method chains such as `state.copyWith(...).mergeMessages(...)`
            let parenOpen = m.index + m[0].length - 1;
            let chainGuard = 0;
            while (parenOpen !== -1 && chainGuard++ < 4) {
              const parenClose = findMatchingParen(bodyMasked, parenOpen);
              if (parenClose === -1) break;
              const after = bodyMasked.slice(parenClose + 1, parenClose + 60);
              const nextMatch = after.match(/^\s*[?!]?\.\s*(\w+)\s*\(/);
              if (!nextMatch) break;
              const nextMethod = nextMatch[1];
              const nonWsIdx = nextMatch[0].search(/\S/);
              const nextOffset = parenClose + 1 + nextMatch.index + (nonWsIdx === -1 ? 0 : nonWsIdx);
              if (!IGNORE_CALL_NAMES.has(nextMethod)) {
                const nextTarget = resolveClassMethod(varType, nextMethod, importedFiles);
                if (nextTarget) addRef(nextOffset, `.${nextMethod}()`, mech, nextTarget);
              }
              parenOpen = parenClose + 1 + nextMatch.index + nextMatch[0].length - 1;
            }
          }

          // 2. BLoC event dispatch: add(SomeEvent(  or  add(const SomeEvent(
          const blocEvRe = /\badd\s*\(\s*(?:const\s+)?([A-Z]\w*)\s*\(/g;
          while ((m = blocEvRe.exec(bodyMasked)) !== null) {
            const evName = m[1];
            const handlerId = parsed.blocHandlers.get(evName) || globalBlocHandlers.get(evName);
            const target = handlerId ? symbolsById.get(handlerId) : null;
            if (target) addRef(m.index, `add(${evName})`, "bloc_event", target);
          }

          // 3. Nested local function OR same-class method call: _method( / withEmoji(
          const selfRe = /(?<![.\w])(_?[a-z]\w*)\s*\(/g;
          while ((m = selfRe.exec(bodyMasked)) !== null) {
            const method = m[1];
            if (IGNORE_CALL_NAMES.has(method)) continue;
            const nestedFn = sym.nestedByName?.get(method);
            if (nestedFn) {
              addRef(m.index, `${method}()`, "nested", nestedFn);
              continue;
            }
            if (!sym.className) continue;
            const target = symbolsById.get(`${parsed.file}::${sym.className}.${method}`);
            if (target) addRef(m.index, `${method}()`, "direct", target);
          }

          // 4. ClassName.staticMethod(
          const staticRe = /\b([A-Z]\w*)\.(\w+)\s*\(/g;
          while ((m = staticRe.exec(bodyMasked)) !== null) {
            const [, cls, method] = m;
            if (IGNORE_CALL_NAMES.has(cls) || IGNORE_CALL_NAMES.has(method)) continue;
            const target = pickBestMethod(classMethods.get(cls)?.get(method), importedFiles);
            if (target) addRef(m.index, `${cls}.${method}()`, "static", target);
          }

          // 5. Same-file or imported top-level Dart function call (e.g. createAppRouter, enforcePermissionChange)
          const topCallRe = /(?<![.\w])(_?[a-zA-Z]\w*)\s*\(/g;
          while ((m = topCallRe.exec(bodyMasked)) !== null) {
            const name = m[1];
            if (IGNORE_CALL_NAMES.has(name)) continue;
            const localTop = topLevelByFile.get(parsed.file)?.get(name);
            if (localTop) {
              addRef(m.index, `${name}()`, "direct", localTop);
              continue;
            }
            for (const impFile of importedFiles) {
              const hit = topLevelByFile.get(impFile)?.get(name);
              if (hit) {
                addRef(m.index, `${name}()`, "direct", hit);
                break;
              }
            }
          }
        }
      }
    }

    // Build compact file tree summary
    const filesSummary = [];
    for (const parsed of parsedFiles.values()) {
      if (parsed.symbols.length === 0) continue;
      filesSummary.push({
        file: parsed.file,
        lang: parsed.lang,
        symbols: parsed.symbols
          .filter((s) => s.kind !== "nested")
          .map((s) => ({
            id: s.id,
            name: s.name,
            className: s.className,
            label: s.label,
            kind: s.kind,
            startLine: s.startLine,
            endLine: s.endLine,
            outCount: outgoingById.get(s.id)?.length || 0,
            inCount: incomingById.get(s.id)?.length || 0,
          })),
      });
    }
    filesSummary.sort((a, b) => a.file.localeCompare(b.file));

    this.cache = {
      parsedFiles,
      symbolsById,
      outgoingById,
      incomingById,
      typesByName,
      typeNames: [...typesByName.keys()].sort(),
      filesSummary,
      stats: {
        fileCount: parsedFiles.size,
        symbolCount: symbolsById.size,
        typeCount: typesByName.size,
        tsFiles: tsFiles.length,
        dartFiles: dartFiles.length,
      },
    };
    return this.cache;
  }

  getTypeDetail(name, fromFile = "", targetFile = "") {
    const idx = this.buildIndex();
    const candidates = idx.typesByName.get(name);
    if (!candidates || candidates.length === 0) return null;

    let chosen = null;
    if (targetFile) {
      chosen = candidates.find((c) => c.file === targetFile) || null;
    }
    if (!chosen && fromFile) {
      const fromParsed = idx.parsedFiles.get(fromFile);
      const fromLang = fromParsed?.lang || (fromFile.endsWith(".dart") ? "dart" : "ts");
      const importedSet = new Set((fromParsed?.imports || []).map((i) => i.targetRel));
      // Priority: 1) same file, 2) imported/part file, 3) same language, 4) first candidate
      chosen =
        candidates.find((c) => c.file === fromFile) ||
        candidates.find((c) => importedSet.has(c.file)) ||
        candidates.find((c) => c.lang === fromLang) ||
        candidates[0];
    }
    if (!chosen) chosen = candidates[0];

    const parsed = idx.parsedFiles.get(chosen.file);
    if (!parsed) return null;

    // Include immediately preceding doc comments (/** ... */, /// ..., or decorators like @immutable / @Entity)
    let startLine = chosen.startLine;
    let lookback = 0;
    while (startLine > 1 && lookback < 8) {
      const prev = (parsed.rawLines[startLine - 2] || "").trim();
      if (
        prev.startsWith("///") ||
        prev.startsWith("/**") ||
        prev.startsWith("*") ||
        prev.startsWith("*/") ||
        prev.startsWith("@")
      ) {
        startLine--;
        lookback++;
      } else {
        break;
      }
    }

    const MAX_LINES = 140;
    const totalLines = chosen.endLine - startLine + 1;
    const endLine = totalLines > MAX_LINES ? startLine + MAX_LINES - 1 : chosen.endLine;
    const lines = [];
    for (let n = startLine; n <= endLine; n++) {
      lines.push({ n, text: parsed.rawLines[n - 1] ?? "" });
    }

    // For Zod inferred DTOs (`type X = z.infer<typeof fooSchema>`), also include the schema definition from same file
    if (chosen.kind === "type" && chosen.lang === "ts") {
      const aliasText = lines.map((l) => l.text).join("\n");
      const zodMatch = aliasText.match(/\bz\.infer\s*<\s*typeof\s+([a-zA-Z_]\w*)\s*>/);
      if (zodMatch) {
        const schemaName = zodMatch[1];
        const schemaRe = new RegExp(`(?:^|\\n)[ \\t]*(?:export\\s+)?const\\s+${schemaName}\\b[^=]*=`);
        const sm = schemaRe.exec(parsed.masked);
        if (sm) {
          const sOff = sm.index + (sm[0].startsWith("\n") ? 1 : 0);
          const eOff = findStatementEnd(parsed.masked, sm.index + sm[0].length);
          const sStart = offsetToLine(parsed.lineStarts, sOff);
          const sEnd = Math.min(offsetToLine(parsed.lineStarts, eOff), sStart + 50);
          if (sStart !== startLine) {
            lines.push({ n: "", text: "" });
            for (let n = sStart; n <= sEnd; n++) {
              lines.push({ n, text: parsed.rawLines[n - 1] ?? "" });
            }
          }
        }
      }
    }

    return {
      name: chosen.name,
      kind: chosen.kind,
      lang: chosen.lang,
      file: chosen.file,
      absPath: path.resolve(this.repoRoot, chosen.file),
      startLine,
      endLine: chosen.endLine,
      shownEndLine: endLine,
      truncated: endLine < chosen.endLine,
      totalLines,
      lines,
      alternatives: candidates.map((c) => ({
        file: c.file,
        kind: c.kind,
        startLine: c.startLine,
      })),
    };
  }

  search(query, limit = 30) {
    const idx = this.buildIndex();
    const q = (query || "").trim().toLowerCase();
    if (!q) return [];
    const out = [];
    for (const sym of idx.symbolsById.values()) {
      const hay = `${sym.label} ${sym.file}`.toLowerCase();
      if (hay.includes(q)) {
        out.push({
          id: sym.id,
          label: sym.label,
          file: sym.file,
          lang: sym.lang,
          startLine: sym.startLine,
          endLine: sym.endLine,
          outCount: idx.outgoingById.get(sym.id)?.length || 0,
          inCount: idx.incomingById.get(sym.id)?.length || 0,
        });
        if (out.length >= limit) break;
      }
    }
    return out;
  }

  getSymbolDetail(id) {
    const idx = this.buildIndex();
    const sym = idx.symbolsById.get(id);
    if (!sym) return null;
    const parsed = idx.parsedFiles.get(sym.file);
    const lines = [];
    for (let n = sym.startLine; n <= sym.endLine; n++) {
      lines.push({ n, text: parsed.rawLines[n - 1] ?? "" });
    }
    const { params, returnType } = extractParamsAndReturn(parsed, sym);
    const autoSteps = extractAutoSteps(parsed, sym);

    // Enrich each outgoing call with target's parsed parameters -> automatic 1-to-1 argument binding!
    const outgoing = (idx.outgoingById.get(sym.id) || []).map((ref) => {
      const targetSym = idx.symbolsById.get(ref.targetId);
      const targetParsed = targetSym ? idx.parsedFiles.get(targetSym.file) : null;
      const targetSig =
        targetSym && targetParsed
          ? extractParamsAndReturn(targetParsed, targetSym)
          : { params: [], returnType: "" };
      const argBindings = matchArgsToParams(ref.callArgs || [], targetSig.params, sym.lang);
      return {
        ...ref,
        targetParams: targetSig.params,
        targetReturnType: targetSig.returnType,
        argBindings,
      };
    });

    return {
      id: sym.id,
      lang: sym.lang,
      file: sym.file,
      absPath: path.resolve(this.repoRoot, sym.file),
      className: sym.className,
      name: sym.name,
      label: sym.label,
      kind: sym.kind,
      startLine: sym.startLine,
      endLine: sym.endLine,
      signature: sym.signature,
      params,
      returnType,
      autoSteps,
      lines,
      outgoing,
      incoming: idx.incomingById.get(sym.id) || [],
    };
  }
}

// ─── Signature, Call-Args & Auto Logic-Step Extraction ────────

function splitTopLevel(str) {
  const parts = [];
  let cur = "";
  let p = 0, b = 0, s = 0, a = 0;
  let inStr = null;
  for (let i = 0; i < str.length; i++) {
    const ch = str[i];
    if (inStr) {
      cur += ch;
      if (ch === "\\" && i + 1 < str.length) {
        cur += str[++i];
        continue;
      }
      if (ch === inStr) inStr = null;
      continue;
    }
    if (ch === "'" || ch === '"' || ch === "`") {
      inStr = ch;
      cur += ch;
      continue;
    }
    if (ch === "(") p++;
    else if (ch === ")") p = Math.max(0, p - 1);
    else if (ch === "{") b++;
    else if (ch === "}") b = Math.max(0, b - 1);
    else if (ch === "[") s++;
    else if (ch === "]") s = Math.max(0, s - 1);
    else if (ch === "<") a++;
    else if (ch === ">" && str[i - 1] !== "=") a = Math.max(0, a - 1);

    if (ch === "," && p === 0 && b === 0 && s === 0 && a === 0) {
      const trimmed = cur.trim();
      if (trimmed) parts.push(trimmed);
      cur = "";
    } else {
      cur += ch;
    }
  }
  const last = cur.trim();
  if (last) parts.push(last);
  return parts;
}

function inferSampleValue(name, type = "") {
  const n = (name || "").toLowerCase();
  const t = (type || "").toLowerCase();
  if (n.includes("email")) return '"minhtuan@roomee.vn"';
  if (n.includes("password")) return '"********"';
  if (n === "tenantid") return '"7a00...0001 (Toàn)"';
  if (n === "userid" || n === "senderid") return '"1a00...0002 (Lan)"';
  if (n === "workspaceid") return '"aa00...000a (Nhà trọ A)"';
  if (n === "listingid") return '"1500...0101 (P.101)"';
  if (n === "conversationid") return '"c000...000c"';
  if (n === "messageid") return '"msg-102"';
  if (n === "clientid") return '"d100...00d1"';
  if (n === "roleid") return '"role-staff-1"';
  if (n.endsWith("id") || n === "id") return '"uuid-..."';
  if (n === "userrole" || n === "role" || n === "senderrole") return '"tenant" | "staff" | "landlord"';
  if (n === "content" || n === "message") return '"Phòng còn không ạ?"';
  if (n === "visibility") return '"all" | "internal"';
  if (n === "seq" || n.endsWith("seq")) return '"102"';
  if (n === "req") return "Express Request { user, params, body }";
  if (n === "res") return "Express Response";
  if (n === "next") return "NextFunction";
  if (n === "manager") return "EntityManager (DB Transaction)";
  if (n === "emit") return "Emitter<State>";
  if (n.includes("isinternal") || n.startsWith("is") || n.startsWith("has") || t === "boolean" || t === "bool") return "false";
  if (t.includes("number") || t === "int" || t === "double") return "1";
  if (t.includes("[]") || t.startsWith("list<")) return "[]";
  if (t.includes("dto") || n === "dto" || n === "input" || n === "data") return `{ ${type || "payload"} }`;
  if (t === "string" || t === "string?") return '"..."';
  return type ? `<${type}>` : "value";
}

function extractParamsAndReturn(parsed, sym) {
  const startOff = parsed.lineStarts[sym.startLine - 1] ?? 0;
  const headerRaw = parsed.src.slice(startOff, Math.min(parsed.src.length, sym.bodyStart));
  const headerMasked = parsed.masked.slice(startOff, Math.min(parsed.masked.length, sym.bodyStart));

  const parenOpen = headerMasked.indexOf("(");
  if (parenOpen === -1) return { params: [], returnType: "" };
  const parenClose = findMatchingParen(headerMasked, parenOpen);
  if (parenClose === -1) return { params: [], returnType: "" };

  const paramsText = headerRaw.slice(parenOpen + 1, parenClose).trim();
  const params = [];

  if (paramsText) {
    // Strip outer Dart named-param braces `{ ... }` or optional `[ ... ]` while preserving items
    const cleaned = paramsText.replace(/\s+/g, " ");
    const rawItems = splitTopLevel(cleaned);

    for (const item of rawItems) {
      let piece = item.trim();
      if (!piece) continue;
      // Handle Dart named group `{ required String content, String? id }`
      if (piece.startsWith("{") && piece.endsWith("}") && parsed.lang === "dart") {
        for (const sub of splitTopLevel(piece.slice(1, -1))) {
          const p = parseSingleParam(sub, "dart", true);
          if (p) params.push(p);
        }
        continue;
      }
      // Handle Dart block starting with `{` inside multi-param list
      if (parsed.lang === "dart" && piece.startsWith("{")) {
        piece = piece.slice(1).trim();
      }
      if (parsed.lang === "dart" && piece.endsWith("}")) {
        piece = piece.slice(0, -1).trim();
      }
      const p = parseSingleParam(piece, parsed.lang, false);
      if (p) params.push(p);
    }
  }

  // Extract return type
  let returnType = "";
  if (parsed.lang === "ts") {
    const afterParen = headerRaw.slice(parenClose + 1).replace(/=>[\s\S]*$/, "").trim();
    const m = afterParen.match(/^:\s*([\s\S]+)$/);
    if (m) returnType = m[1].replace(/\s+/g, " ").trim();
  } else {
    const beforeParen = headerRaw.slice(0, parenOpen).trim();
    const m = beforeParen.match(/^(?:static\s+)?([\w<>?,\s]+?)\s+_?[a-zA-Z]\w*(?:<[^>]*>)?$/);
    if (m) returnType = m[1].replace(/\s+/g, " ").trim();
  }

  return { params, returnType };
}

function parseSingleParam(raw, lang, isNamed) {
  const s = raw.replace(/\s+/g, " ").trim();
  if (!s) return null;

  if (lang === "ts") {
    // Handle `name?: Type = default`
    const eqIdx = s.indexOf("=");
    const defaultVal = eqIdx !== -1 ? s.slice(eqIdx + 1).trim() : null;
    const left = (eqIdx !== -1 ? s.slice(0, eqIdx) : s).trim();
    const colonIdx = left.indexOf(":");
    const rawName = (colonIdx !== -1 ? left.slice(0, colonIdx) : left)
      .replace(/^(?:private|public|protected|readonly)\s+/g, "")
      .trim();
    const optional = rawName.endsWith("?") || defaultVal !== null;
    const name = rawName.replace(/\?$/, "").trim();
    const type = colonIdx !== -1 ? left.slice(colonIdx + 1).trim() : "";
    if (!name) return null;
    return {
      name,
      type: type.length > 60 ? type.slice(0, 57) + "..." : type,
      optional,
      defaultVal,
      sample: defaultVal || inferSampleValue(name, type),
    };
  } else {
    // Dart: `[required] Type? name [= default]`
    const eqIdx = s.indexOf("=");
    const defaultVal = eqIdx !== -1 ? s.slice(eqIdx + 1).trim() : null;
    const left = (eqIdx !== -1 ? s.slice(0, eqIdx) : s)
      .replace(/^required\s+/, "")
      .replace(/^this\./, "")
      .trim();
    const tokens = left.split(/\s+/);
    const name = tokens[tokens.length - 1]?.replace(/^this\./, "") || "";
    const type = tokens.length > 1 ? tokens.slice(0, -1).join(" ") : "";
    if (!name) return null;
    return {
      name,
      type: type.length > 50 ? type.slice(0, 47) + "..." : type,
      optional: isNamed || type.endsWith("?") || defaultVal !== null,
      defaultVal,
      sample: defaultVal || inferSampleValue(name, type),
    };
  }
}

function extractCallArgsAt(parsed, absOffset, callLen) {
  const searchStart = absOffset + Math.max(1, callLen - 2);
  const window = parsed.masked.slice(searchStart, Math.min(parsed.masked.length, searchStart + 40));
  const relParen = window.indexOf("(");
  if (relParen === -1) return [];
  const parenOpen = searchStart + relParen;
  const parenClose = findMatchingParen(parsed.masked, parenOpen);
  if (parenClose === -1) return [];
  const innerRaw = parsed.src.slice(parenOpen + 1, parenClose).trim();
  if (!innerRaw) return [];
  return splitTopLevel(innerRaw).map((arg) => {
    const compact = arg.replace(/\s+/g, " ").trim();
    return compact.length > 72 ? compact.slice(0, 69) + "..." : compact;
  });
}

function matchArgsToParams(callArgs, targetParams, lang) {
  if (!callArgs.length && !targetParams.length) return [];
  const bindings = [];
  let posIdx = 0;

  for (const rawArg of callArgs) {
    // Dart named argument: `content: message.content`
    const namedMatch = lang === "dart" ? rawArg.match(/^([a-zA-Z_]\w*)\s*:\s*([\s\S]+)$/) : null;
    if (namedMatch) {
      const [, pName, expr] = namedMatch;
      const pInfo = targetParams.find((p) => p.name === pName);
      bindings.push({
        arg: expr.trim(),
        param: pName,
        type: pInfo?.type || "",
        sample: inferSampleValue(pName, pInfo?.type || ""),
      });
    } else {
      const pInfo = targetParams[posIdx++];
      const pName = pInfo?.name || `arg${posIdx}`;
      bindings.push({
        arg: rawArg,
        param: pName,
        type: pInfo?.type || "",
        sample: pInfo?.sample || inferSampleValue(pName, pInfo?.type || ""),
      });
    }
  }
  return bindings;
}

function extractAutoSteps(parsed, sym) {
  const steps = [];
  const startLine = sym.startLine;
  const endLine = sym.endLine;
  let pendingComment = "";

  for (let n = startLine + 1; n <= endLine; n++) {
    const raw = (parsed.rawLines[n - 1] || "").trim();
    if (!raw || raw === "{" || raw === "}" || raw === "});" || raw === ");") {
      if (!raw) pendingComment = "";
      continue;
    }

    if (raw.startsWith("//")) {
      const c = raw.replace(/^\/\/+\s*/, "").trim();
      if (c) pendingComment = pendingComment ? `${pendingComment} ${c}` : c;
      continue;
    }

    let kind = null;
    let title = "";
    let detail = "";

    if (/^if\s*\(/.test(raw)) {
      const cond = raw.replace(/^if\s*\(/, "").replace(/\)\s*\{?.*$/, "").trim();
      kind = "branch";
      title = `Kiểm tra điều kiện: ${cond.slice(0, 48)}${cond.length > 48 ? "..." : ""}`;
      detail = pendingComment || raw;
    } else if (/^throw\s+/.test(raw)) {
      kind = "error";
      title = `Ném lỗi: ${raw.slice(6, 56)}`;
      detail = pendingComment || raw;
    } else if (/^(?:const|let|final|var)\s+/.test(raw) && raw.includes("await ")) {
      const lhs = raw.replace(/^(?:const|let|final|var)\s+/, "").split("=")[0].trim();
      const rhs = (raw.split("=").slice(1).join("=") || "").replace(/\bawait\b/, "").trim();
      kind = "await";
      title = `Lấy / tính ${lhs.slice(0, 32)}`;
      detail = pendingComment || `Chờ kết quả từ ${rhs.slice(0, 80)}`;
    } else if (/^await\s+/.test(raw)) {
      kind = "await";
      title = `Thực thi bất đồng bộ: ${raw.slice(6, 52)}`;
      detail = pendingComment || raw;
    } else if (/^return\b/.test(raw)) {
      kind = "return";
      const val = raw.slice(6).replace(/;$/, "").trim();
      title = val ? `Trả về: ${val.slice(0, 50)}` : "Kết thúc sớm (return)";
      detail = pendingComment || raw;
    } else if (/^(?:CustomResponse\.|emit\(|this\.realtimeService\.|this\.chatQueue\.)/.test(raw)) {
      kind = "effect";
      title = `Tác động ra ngoài: ${raw.slice(0, 52)}`;
      detail = pendingComment || raw;
    }

    if (kind) {
      steps.push({
        kind,
        title,
        detail: detail.length > 140 ? detail.slice(0, 137) + "..." : detail,
        lines: [n, n],
      });
      pendingComment = "";
      if (steps.length >= 14) break;
    } else {
      pendingComment = "";
    }
  }
  return steps;
}

// ─── Nested Local Functions & Local Variable Type Inference ───

function extractNestedFunctions(parsed, parentSym) {
  if (parentSym.kind === "nested" || parentSym.kind === "config") return [];
  const nested = [];
  const seen = new Set();
  const bodyStart = parentSym.bodyStart + 1;
  const bodyEnd = parentSym.bodyEnd;
  if (bodyEnd <= bodyStart) return [];

  const sliceMasked = parsed.masked.slice(bodyStart, bodyEnd);

  if (parsed.lang === "ts") {
    // Pattern 1: const fnName = (async)? (...) => { ... }
    const arrowRe = /(?:^|\n)[ \t]+(?:const|let)\s+([a-zA-Z_]\w*)\s*=\s*(?:async\s*)?\(/g;
    let m;
    while ((m = arrowRe.exec(sliceMasked)) !== null) {
      const name = m[1];
      if (DEF_KEYWORDS.has(name) || seen.has(name)) continue;
      const absStart = bodyStart + m.index + (m[0].startsWith("\n") ? 1 : 0);
      const parenOpen = parsed.masked.indexOf("(", bodyStart + m.index + m[0].length - 1);
      const parenClose = findMatchingParen(parsed.masked, parenOpen);
      if (parenClose === -1 || parenClose >= bodyEnd) continue;
      const tail = parsed.masked.slice(parenClose + 1, Math.min(bodyEnd, parenClose + 120));
      const arrowIdx = tail.indexOf("=>");
      if (arrowIdx === -1) continue;
      const afterArrow = parenClose + 1 + arrowIdx + 2;
      const nonWs = parsed.masked.slice(afterArrow, bodyEnd).search(/\S/);
      if (nonWs === -1) continue;
      const bStart = afterArrow + nonWs;
      const bEnd =
        parsed.masked[bStart] === "{"
          ? findMatchingBrace(parsed.masked, bStart)
          : findStatementEnd(parsed.masked, bStart);
      if (bEnd > bodyEnd) continue;
      const sLine = offsetToLine(parsed.lineStarts, absStart);
      const eLine = offsetToLine(parsed.lineStarts, bEnd);
      seen.add(name);
      nested.push({
        id: `${parsed.file}::${parentSym.label}::${name}`,
        lang: "ts",
        file: parsed.file,
        className: parentSym.className,
        parentId: parentSym.id,
        name,
        label: `${parentSym.label} → ${name}`,
        kind: "nested",
        startLine: sLine,
        endLine: eLine,
        signature: (parsed.rawLines[sLine - 1] || "").trim(),
        bodyStart: bStart,
        bodyEnd: bEnd,
        fieldTypes: parentSym.fieldTypes,
      });
    }

    // Pattern 2: function fnName(...) { ... }
    const fnRe = /(?:^|\n)[ \t]+(?:async\s+)?function\s+([a-zA-Z_]\w*)\s*\(/g;
    while ((m = fnRe.exec(sliceMasked)) !== null) {
      const name = m[1];
      if (DEF_KEYWORDS.has(name) || seen.has(name)) continue;
      const absStart = bodyStart + m.index + (m[0].startsWith("\n") ? 1 : 0);
      const parenOpen = parsed.masked.indexOf("(", absStart);
      const parenClose = findMatchingParen(parsed.masked, parenOpen);
      if (parenClose === -1 || parenClose >= bodyEnd) continue;
      const braceOpen = parsed.masked.indexOf("{", parenClose);
      if (braceOpen === -1 || braceOpen >= bodyEnd) continue;
      const bEnd = findMatchingBrace(parsed.masked, braceOpen);
      if (bEnd > bodyEnd) continue;
      const sLine = offsetToLine(parsed.lineStarts, absStart);
      const eLine = offsetToLine(parsed.lineStarts, bEnd);
      seen.add(name);
      nested.push({
        id: `${parsed.file}::${parentSym.label}::${name}`,
        lang: "ts",
        file: parsed.file,
        className: parentSym.className,
        parentId: parentSym.id,
        name,
        label: `${parentSym.label} → ${name}`,
        kind: "nested",
        startLine: sLine,
        endLine: eLine,
        signature: (parsed.rawLines[sLine - 1] || "").trim(),
        bodyStart: braceOpen,
        bodyEnd: bEnd,
        fieldTypes: parentSym.fieldTypes,
      });
    }
  } else {
    // Dart local function inside method: `ReturnType fnName(...) { ... }` or `=> ...;`
    const dartLocalRe = /(?:^|\n)[ \t]+(?:void|bool|int|double|String|Future<[^>]+>|[A-Z]\w*(?:<[^>]+>)?\??)\s+(_?[a-z]\w*)\s*\(/g;
    let m;
    while ((m = dartLocalRe.exec(sliceMasked)) !== null) {
      const name = m[1];
      if (DEF_KEYWORDS.has(name) || seen.has(name)) continue;
      const absStart = bodyStart + m.index + (m[0].startsWith("\n") ? 1 : 0);
      const parenOpen = parsed.masked.indexOf("(", absStart);
      const parenClose = findMatchingParen(parsed.masked, parenOpen);
      if (parenClose === -1 || parenClose >= bodyEnd) continue;
      const tail = parsed.masked.slice(parenClose + 1, Math.min(bodyEnd, parenClose + 50));
      const bMatch = tail.match(/^\s*(?:async\s*\*?\s*)?(\{|=>)/);
      if (!bMatch) continue;
      const bStart = parenClose + 1 + bMatch.index + bMatch[0].length - bMatch[1].length;
      const bEnd =
        bMatch[1] === "{"
          ? findMatchingBrace(parsed.masked, bStart)
          : findStatementEnd(parsed.masked, bStart + 2);
      if (bEnd > bodyEnd) continue;
      const sLine = offsetToLine(parsed.lineStarts, absStart);
      const eLine = offsetToLine(parsed.lineStarts, bEnd);
      seen.add(name);
      nested.push({
        id: `${parsed.file}::${parentSym.label}::${name}`,
        lang: "dart",
        file: parsed.file,
        className: parentSym.className,
        parentId: parentSym.id,
        name,
        label: `${parentSym.label} → ${name}`,
        kind: "nested",
        startLine: sLine,
        endLine: eLine,
        signature: (parsed.rawLines[sLine - 1] || "").trim(),
        bodyStart: bStart,
        bodyEnd: bEnd,
        fieldTypes: parentSym.fieldTypes,
      });
    }
  }

  return nested;
}

function buildLocalTypeMap(parsed, sym, bodyRaw, inheritedTypes = null) {
  const map = new Map(inheritedTypes || sym.fieldTypes || []);

  // 1. Add explicitly typed parameters from function header
  const { params } = extractParamsAndReturn(parsed, sym);
  for (const p of params) {
    if (!p.type) continue;
    const baseType = p.type.replace(/[<\[?].*$/, "").trim();
    if (/^[A-Z]\w*$/.test(baseType)) {
      map.set(p.name, baseType);
    }
  }

  if (parsed.lang === "ts") {
    // `const x = new Foo(...)` | `const x = container.resolve(Foo)` | `const x: Foo = ...`
    const patterns = [
      /\b(?:const|let)\s+([a-z_]\w*)\s*=\s*new\s+([A-Z]\w*)\b/g,
      /\b(?:const|let)\s+([a-z_]\w*)\s*=\s*container\.resolve\s*\(\s*([A-Z]\w*)\s*\)/g,
      /\b(?:const|let)\s+([a-z_]\w*)\s*:\s*([A-Z]\w*)\b/g,
    ];
    for (const re of patterns) {
      let m;
      while ((m = re.exec(bodyRaw)) !== null) {
        if (!map.has(m[1])) map.set(m[1], m[2]);
      }
    }
  } else {
    // Dart: `final x = Foo(...)` | `final Foo x = ...` | `context.read<Foo>()`
    const patterns = [
      /\b(?:final|var)\s+([a-z_]\w*)\s*=\s*(?:const\s+)?([A-Z]\w*)\s*\(/g,
      /\b(?:final\s+)?([A-Z]\w*)(?:<[^>]+>)?\??\s+([a-z_]\w*)\s*=/g,
      /\b(?:final|var)\s+([a-z_]\w*)\s*=\s*context\.read<\s*([A-Z]\w*)\s*>\s*\(/g,
    ];
    let m;
    while ((m = patterns[0].exec(bodyRaw)) !== null) {
      if (!map.has(m[1])) map.set(m[1], m[2]);
    }
    while ((m = patterns[1].exec(bodyRaw)) !== null) {
      if (!map.has(m[2])) map.set(m[2], m[1]);
    }
    while ((m = patterns[2].exec(bodyRaw)) !== null) {
      if (!map.has(m[1])) map.set(m[1], m[2]);
    }
  }

  return map;
}
