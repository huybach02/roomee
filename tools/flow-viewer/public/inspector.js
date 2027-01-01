/**
 * Inspector Renderer (DevTools-style flat sections, monochrome SVG icons, zero emoji)
 */

const MECH_META = {
  direct: { label: "Direct Call", short: "direct", color: "#60a5fa" },
  di: { label: "Dependency Injection", short: "di", color: "#4cc38a" },
  callback: { label: "Callback / Closure", short: "callback", color: "#a78bfa" },
  bloc_event: { label: "BLoC Event (add → on<Event>)", short: "event", color: "#a78bfa" },
  http: { label: "HTTP Route & Controller", short: "http", color: "#d4a756" },
  socket: { label: "Socket.io Room Broadcast", short: "socket", color: "#4cc38a" },
  queue: { label: "BullMQ Async Job", short: "queue", color: "#e08b67" },
  sql: { label: "Postgres Transaction / SQL", short: "sql", color: "#38bdf8" },
};

const ICON = {
  in: `<svg width="13" height="13" viewBox="0 0 16 16" fill="none"><path d="M8 2.5V10.5M8 10.5L5 7.5M8 10.5L11 7.5M3 13.5H13" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/></svg>`,
  out: `<svg width="13" height="13" viewBox="0 0 16 16" fill="none"><path d="M8 10.5V2.5M8 2.5L5 5.5M8 2.5L11 5.5M3 13.5H13" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/></svg>`,
  steps: `<svg width="13" height="13" viewBox="0 0 16 16" fill="none"><path d="M3 4H13M3 8H10M3 12H12" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"/></svg>`,
  link: `<svg width="13" height="13" viewBox="0 0 16 16" fill="none"><path d="M6.5 9.5L9.5 6.5M5.5 7L4 8.5A2.5 2.5 0 007.5 12L9 10.5M10.5 9L12 7.5A2.5 2.5 0 008.5 4L7 5.5" stroke="currentColor" stroke-width="1.4" stroke-linecap="round"/></svg>`,
  config: `<svg width="13" height="13" viewBox="0 0 16 16" fill="none"><path d="M2.5 4.5H13.5M2.5 8H13.5M2.5 11.5H13.5" stroke="currentColor" stroke-width="1.4" stroke-linecap="round"/><circle cx="6" cy="4.5" r="1.5" fill="var(--surface)" stroke="currentColor" stroke-width="1.4"/><circle cx="10.5" cy="8" r="1.5" fill="var(--surface)" stroke="currentColor" stroke-width="1.4"/><circle cx="5" cy="11.5" r="1.5" fill="var(--surface)" stroke="currentColor" stroke-width="1.4"/></svg>`,
  ext: `<svg width="11" height="11" viewBox="0 0 16 16" fill="none"><path d="M6 3H13V10M13 3L5.5 10.5" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/></svg>`,
};

export function resolveNodeForScenario(node, scenarioId) {
  const override = scenarioId && node.scenarioOverrides ? node.scenarioOverrides[scenarioId] : null;
  if (!override) return node;
  return {
    ...node,
    ...override,
    dataFlow: override.dataFlow
      ? {
          before: override.dataFlow.before ?? node.dataFlow?.before,
          steps: override.dataFlow.steps ?? node.dataFlow?.steps,
          after: override.dataFlow.after ?? node.dataFlow?.after,
        }
      : node.dataFlow,
    codeRef: override.codeRef ?? node.codeRef,
    resolvedCode: override.resolvedCode ?? node.resolvedCode,
  };
}

