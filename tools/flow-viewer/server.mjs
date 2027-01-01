#!/usr/bin/env node
/**
 * Roomee Flow & Data-Trace Viewer Server (zero-dependency)
 *
 * Usage:
 *   node tools/flow-viewer/server.mjs             # Start local viewer on http://127.0.0.1:4310
 *   node tools/flow-viewer/server.mjs --port=4320 # Custom port
 *   node tools/flow-viewer/server.mjs --check     # Validate all docs/flows/*.flow.json against live code
 */

import http from "node:http";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { CodebaseAnalyzer } from "./analyzer.mjs";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const REPO_ROOT = path.resolve(__dirname, "..", "..");
const FLOWS_DIR = path.join(REPO_ROOT, "docs", "flows");
const PUBLIC_DIR = path.join(__dirname, "public");
const analyzer = new CodebaseAnalyzer(REPO_ROOT);

const MIME_TYPES = {
  ".html": "text/html; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".js": "application/javascript; charset=utf-8",
  ".mjs": "application/javascript; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".svg": "image/svg+xml",
  ".png": "image/png",
  ".ico": "image/x-icon",
};

function resolveRepoFile(relPath) {
  if (typeof relPath !== "string" || !relPath.trim()) {
    return null;
  }
  const normalized = relPath.replace(/\\/g, "/").replace(/^\/+/, "");
  const absPath = path.resolve(REPO_ROOT, normalized);
  const rootWithSep = REPO_ROOT.endsWith(path.sep) ? REPO_ROOT : REPO_ROOT + path.sep;
  if (absPath !== REPO_ROOT && !absPath.startsWith(rootWithSep)) {
    return null;
  }
  return { relPath: normalized, absPath };
}

function readSourceSlice(relPath, startLine, endLine, anchor = null) {
  const resolved = resolveRepoFile(relPath);
  if (!resolved) {
    return {
      status: "invalid_path",
      file: relPath,
      error: "Đường dẫn nằm ngoài thư mục repo.",
    };
  }
  if (!fs.existsSync(resolved.absPath) || !fs.statSync(resolved.absPath).isFile()) {
    return {
      status: "missing",
      file: resolved.relPath,
      absPath: resolved.absPath,
      error: `Không tìm thấy file: ${resolved.relPath}`,
    };
  }

  const raw = fs.readFileSync(resolved.absPath, "utf8");
  const allLines = raw.split(/\r?\n/);
  const totalLines = allLines.length;

  let s = Math.max(1, Number(startLine) || 1);
  let e = Math.min(totalLines, Number(endLine) || s);
  if (e < s) e = s;

  let status = "exact";
  let lineOffset = 0;

  if (anchor && typeof anchor === "string") {
    const sliceText = allLines.slice(s - 1, e).join("\n");
    if (!sliceText.includes(anchor)) {
      const hitIdx = allLines.findIndex((line) => line.includes(anchor));
      if (hitIdx !== -1) {
        const span = e - s;
        const originalStart = s;
        // Try to center or align around the found anchor while preserving window size
        s = Math.max(1, hitIdx + 1 - Math.min(3, Math.floor(span / 4)));
        e = Math.min(totalLines, s + span);
        lineOffset = s - originalStart;
        status = "shifted";
      } else {
        status = "stale";
      }
    }
  }

  const lines = [];
  for (let n = s; n <= e; n++) {
    lines.push({ n, text: allLines[n - 1] ?? "" });
  }

  return {
    status,
    file: resolved.relPath,
    absPath: resolved.absPath,
    startLine: s,
    endLine: e,
    requestedStartLine: Number(startLine) || 1,
    requestedEndLine: Number(endLine) || 1,
    lineOffset,
    totalLines,
    anchor: anchor || null,
    ext: path.extname(resolved.relPath).toLowerCase(),
    lines,
  };
}