export function renderNodeInspector({
  flow,
  node,
  scenarioId,
  dataViewMode,
  activeInnerStepIdx,
  expandedCode,
  headerEl,
  dataEl,
  codeEl,
  handlers,
}) {
  const eff = resolveNodeForScenario(node, scenarioId);
  const rc = expandedCode || eff.resolvedCode;

  const callers = (flow.edges || [])
    .filter((e) => e.to === node.id)
    .map((e) => ({ edge: e, node: flow.nodes.find((n) => n.id === e.from) }))
    .filter((x) => x.node);
  const callees = (flow.edges || [])
    .filter((e) => e.from === node.id)
    .map((e) => ({ edge: e, node: flow.nodes.find((n) => n.id === e.to) }))
    .filter((x) => x.node);

  const absLine = rc?.startLine || eff.codeRef?.startLine || 1;
  const vscodeHref = rc?.absPath ? `vscode://file/${encodeURI(rc.absPath)}:${absLine}` : "";

  headerEl.innerHTML = `
    <div class="insp-meta-row">
      <span class="insp-kind-pill">${esc(eff.kind || "step")} / ${esc(eff.lane)}</span>
      <div class="insp-actions">
        ${eff.symbol ? `<button type="button" class="btn btn-sm btn-ghost" id="btn-open-explorer" title="Mở hàm này trong Code Explorer">Explorer</button>` : ""}
        ${vscodeHref ? `<a class="insp-link" href="${vscodeHref}" title="Mở đúng dòng này trong VS Code">VS Code ${ICON.ext}</a>` : ""}
        ${rc?.file ? `<button type="button" class="btn btn-sm btn-ghost" id="btn-copy-ref" title="Copy đường dẫn file:dòng">Copy</button>` : ""}
      </div>
    </div>
    <h2 class="insp-title">${esc(eff.title)}</h2>
    <div class="insp-symbol-row">
      <span>${esc(eff.symbol || "")}</span>
      ${rc?.file ? `<span>· ${esc(rc.file)}:${rc.startLine}–${rc.endLine}</span>` : ""}
    </div>
    ${
      callers.length || callees.length
        ? `<div class="neighbor-nav">
            ${callers
              .map(
                (c) =>
                  `<button type="button" class="neighbor-chip" data-jump-edge="${esc(c.edge.id)}" title="Xem cầu nối từ ${esc(c.node.title)}">← <b>${esc(c.node.title)}</b></button>`
              )
              .join("")}
            ${callees
              .map(
                (c) =>
                  `<button type="button" class="neighbor-chip" data-jump-edge="${esc(c.edge.id)}" title="Xem cầu nối sang ${esc(c.node.title)}"><b>${esc(c.node.title)}</b> →</button>`
              )
              .join("")}
          </div>`
        : ""
    }
  `;

  headerEl.querySelectorAll("[data-jump-edge]").forEach((btn) => {
    btn.addEventListener("click", () => handlers.onSelectEdge(btn.dataset.jumpEdge));
  });
  headerEl.querySelector("#btn-open-explorer")?.addEventListener("click", () => {
    handlers.onOpenInExplorer(eff.symbol, rc?.file);
  });
  const copyBtn = headerEl.querySelector("#btn-copy-ref");
  if (copyBtn && rc?.file) {
    copyBtn.addEventListener("click", async () => {
      const refText = `${rc.file}:${rc.startLine}`;
      try {
        await navigator.clipboard.writeText(refText);
        copyBtn.textContent = "Đã copy";
        setTimeout(() => (copyBtn.textContent = "Copy"), 1200);
      } catch {
        copyBtn.textContent = refText;
      }
    });
  }

  // ---------- 1. Data Lifecycle Panel ----------
  const df = eff.dataFlow || {};
  const steps = df.steps || [];

  const summaryHtml = eff.summary ? `<p class="summary-text">${esc(eff.summary)}</p>` : "";
  const analogyHtml = eff.analogy
    ? `<div class="analogy-box"><b>Hình dung</b>${esc(eff.analogy)}</div>`
    : "";

  const modeBarHtml = `
    <div class="mode-bar">
      <div class="segmented" role="group" aria-label="Chế độ xem dữ liệu">
        <button type="button" data-dmode="steps" class="${dataViewMode === "steps" ? "active" : ""}">Trước → Biến đổi → Sau</button>
        <button type="button" data-dmode="compare" class="${dataViewMode === "compare" ? "active" : ""}">So sánh Trước / Sau</button>
      </div>
    </div>
  `;

  let dataBodyHtml = "";
  if (dataViewMode === "compare") {
    dataBodyHtml = renderSideBySideCompare(df.before, df.after);
  } else {
    const configHtml =
      eff.configItems && eff.configItems.length
        ? `<section class="insp-section">
            <div class="section-head">
              <span class="section-title">${ICON.config} Cấu hình &amp; Biến môi trường</span>
            </div>
            <div class="config-list">
              ${eff.configItems
                .map(
                  (c) => `<div class="config-row">
                    <div class="config-top">
                      <code class="config-key">${esc(c.key)}</code>
                      ${c.default !== undefined ? `<span class="config-def">default: ${esc(String(c.default))}</span>` : ""}
                      ${c.required ? `<span class="config-req">Required</span>` : ""}
                    </div>
                    <div class="config-desc">${esc(c.desc || "")}</div>
                  </div>`
                )
                .join("")}
            </div>
          </section>`
        : "";

    const beforeHtml = df.before
      ? `<section class="insp-section">
          <div class="section-head">
            <span class="section-title">${ICON.in} Đầu vào (Before)</span>
            <span class="section-sub">${esc(df.before.label || "")}</span>
          </div>
          <div class="json-box"><pre class="json-pre">${highlightJson(df.before.data)}</pre></div>
        </section>`
      : "";

    const insideHtml = steps.length
      ? `<section class="insp-section">
          <div class="section-head">
            <span class="section-title">${ICON.steps} Quá trình biến đổi</span>
            <span class="section-sub">Bấm số dòng để mở mã nguồn</span>
          </div>
          <div class="step-timeline">
            ${steps
              .map((st, idx) => {
                const isAct = idx === activeInnerStepIdx;
                const lineText =
                  Array.isArray(st.lines) && st.lines.length === 2
                    ? st.lines[0] === st.lines[1]
                      ? `L${st.lines[0]}`
                      : `L${st.lines[0]}–${st.lines[1]}`
                    : "";
                const diffs = (st.diff || []).map(renderDiffRow).join("");
                const stepNum = String(idx + 1).padStart(2, "0");
                return `
                  <div class="inner-step ${isAct ? "active" : ""}" data-inner-step="${idx}">
                    <div class="inner-step-head">
                      <div class="inner-step-title">
                        <span class="inner-step-num">${stepNum}</span>${esc(st.title)}
                      </div>
                      ${lineText ? `<span class="line-tag" data-jump-code-step="${idx}" title="Mở dòng code tương ứng">${lineText}</span>` : ""}
                    </div>
                    <p class="inner-step-detail">${esc(st.detail || "")}</p>
                    ${diffs ? `<div class="diff-rows">${diffs}</div>` : ""}
                  </div>
                `;
              })
              .join("")}
          </div>
        </section>`
      : "";

    const afterEffects =
      df.after?.sideEffects && df.after.sideEffects.length
        ? `<ul class="effects-list">${df.after.sideEffects.map((s) => `<li>${esc(s)}</li>`).join("")}</ul>`
        : "";

    const afterHtml = df.after
      ? `<section class="insp-section">
          <div class="section-head">
            <span class="section-title">${ICON.out} Kết quả &amp; Tác động (After)</span>
            <span class="section-sub">${esc(df.after.label || "")}</span>
          </div>
          ${df.after.data !== undefined ? `<div class="json-box"><pre class="json-pre">${highlightJson(df.after.data)}</pre></div>` : ""}
          ${afterEffects}
        </section>`
      : "";

    const refsHtml = callees.some((c) => c.edge.ref)
      ? `<section class="insp-section">
          <div class="section-head">
            <span class="section-title">${ICON.link} Tham chiếu đi ra (References)</span>
            <span class="section-sub">Bấm để xem ánh xạ tham số</span>
          </div>
          <div class="ref-summary-list">
            ${callees
              .filter((c) => c.edge.ref)
              .map(({ edge, node: targetNode }) => {
                const m = MECH_META[edge.ref.mechanism] || MECH_META.direct;
                return `<button type="button" class="ref-summary-row" data-open-edge="${esc(edge.id)}" style="--mech:${m.color}">
                  <span class="cs-ln">L${edge.ref.callSite?.line || "?"}</span>
                  <span class="mech-badge">${esc(m.short)}</span>
                  <span class="ref-summary-code">${esc(edge.ref.callSite?.code || edge.label)}</span>
                  <span class="ref-summary-arrow">→ ${esc(targetNode.title)}</span>
                </button>`;
              })
              .join("")}
          </div>
        </section>`
      : "";

    dataBodyHtml = configHtml + beforeHtml + insideHtml + afterHtml + refsHtml;
  }

  dataEl.innerHTML = summaryHtml + analogyHtml + modeBarHtml + dataBodyHtml;

  dataEl.querySelectorAll("[data-dmode]").forEach((btn) => {
    btn.addEventListener("click", () => handlers.onChangeDataMode(btn.dataset.dmode));
  });

  dataEl.querySelectorAll("[data-jump-code-step]").forEach((tag) => {
    tag.addEventListener("click", (e) => {
      e.stopPropagation();
      handlers.onSelectInnerStep(Number(tag.dataset.jumpCodeStep), true);
    });
  });

  dataEl.querySelectorAll("[data-inner-step]").forEach((card) => {
    card.addEventListener("click", () => {
      handlers.onSelectInnerStep(Number(card.dataset.innerStep), false);
    });
  });

  dataEl.querySelectorAll("[data-open-edge]").forEach((btn) => {
    btn.addEventListener("click", () => handlers.onSelectEdge(btn.dataset.openEdge));
    btn.addEventListener("mouseenter", () => handlers.onHoverEdge(btn.dataset.openEdge));
    btn.addEventListener("mouseleave", () => handlers.onHoverEdge(null));
  });

  renderCodePanel({
    codeEl,
    rc,
    steps,
    activeInnerStepIdx,
    outgoingEdges: callees,
    handlers,
  });
}

function renderCodePanel({ codeEl, rc, steps, activeInnerStepIdx, outgoingEdges, handlers }) {
  if (!rc) {
    codeEl.innerHTML = `<div class="empty-state">Node này không gắn file mã nguồn cụ thể.</div>`;
    return;
  }
  if (rc.error) {
    codeEl.innerHTML = `<div class="empty-state">${esc(rc.error)}</div>`;
    return;
  }

  const activeStep = steps[activeInnerStepIdx];
  const hiRange =
    activeStep && Array.isArray(activeStep.lines) && activeStep.lines.length === 2
      ? [activeStep.lines[0] + (rc.lineOffset || 0), activeStep.lines[1] + (rc.lineOffset || 0)]
      : null;

  const portalsByLine = new Map();
  for (const { edge, node: targetNode } of outgoingEdges || []) {
    const cs = edge.ref?.callSite;
    if (cs && cs.file === rc.file && cs.line) {
      const ln = cs.line + (rc.lineOffset || 0);
      if (!portalsByLine.has(ln)) portalsByLine.set(ln, []);
      portalsByLine.get(ln).push({ edge, targetNode });
    }
  }

  const statusText =
    rc.status === "exact"
      ? "Synced"
      : rc.status === "shifted"
      ? `Shifted ${rc.lineOffset > 0 ? "+" : ""}${rc.lineOffset}L`
      : "Out of sync";

  const canExpandTop = rc.startLine > 1;
  const canExpandBottom = rc.endLine < rc.totalLines;

  const linesHtml = (rc.lines || [])
    .map((line) => {
      const isHi = hiRange && line.n >= hiRange[0] && line.n <= hiRange[1];
      const portals = portalsByLine.get(line.n) || [];
      const portalHtml = portals
        .map(({ edge, targetNode }) => {
          const m = MECH_META[edge.ref.mechanism] || MECH_META.direct;
          return `<button type="button" class="inline-portal" data-portal-edge="${esc(edge.id)}" title="Xem cầu nối Reference tới ${esc(targetNode.title)}">${esc(m.short)} → ${esc(targetNode.title)}</button>`;
        })
        .join("");

      return `<div class="code-line ${isHi ? "hi" : ""} ${portals.length ? "has-portal" : ""}" data-line="${line.n}">
        <span class="ln-num">${line.n}</span>
        <span>${highlightCodeLine(line.text, rc.ext)}</span>
        ${portalHtml}
      </div>`;
    })
    .join("");

  const notesHtml = steps.length
    ? `<div class="code-note-bar">
        ${steps
          .map((st, idx) => {
            const isAct = idx === activeInnerStepIdx;
            const range = Array.isArray(st.lines) ? `L${st.lines[0]}–${st.lines[1]}` : "";
            const stepNum = String(idx + 1).padStart(2, "0");
            return `<button type="button" class="code-note-item ${isAct ? "active" : ""}" data-code-step="${idx}">
              <span class="inner-step-num">${stepNum}</span>
              <strong>${esc(st.title)}</strong>
              ${range ? `<span class="line-tag" style="margin-left:6px">${range}</span>` : ""}
              <div style="margin-top:3px;color:var(--muted)">${esc(st.detail || "")}</div>
            </button>`;
          })
          .join("")}
      </div>`
    : "";

  codeEl.innerHTML = `
    <div class="code-toolbar">
      <span class="code-file-info">${esc(rc.file)} · ${rc.startLine}–${rc.endLine} / ${rc.totalLines}</span>
      <span class="code-status ${esc(rc.status)}">${statusText}</span>
    </div>
    <div class="code-box">
      ${canExpandTop ? `<button type="button" class="code-expand-btn" id="btn-expand-up">Xem thêm 20 dòng trên</button>` : ""}
      <div class="code-lines" id="code-lines-scroll">${linesHtml}</div>
      ${canExpandBottom ? `<button type="button" class="code-expand-btn bottom" id="btn-expand-down">Xem thêm 20 dòng dưới</button>` : ""}
    </div>
    ${notesHtml}
  `;

  codeEl.querySelector("#btn-expand-up")?.addEventListener("click", () => {
    handlers.onExpandCode(Math.max(1, rc.startLine - 20), rc.endLine);
  });
  codeEl.querySelector("#btn-expand-down")?.addEventListener("click", () => {
    handlers.onExpandCode(rc.startLine, Math.min(rc.totalLines, rc.endLine + 20));
  });

  codeEl.querySelectorAll("[data-portal-edge]").forEach((btn) => {
    btn.addEventListener("click", (e) => {
      e.stopPropagation();
      handlers.onSelectEdge(btn.dataset.portalEdge);
    });
    btn.addEventListener("mouseenter", () => handlers.onHoverEdge(btn.dataset.portalEdge));
    btn.addEventListener("mouseleave", () => handlers.onHoverEdge(null));
  });

  codeEl.querySelectorAll("[data-code-step]").forEach((btn) => {
    btn.addEventListener("click", () => {
      handlers.onSelectInnerStep(Number(btn.dataset.codeStep), false);
    });
  });

  codeEl.querySelectorAll("[data-line]").forEach((row) => {
    row.addEventListener("click", () => {
      const ln = Number(row.dataset.line) - (rc.lineOffset || 0);
      const matchIdx = steps.findIndex(
        (st) => Array.isArray(st.lines) && ln >= st.lines[0] && ln <= st.lines[1]
      );
      if (matchIdx !== -1) {
        handlers.onSelectInnerStep(matchIdx, false);
      }
    });
  });

  const firstHi = codeEl.querySelector(".code-line.hi");
  if (firstHi) {
    firstHi.scrollIntoView({ block: "nearest", behavior: "smooth" });
  }
}