function hydrateFlow(flow) {
  const cloned = structuredClone(flow);
  const stats = { totalRefs: 0, exact: 0, shifted: 0, stale: 0, missing: 0 };

  const hydrateRef = (codeRef) => {
    if (!codeRef || !codeRef.file) return null;
    stats.totalRefs++;
    const hydrated = readSourceSlice(
      codeRef.file,
      codeRef.startLine,
      codeRef.endLine,
      codeRef.anchor
    );
    if (hydrated.status === "exact") stats.exact++;
    else if (hydrated.status === "shifted") stats.shifted++;
    else if (hydrated.status === "stale") stats.stale++;
    else stats.missing++;
    return hydrated;
  };

  for (const node of cloned.nodes || []) {
    if (node.codeRef) {
      node.resolvedCode = hydrateRef(node.codeRef);
    }
    if (node.scenarioOverrides && typeof node.scenarioOverrides === "object") {
      for (const override of Object.values(node.scenarioOverrides)) {
        if (override && override.codeRef) {
          override.resolvedCode = hydrateRef(override.codeRef);
        }
      }
    }
  }

  // Hydrate Edge Reference Bridge snippets (callSite & target signature)
  for (const edge of cloned.edges || []) {
    if (!edge.ref) continue;
    if (edge.ref.callSite?.file && edge.ref.callSite?.line) {
      const ln = Number(edge.ref.callSite.line);
      edge.ref.resolvedCallSite = hydrateRef({
        file: edge.ref.callSite.file,
        startLine: Math.max(1, ln - 2),
        endLine: ln + 2,
        anchor: edge.ref.callSite.anchor,
      });
    }
    if (edge.ref.target?.file && edge.ref.target?.line) {
      const ln = Number(edge.ref.target.line);
      edge.ref.resolvedTarget = hydrateRef({
        file: edge.ref.target.file,
        startLine: Math.max(1, ln - 1),
        endLine: ln + 4,
        anchor: edge.ref.target.anchor,
      });
    }
  }

  cloned._meta = {
    repoRoot: REPO_ROOT,
    codeHealth: stats,
  };
  return cloned;
}

function listFlowFiles() {
  if (!fs.existsSync(FLOWS_DIR)) return [];
  return fs
    .readdirSync(FLOWS_DIR)
    .filter((f) => f.endsWith(".flow.json"))
    .sort();
}

function loadFlowById(id) {
  const safeId = path.basename(id).replace(/\.flow\.json$/, "");
  const filePath = path.join(FLOWS_DIR, `${safeId}.flow.json`);
  if (!fs.existsSync(filePath)) return null;
  const raw = fs.readFileSync(filePath, "utf8");
  return JSON.parse(raw);
}