export function renderEdgeInspector({ flow, edge, headerEl, dataEl, codeEl, handlers }) {
  const fromNode = flow.nodes.find((n) => n.id === edge.from);
  const toNode = flow.nodes.find((n) => n.id === edge.to);
  const ref = edge.ref || null;
  const mech = ref ? MECH_META[ref.mechanism] || MECH_META.direct : null;

  headerEl.innerHTML = `
    <div class="insp-meta-row">
      <span class="insp-kind-pill">Reference / ${esc(ref?.mechanismLabel || mech?.label || edge.kind || "sync")}</span>
    </div>
    <h2 class="insp-title">${esc(edge.label || "Truyền dữ liệu")}</h2>
    <div class="insp-symbol-row">
      <span>${esc(fromNode?.symbol || fromNode?.title || edge.from)}</span>
      <span>→</span>
      <span>${esc(toNode?.symbol || toNode?.title || edge.to)}</span>
    </div>
  `;

  const routeBar = `
    <div class="edge-route">
      <button type="button" class="neighbor-chip" data-jump-node="${esc(edge.from)}">← Bên gọi: <b>${esc(fromNode?.title || edge.from)}</b></button>
      <span>→</span>
      <button type="button" class="neighbor-chip" data-jump-node="${esc(edge.to)}">Bên nhận: <b>${esc(toNode?.title || edge.to)}</b> →</button>
    </div>
  `;

  const viaHtml = ref?.via
    ? `<div class="via-banner"><b>Cơ chế kết nối</b><code>${esc(ref.via)}</code></div>`
    : "";

  const callSiteHtml = ref?.resolvedCallSite
    ? renderMiniSnippet("01 · Nơi gọi (Call-site)", ref.resolvedCallSite, ref.callSite.line)
    : "";

  const bindingsHtml =
    ref?.bindings && ref.bindings.length
      ? `<section class="insp-section">
          <div class="section-head">
            <span class="section-title">${ICON.link} Ánh xạ tham số (Argument → Parameter)</span>
          </div>
          <table class="binding-table">
            <thead>
              <tr><th>Đối số truyền</th><th>Tham số nhận</th><th>Giá trị mẫu</th></tr>
            </thead>
            <tbody>
              ${ref.bindings
                .map(
                  (b) => `<tr>
                    <td class="bind-arg">${esc(b.arg)}</td>
                    <td class="bind-param">${esc(b.param)}</td>
                    <td class="bind-sample">${esc(b.sample || "—")}</td>
                  </tr>`
                )
                .join("")}
            </tbody>
          </table>
        </section>`
      : "";

  const targetHtml = ref?.resolvedTarget
    ? renderMiniSnippet("02 · Hàm đích (Callee Signature)", ref.resolvedTarget, ref.target.line)
    : "";

  const payloadHtml =
    edge.payload !== undefined
      ? `<section class="insp-section">
          <div class="section-head">
            <span class="section-title">${ICON.in} Gói dữ liệu truyền qua</span>
            <span class="section-sub">${esc(edge.label || "")}</span>
          </div>
          <div class="json-box"><pre class="json-pre">${highlightJson(edge.payload)}</pre></div>
        </section>`
      : "";

  dataEl.innerHTML =
    routeBar +
    (edge.description ? `<p class="summary-text">${esc(edge.description)}</p>` : "") +
    viaHtml +
    callSiteHtml +
    bindingsHtml +
    targetHtml +
    payloadHtml;

  dataEl.querySelectorAll("[data-jump-node]").forEach((btn) => {
    btn.addEventListener("click", () => handlers.onSelectNode(btn.dataset.jumpNode));
  });

  codeEl.innerHTML =
    callSiteHtml || targetHtml
      ? callSiteHtml + targetHtml
      : `<div class="empty-state">Đường nối này không gắn đoạn code call-site. Chọn một node để xem mã nguồn đầy đủ.</div>`;
}

function renderMiniSnippet(title, rc, focusLine) {
  if (!rc || rc.error) return "";
  const hiLine = Number(focusLine) + (rc.lineOffset || 0);
  const vscodeHref = rc.absPath ? `vscode://file/${encodeURI(rc.absPath)}:${hiLine}` : "";
  const lines = (rc.lines || [])
    .map(
      (l) =>
        `<div class="code-line ${l.n === hiLine ? "hi" : ""}"><span class="ln-num">${l.n}</span><span>${highlightCodeLine(l.text, rc.ext)}</span></div>`
    )
    .join("");

  return `<section class="insp-section">
    <div class="section-head">
      <span class="section-title">${esc(title)}</span>
      <span class="section-sub">
        ${esc(rc.file)}:${hiLine}
        ${vscodeHref ? `<a class="mini-vscode" href="${vscodeHref}">VS Code</a>` : ""}
      </span>
    </div>
    <div class="code-box"><div class="code-lines">${lines}</div></div>
  </section>`;
}

function renderDiffRow(d) {
  const op = d.op || "keep";
  const sym = op === "add" ? "+" : op === "change" ? "~" : op === "remove" ? "−" : "=";
  let valHtml = "";
  if (op === "change") {
    valHtml = `<span class="diff-old">${esc(formatVal(d.from))}</span><span class="diff-arrow">→</span><span>${esc(formatVal(d.to))}</span>`;
  } else {
    valHtml = `<span>${esc(formatVal(d.value))}</span>`;
  }
  return `<div class="diff-row op-${esc(op)}">
    <span class="diff-op">${sym}</span>
    <span class="diff-path">${esc(d.path)}:</span>
    <span class="diff-val">${valHtml}</span>
  </div>`;
}