function validateFlow(flow, filename) {
  const errors = [];
  const warnings = [];

  if (!flow.id) errors.push(`${filename}: thiếu trường "id"`);
  if (!flow.title) errors.push(`${filename}: thiếu trường "title"`);
  if (!Array.isArray(flow.lanes) || flow.lanes.length === 0) {
    errors.push(`${filename}: "lanes" phải là mảng không rỗng`);
  }
  if (!Array.isArray(flow.nodes) || flow.nodes.length === 0) {
    errors.push(`${filename}: "nodes" phải là mảng không rỗng`);
  }

  const laneIds = new Set((flow.lanes || []).map((l) => l.id));
  const nodeIds = new Set();
  for (const node of flow.nodes || []) {
    if (!node.id) {
      errors.push(`${filename}: có node thiếu "id"`);
      continue;
    }
    if (nodeIds.has(node.id)) {
      errors.push(`${filename}: trùng node id "${node.id}"`);
    }
    nodeIds.add(node.id);
    if (!laneIds.has(node.lane)) {
      errors.push(`${filename}: node "${node.id}" trỏ tới lane không tồn tại "${node.lane}"`);
    }
  }

  const edgeIds = new Set();
  for (const edge of flow.edges || []) {
    if (!edge.id) errors.push(`${filename}: có edge thiếu "id"`);
    if (edgeIds.has(edge.id)) errors.push(`${filename}: trùng edge id "${edge.id}"`);
    edgeIds.add(edge.id);
    if (!nodeIds.has(edge.from)) {
      errors.push(`${filename}: edge "${edge.id}" có "from" không tồn tại: "${edge.from}"`);
    }
    if (!nodeIds.has(edge.to)) {
      errors.push(`${filename}: edge "${edge.id}" có "to" không tồn tại: "${edge.to}"`);
    }
  }

  for (const sc of flow.scenarios || []) {
    for (const [idx, step] of (sc.steps || []).entries()) {
      if (!nodeIds.has(step.nodeId)) {
        errors.push(`${filename}: scenario "${sc.id}" bước ${idx + 1} trỏ node không tồn tại "${step.nodeId}"`);
      }
      if (step.viaEdge && !edgeIds.has(step.viaEdge)) {
        errors.push(`${filename}: scenario "${sc.id}" bước ${idx + 1} trỏ edge không tồn tại "${step.viaEdge}"`);
      }
      if (Array.isArray(step.viaEdges)) {
        for (const eid of step.viaEdges) {
          if (!edgeIds.has(eid)) {
            errors.push(`${filename}: scenario "${sc.id}" bước ${idx + 1} trỏ edge không tồn tại "${eid}"`);
          }
        }
      }
    }
  }

  const hydrated = hydrateFlow(flow);
  for (const node of hydrated.nodes || []) {
    const rc = node.resolvedCode;
    if (!rc) continue;
    if (rc.status === "missing" || rc.status === "invalid_path") {
      errors.push(`${filename}: node "${node.id}" -> ${rc.error}`);
    } else if (rc.status === "stale") {
      errors.push(
        `${filename}: node "${node.id}" -> không tìm thấy anchor "${rc.anchor}" trong ${rc.file}`
      );
    } else if (rc.status === "shifted") {
      warnings.push(
        `${filename}: node "${node.id}" -> anchor "${rc.anchor}" bị lệch dòng ở ${rc.file} (khai báo ${rc.requestedStartLine}, thực tế quanh ${rc.startLine})`
      );
    }

    // Check step line ranges against codeRef bounds
    for (const step of node.dataFlow?.steps || []) {
      if (Array.isArray(step.lines) && step.lines.length === 2) {
        const [a, b] = step.lines;
        if (a < rc.startLine || b > rc.endLine) {
          warnings.push(
            `${filename}: node "${node.id}" step "${step.title}" có lines [${a}, ${b}] nằm ngoài codeRef [${rc.startLine}, ${rc.endLine}]`
          );
        }
      }
    }
  }

  for (const edge of hydrated.edges || []) {
    for (const [label, rc] of [
      ["callSite", edge.ref?.resolvedCallSite],
      ["target", edge.ref?.resolvedTarget],
    ]) {
      if (!rc) continue;
      if (rc.status === "missing" || rc.status === "invalid_path") {
        errors.push(`${filename}: edge "${edge.id}" (${label}) -> ${rc.error}`);
      } else if (rc.status === "stale") {
        errors.push(
          `${filename}: edge "${edge.id}" (${label}) -> không tìm thấy anchor "${rc.anchor}" trong ${rc.file}`
        );
      } else if (rc.status === "shifted") {
        warnings.push(
          `${filename}: edge "${edge.id}" (${label}) -> anchor "${rc.anchor}" bị lệch dòng ở ${rc.file}`
        );
      }
    }
  }

  return { errors, warnings, stats: hydrated._meta.codeHealth };
}

function runCheckCli() {
  const files = listFlowFiles();
  if (files.length === 0) {
    console.log("Không tìm thấy file *.flow.json nào trong docs/flows/");
    process.exit(0);
  }

  let totalErrors = 0;
  let totalWarnings = 0;

  for (const file of files) {
    const fullPath = path.join(FLOWS_DIR, file);
    try {
      const flow = JSON.parse(fs.readFileSync(fullPath, "utf8"));
      const { errors, warnings, stats } = validateFlow(flow, file);
      totalErrors += errors.length;
      totalWarnings += warnings.length;

      const badge = errors.length === 0 ? "OK" : "FAIL";
      console.log(
        `[${badge}] ${file} — ${flow.nodes?.length || 0} nodes, ${flow.edges?.length || 0} edges, ${flow.scenarios?.length || 0} scenarios | codeRefs: ${stats.exact}/${stats.totalRefs} exact`
      );
      for (const w of warnings) console.warn(`  WARN: ${w}`);
      for (const e of errors) console.error(`  ERR:  ${e}`);
    } catch (err) {
      totalErrors++;
      console.error(`[FAIL] ${file}: lỗi parse JSON — ${err.message}`);
    }
  }

  console.log(`\nTổng kết: ${totalErrors} lỗi, ${totalWarnings} cảnh báo.`);
  process.exit(totalErrors > 0 ? 1 : 0);
}