function renderSideBySideCompare(before, after) {
  const bLines = JSON.stringify(before?.data ?? {}, null, 2).split("\n");
  const aLines = JSON.stringify(after?.data ?? {}, null, 2).split("\n");
  const bSet = new Set(bLines.map((l) => l.trim()));
  const aSet = new Set(aLines.map((l) => l.trim()));

  const renderCol = (lines, otherSet, diffClass) =>
    lines
      .map((line) => {
        const trimmed = line.trim();
        const isBrace = trimmed === "{" || trimmed === "}" || trimmed === "}," || trimmed === "[" || trimmed === "]";
        const cls = !isBrace && !otherSet.has(trimmed) ? diffClass : "";
        return `<div class="cline ${cls}">${esc(line)}</div>`;
      })
      .join("");

  return `
    <div class="compare-grid">
      <div class="compare-col">
        <div class="compare-col-head">Before · ${esc(before?.label || "Input")}</div>
        <div class="compare-lines">${renderCol(bLines, aSet, "removed")}</div>
      </div>
      <div class="compare-col">
        <div class="compare-col-head">After · ${esc(after?.label || "Output")}</div>
        <div class="compare-lines">${renderCol(aLines, bSet, "added")}</div>
      </div>
    </div>
  `;
}

function formatVal(v) {
  if (typeof v === "string") return `"${v}"`;
  if (v === undefined) return "undefined";
  return JSON.stringify(v);
}