function loadAllFlowsRaw() {
  const flows = [];
  for (const file of listFlowFiles()) {
    try {
      flows.push(JSON.parse(fs.readFileSync(path.join(FLOWS_DIR, file), "utf8")));
    } catch {
      // ignore invalid flow file
    }
  }
  return flows;
}

function loadSymbolNotes() {
  const notesPath = path.join(FLOWS_DIR, "symbol-notes.json");
  if (!fs.existsSync(notesPath)) return {};
  try {
    return JSON.parse(fs.readFileSync(notesPath, "utf8")) || {};
  } catch {
    return {};
  }
}

function enrichSymbolWithFlows(detail) {
  const flows = loadAllFlowsRaw();
  const notes = loadSymbolNotes();

  // 1. Direct manual/AI note in docs/flows/symbol-notes.json (keyed by symbol id or label)
  const customNote = notes[detail.id] || notes[detail.label] || null;

  // 2. Matching node in any docs/flows/*.flow.json
  let flowDoc = null;
  for (const flow of flows) {
    for (const node of flow.nodes || []) {
      const ref = node.codeRef;
      if (!ref || ref.file !== detail.file) continue;
      const overlaps =
        ref.startLine <= detail.endLine && ref.endLine >= detail.startLine;
      const symMatches =
        (node.symbol || "").includes(detail.label) ||
        (node.symbol || "").includes(detail.name);
      if (overlaps && symMatches) {
        flowDoc = {
          flowId: flow.id,
          flowTitle: flow.title,
          nodeId: node.id,
          title: node.title,
          summary: node.summary,
          analogy: node.analogy,
          configItems: node.configItems || [],
          dataFlow: node.dataFlow || null,
        };
        break;
      }
    }
    if (flowDoc) break;
  }

  // 3. Matching edge payloads & bindings for each outgoing reference
  const allEdges = flows.flatMap((f) =>
    (f.edges || []).map((e) => ({ flowId: f.id, flowTitle: f.title, edge: e }))
  );

  const enrichedOutgoing = (detail.outgoing || []).map((out) => {
    const match = allEdges.find(({ edge }) => {
      const cs = edge.ref?.callSite;
      const tgt = edge.ref?.target;
      if (!cs || !tgt) return false;
      const sameCallFile = cs.file === detail.file;
      const nearCallLine = Math.abs(Number(cs.line) - out.line) <= 3;
      const sameTargetFile = tgt.file === out.targetFile;
      return sameCallFile && nearCallLine && sameTargetFile;
    });
    if (!match) return out;
    return {
      ...out,
      flowEdge: {
        flowId: match.flowId,
        flowTitle: match.flowTitle,
        label: match.edge.label,
        description: match.edge.description,
        via: match.edge.ref?.via,
        mechanismLabel: match.edge.ref?.mechanismLabel,
        bindings: match.edge.ref?.bindings || [],
        payload: match.edge.payload,
      },
    };
  });

  return {
    ...detail,
    outgoing: enrichedOutgoing,
    customNote,
    flowDoc,
  };
}

function sendJson(res, statusCode, payload) {
  const body = JSON.stringify(payload);
  res.writeHead(statusCode, {
    "Content-Type": "application/json; charset=utf-8",
    "Cache-Control": "no-store",
  });
  res.end(body);
}

function serveStatic(reqPath, res) {
  const rel = reqPath === "/" ? "index.html" : reqPath.replace(/^\/+/, "");
  const abs = path.resolve(PUBLIC_DIR, rel);
  if (!abs.startsWith(PUBLIC_DIR + path.sep) && abs !== PUBLIC_DIR) {
    res.writeHead(403);
    res.end("Forbidden");
    return;
  }
  if (!fs.existsSync(abs) || !fs.statSync(abs).isFile()) {
    res.writeHead(404);
    res.end("Not Found");
    return;
  }
  const ext = path.extname(abs).toLowerCase();
  res.writeHead(200, {
    "Content-Type": MIME_TYPES[ext] || "application/octet-stream",
    "Cache-Control": "no-store",
  });
  fs.createReadStream(abs).pipe(res);
}