function highlightJson(obj) {
  const raw = JSON.stringify(obj, null, 2) || "";
  return esc(raw).replace(
    /(&quot;(\\u[a-zA-Z0-9]{4}|\\[^u]|[^\\&])*&quot;(\s*:)?|\b(true|false|null)\b|-?\d+(?:\.\d*)?(?:[eE][+-]?\d+)?)/g,
    (match) => {
      if (/^&quot;/.test(match)) {
        if (/:$/.test(match)) return `<span class="j-key">${match}</span>`;
        return `<span class="j-str">${match}</span>`;
      }
      if (/true|false/.test(match)) return `<span class="j-bool">${match}</span>`;
      if (/null/.test(match)) return `<span class="j-null">${match}</span>`;
      return `<span class="j-num">${match}</span>`;
    }
  );
}

function highlightCodeLine(line, ext) {
  const safe = esc(line);
  const comIdx = safe.indexOf("//");
  let codePart = safe;
  let comPart = "";
  if (comIdx !== -1 && !safe.slice(0, comIdx).includes("http:") && !safe.slice(0, comIdx).includes("https:")) {
    codePart = safe.slice(0, comIdx);
    comPart = `<span class="syn-com">${safe.slice(comIdx)}</span>`;
  }

  const kwPattern =
    ext === ".dart"
      ? "\\b(final|const|var|void|async|await|return|if|else|for|in|try|catch|throw|class|extends|super|this|new|true|false|null|is|as|required|late|Future|Stream)\\b"
      : "\\b(const|let|var|async|await|return|if|else|for|of|in|try|catch|throw|new|class|extends|implements|import|export|from|type|interface|private|public|readonly|true|false|null|undefined|typeof)\\b";

  const tokenRe = new RegExp(
    `(&quot;[^&]*?&quot;|'[^']*?'|\`[^\`]*?\`)|(${kwPattern})|\\b([A-Z][A-Za-z0-9_]*)\\b|\\b(\\d+)\\b`,
    "g"
  );

  const styled = codePart.replace(tokenRe, (m, str, kw, typ, num) => {
    if (str) return `<span class="syn-str">${str}</span>`;
    if (kw) return `<span class="syn-kw">${kw}</span>`;
    if (typ) return `<span class="syn-typ">${typ}</span>`;
    if (num) return `<span class="syn-num">${num}</span>`;
    return m;
  });

  return styled + comPart;
}

function esc(str) {
  return String(str ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}