function startServer(port) {
  const server = http.createServer((req, res) => {
    try {
      const url = new URL(req.url || "/", `http://${req.headers.host || "127.0.0.1"}`);
      const pathname = decodeURIComponent(url.pathname);

      if (pathname === "/api/flows") {
        const files = listFlowFiles();
        const flows = [];
        for (const file of files) {
          try {
            const flow = JSON.parse(fs.readFileSync(path.join(FLOWS_DIR, file), "utf8"));
            flows.push({
              id: flow.id || file.replace(/\.flow\.json$/, ""),
              file,
              title: flow.title || file,
              subtitle: flow.subtitle || "",
              module: flow.module || "",
              category: flow.category || "feature",
              nodeCount: flow.nodes?.length || 0,
              edgeCount: flow.edges?.length || 0,
              scenarioCount: flow.scenarios?.length || 0,
            });
          } catch (err) {
            flows.push({
              id: file.replace(/\.flow\.json$/, ""),
              file,
              title: `${file} (Lỗi JSON)`,
              subtitle: err.message,
              error: true,
            });
          }
        }
        return sendJson(res, 200, { repoRoot: REPO_ROOT, flows });
      }

      if (pathname.startsWith("/api/flows/")) {
        const id = pathname.slice("/api/flows/".length);
        const flow = loadFlowById(id);
        if (!flow) {
          return sendJson(res, 404, { error: `Không tìm thấy flow "${id}"` });
        }
        return sendJson(res, 200, hydrateFlow(flow));
      }

      if (pathname === "/api/source") {
        const file = url.searchParams.get("file") || "";
        const start = Number(url.searchParams.get("start") || 1);
        const end = Number(url.searchParams.get("end") || start + 40);
        const slice = readSourceSlice(file, start, end);
        if (slice.status === "invalid_path" || slice.status === "missing") {
          return sendJson(res, 404, slice);
        }
        return sendJson(res, 200, slice);
      }

      // Layer 2: Codebase Static Reference Explorer APIs
      if (pathname === "/api/explore/index") {
        const idx = analyzer.buildIndex();
        return sendJson(res, 200, {
          repoRoot: REPO_ROOT,
          stats: idx.stats,
          files: idx.filesSummary,
          typeNames: idx.typeNames,
        });
      }

      if (pathname === "/api/explore/type") {
        const name = url.searchParams.get("name") || "";
        const from = url.searchParams.get("from") || "";
        const file = url.searchParams.get("file") || "";
        const detail = analyzer.getTypeDetail(name, from, file);
        if (!detail) {
          return sendJson(res, 404, { error: `Không tìm thấy type "${name}"` });
        }
        return sendJson(res, 200, detail);
      }

      if (pathname === "/api/explore/search") {
        const q = url.searchParams.get("q") || "";
        const limit = Number(url.searchParams.get("limit") || 30);
        return sendJson(res, 200, { results: analyzer.search(q, limit) });
      }

      if (pathname === "/api/explore/symbol") {
        const id = url.searchParams.get("id") || "";
        const detail = analyzer.getSymbolDetail(id);
        if (!detail) {
          return sendJson(res, 404, { error: `Không tìm thấy symbol "${id}"` });
        }
        return sendJson(res, 200, enrichSymbolWithFlows(detail));
      }

      if (pathname === "/api/explore/refresh") {
        analyzer.invalidate();
        const idx = analyzer.buildIndex();
        return sendJson(res, 200, { ok: true, stats: idx.stats });
      }

      serveStatic(pathname, res);
    } catch (err) {
      sendJson(res, 500, { error: err.message || "Internal Server Error" });
    }
  });

  server.listen(port, "127.0.0.1", () => {
    console.log(`Roomee Flow Viewer đang chạy tại: http://127.0.0.1:${port}`);
    console.log(`Thư mục flows: ${FLOWS_DIR}`);
    console.log(`Nhấn Ctrl+C để dừng.`);
  });
}

const args = process.argv.slice(2);
if (args.includes("--check")) {
  runCheckCli();
} else {
  const portArg = args.find((a) => a.startsWith("--port="));
  const port = Number(portArg ? portArg.split("=")[1] : process.env.PORT || 4310);
  startServer(port);
}
