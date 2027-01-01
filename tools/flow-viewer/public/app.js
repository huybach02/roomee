/**
 * Main Application Controller:
 * Connects Mode 1 (Flow & Data-Trace + Reference Bridge) and Mode 2 (Code Reference Explorer)
 */

import { FlowCanvas } from "./canvas.js";
import { CodeExplorer } from "./explorer.js";
import { renderEdgeInspector, renderNodeInspector, resolveNodeForScenario } from "./inspector.js";

const $ = (id) => document.getElementById(id);

const state = {
  mode: "flow", // 'flow' | 'explore'
  flows: [],
  flow: null,
  scenarioId: null,
  stepIndex: 0,
  selectedType: "node", // 'node' | 'edge'
  selectedId: null,
  hoveredEdgeId: null,
  showCallSites: true,
  activeInnerStepIdx: 0,
  dataViewMode: "steps", // 'steps' | 'compare'
  activeTab: "data", // 'data' | 'code'
  layoutCols: 2,
  autoPan: true,
  expandedCodeCache: new Map(),
};

const canvas = new FlowCanvas(
  {
    viewport: $("canvas-viewport"),
    world: $("canvas-world"),
    lanesLayer: $("lanes-layer"),
    edgesLayer: $("edges-layer"),
    edgeLabelsLayer: $("edge-labels-layer"),
    nodesLayer: $("nodes-layer"),
    zoomLabel: $("zoom-label"),
  },
  {
    onSelectNode: (nodeId) => selectNode(nodeId, false),
    onSelectEdge: (edgeId) => selectEdge(edgeId),
    onHoverEdge: (edgeId) => setHoveredEdge(edgeId),
  }
);

const explorer = new CodeExplorer(
  {
    searchInput: $("explore-search"),
    filters: $("explore-filters"),
    list: $("explore-list"),
    viewport: $("explore-viewport"),
    world: $("explore-world"),
    edgesLayer: $("explore-edges"),
    edgeLabelsLayer: $("explore-edge-labels"),
    cardsLayer: $("explore-cards"),
    emptyState: $("explore-empty"),
    quickStarts: $("explore-quick-starts"),
    statsBadge: $("explore-stats"),
    zoomIn: $("ex-zoom-in"),
    zoomOut: $("ex-zoom-out"),
    zoomLabel: $("ex-zoom-label"),
    fitBtn: $("ex-fit"),
    clearBtn: $("ex-clear"),
    toggleInspBtn: $("ex-toggle-insp"),
    resizer: $("explore-resizer"),
    inspectorPane: $("explore-inspector"),
    inspHeader: $("ex-insp-header"),
    inspBody: $("ex-insp-body"),
  },
  {
    onOpenFlow: async (flowId, nodeId) => {
      await setMode("flow");
      if (state.flow?.id !== flowId) {
        $("flow-select").value = flowId;
        await loadFlow(flowId);
      }
      if (nodeId) selectNode(nodeId, true);
    },
  }
);

async function init() {
  bindToolbar();
  bindResizer();
  bindKeyboard();
  bindSearch();
  await loadFlowList();
}

async function setMode(mode) {
  state.mode = mode;
  const isExplore = mode === "explore";
  $("app").classList.toggle("mode-explore", isExplore);
  $("app").classList.toggle("mode-flow", !isExplore);

  $("mode-btn-flow").classList.toggle("active", !isExplore);
  $("mode-btn-explore").classList.toggle("active", isExplore);
  $("mode-btn-flow").setAttribute("aria-selected", String(!isExplore));
  $("mode-btn-explore").setAttribute("aria-selected", String(isExplore));

  $("flow-mode-root").classList.toggle("hidden", isExplore);
  $("explore-mode-root").classList.toggle("hidden", !isExplore);

  document.querySelectorAll(".flow-only").forEach((el) => el.classList.toggle("hidden", isExplore));
  document.querySelectorAll(".explore-only").forEach((el) => el.classList.toggle("hidden", !isExplore));

  if (isExplore) {
    await explorer.ensureLoaded();
  } else {
    requestAnimationFrame(() => canvas.fitAll(false));
  }
}

async function openSymbolInExplorer(symbolText, fileHint) {
  await setMode("explore");
  // Clean symbol string like "ChatRoutes → ChatController.sendFromListing" or "ChatComposer._send"
  const raw = (symbolText || "").split(/[→/]/).pop().replace(/\([^)]*\)/g, "").trim();
  const methodOnly = raw.includes(".") ? raw.split(".").pop().trim() : raw;

  const trySearch = async (q) => {
    if (!q) return [];
    const res = await fetch(`/api/explore/search?q=${encodeURIComponent(q)}&limit=15`);
    if (!res.ok) return [];
    const data = await res.json();
    return data.results || [];
  };

  let list = await trySearch(raw);
  let exact = list.find((item) => fileHint && item.file === fileHint) || list[0];

  // Fallback for Dart private State classes (e.g. ChatComposer._send -> _ChatComposerState._send in same file)
  if (!exact && methodOnly && methodOnly !== raw) {
    list = await trySearch(methodOnly);
    exact = list.find((item) => fileHint && item.file === fileHint) || list[0];
  }

  if (exact) {
    await explorer.openSymbol(exact.id);
  } else if (raw) {
    $("explore-search").value = methodOnly || raw;
    $("explore-search").dispatchEvent(new Event("input"));
  }
}

function setHoveredEdge(edgeId) {
  if (state.hoveredEdgeId === edgeId) return;
  state.hoveredEdgeId = edgeId;
  if (state.flow && state.mode === "flow") {
    canvas.render(state.flow, state);
  }
}

async function loadFlowList(preferredId = null) {
  const res = await fetch("/api/flows");
  const data = await res.json();
  state.flows = data.flows || [];

  const select = $("flow-select");
  if (state.flows.length === 0) {
    select.innerHTML = `<option value="">Chưa có file docs/flows/*.flow.json</option>`;
    $("inspector-header").innerHTML = `<div class="empty-state">Chưa có file flow nào trong <code>docs/flows/</code>.</div>`;
    return;
  }

  const setupFlows = state.flows.filter((f) => f.category === "setup");
  const featureFlows = state.flows.filter((f) => f.category !== "setup");
  const optHtml = (f) =>
    `<option value="${esc(f.id)}">${esc(f.title)} (${f.nodeCount || 0} bước)</option>`;

  const MODULE_LABELS = {
    auth: "Module Auth & Phiên đăng nhập",
    chat: "Module Chat",
    listing: "Module Tin đăng & Khám phá",
    notification: "Module Thông báo",
    role: "Module Role & Phân quyền",
    staff: "Module Nhân sự (Staff)",
    room: "Module Phòng (Room)",
    workspace: "Module Khu trọ (Workspace)",
    serviceFee: "Module Phí dịch vụ",
  };

  if (setupFlows.length && featureFlows.length) {
    const byModule = new Map();
    for (const f of featureFlows) {
      const key = f.module || "other";
      if (!byModule.has(key)) byModule.set(key, []);
      byModule.get(key).push(f);
    }
    const groupsHtml = [...byModule.entries()]
      .map(([mod, list]) => {
        const label = MODULE_LABELS[mod] || `Module ${mod.charAt(0).toUpperCase()}${mod.slice(1)}`;
        return `<optgroup label="${esc(label)}">${list.map(optHtml).join("")}</optgroup>`;
      })
      .join("");
    select.innerHTML =
      groupsHtml +
      `<optgroup label="Setup &amp; Hạ tầng">${setupFlows.map(optHtml).join("")}</optgroup>`;
  } else {
    select.innerHTML = state.flows.map(optHtml).join("");
  }

  const hashId = location.hash.replace(/^#/, "");
  const initialId =
    preferredId ||
    (state.flows.some((f) => f.id === hashId) ? hashId : state.flows[0].id);
  select.value = initialId;
  await loadFlow(initialId);
}

async function loadFlow(id) {
  const res = await fetch(`/api/flows/${encodeURIComponent(id)}`);
  if (!res.ok) {
    const err = await res.json().catch(() => ({}));
    alert(err.error || `Không thể tải flow ${id}`);
    return;
  }
  const flow = await res.json();
  state.flow = flow;
  state.expandedCodeCache.clear();
  location.hash = id;

  const firstScenario = (flow.scenarios || [])[0];
  state.scenarioId = firstScenario ? firstScenario.id : null;
  state.stepIndex = 0;
  state.selectedType = "node";
  state.selectedId = firstScenario?.steps?.[0]?.nodeId || flow.nodes?.[0]?.id || null;
  state.activeInnerStepIdx = 0;

  updateHealthBadge();
  renderScenarios();
  renderAll();
  requestAnimationFrame(() => canvas.fitAll(false));
}

function updateHealthBadge() {
  const badge = $("health-badge");
  const h = state.flow?._meta?.codeHealth;
  const hiddenCls = state.mode === "explore" ? " hidden" : "";
  if (!h || h.totalRefs === 0) {
    badge.textContent = "0 refs";
    badge.className = `status-pill flow-only${hiddenCls}`;
    return;
  }
  if (h.exact === h.totalRefs) {
    badge.textContent = `${h.exact}/${h.totalRefs} synced`;
    badge.className = `status-pill ok flow-only${hiddenCls}`;
  } else {
    badge.textContent = `${h.exact}/${h.totalRefs} (${h.shifted} shifted, ${h.stale + h.missing} stale)`;
    badge.className = `status-pill warn flow-only${hiddenCls}`;
  }
}

function getActiveScenario() {
  return (state.flow?.scenarios || []).find((s) => s.id === state.scenarioId) || null;
}

function renderScenarios() {
  const wrap = $("scenario-chips");
  const scenarios = state.flow?.scenarios || [];
  wrap.innerHTML = scenarios
    .map(
      (sc) =>
        `<button type="button" class="chip ${sc.id === state.scenarioId ? "active" : ""}" data-sc="${esc(sc.id)}" title="${esc(sc.description || "")}">${esc(sc.title)}</button>`
    )
    .join("");

  wrap.querySelectorAll("[data-sc]").forEach((btn) => {
    btn.addEventListener("click", () => {
      state.scenarioId = btn.dataset.sc;
      state.stepIndex = 0;
      const sc = getActiveScenario();
      state.selectedType = "node";
      state.selectedId = sc?.steps?.[0]?.nodeId || state.flow.nodes?.[0]?.id;
      state.activeInnerStepIdx = 0;
      renderScenarios();
      renderAll();
      if (state.autoPan && state.selectedId) {
        canvas.centerOnNode(state.selectedId, true);
      }
    });
  });
}

function renderBreadcrumbAndPlayer() {
  const sc = getActiveScenario();
  const bc = $("breadcrumb");
  const dots = $("step-dots");
  const counter = $("step-counter");
  const banner = $("step-banner");

  if (!sc || !sc.steps?.length) {
    bc.innerHTML = "";
    dots.innerHTML = "";
    counter.textContent = "—";
    banner.classList.add("hidden");
    $("btn-prev").disabled = true;
    $("btn-next").disabled = true;
    return;
  }

  const maxShow = Math.min(sc.steps.length - 1, state.stepIndex + 1);
  const parts = [];
  for (let i = 0; i <= maxShow; i++) {
    const step = sc.steps[i];
    const node = state.flow.nodes.find((n) => n.id === step.nodeId);
    const label = node ? node.title : step.nodeId;
    parts.push(
      `<button type="button" class="crumb-btn ${i === state.stepIndex ? "current" : ""}" data-step-jump="${i}">${i + 1}. ${esc(label)}</button>`
    );
    if (i < maxShow) parts.push(`<span class="crumb-sep">›</span>`);
  }
  bc.innerHTML = parts.join("");
  bc.querySelectorAll("[data-step-jump]").forEach((b) => {
    b.addEventListener("click", () => goToStep(Number(b.dataset.stepJump)));
  });
  bc.querySelector(".crumb-btn.current")?.scrollIntoView({ inline: "nearest", block: "nearest" });

  counter.textContent = `${state.stepIndex + 1} / ${sc.steps.length}`;
  $("btn-prev").disabled = state.stepIndex <= 0;
  $("btn-next").disabled = state.stepIndex >= sc.steps.length - 1;

  dots.innerHTML = sc.steps
    .map((st, i) => {
      const node = state.flow.nodes.find((n) => n.id === st.nodeId);
      const cls = i === state.stepIndex ? "active" : i < state.stepIndex ? "done" : "";
      return `<button type="button" class="step-dot ${cls}" data-step-jump="${i}" title="Bước ${i + 1}: ${esc(node?.title || st.nodeId)}"></button>`;
    })
    .join("");
  dots.querySelectorAll("[data-step-jump]").forEach((b) => {
    b.addEventListener("click", () => goToStep(Number(b.dataset.stepJump)));
  });

  const curStep = sc.steps[state.stepIndex];
  const stepNote = curStep?.note || curStep?.narration;
  if (stepNote) {
    banner.classList.remove("hidden");
    banner.innerHTML = `<strong>Bước ${state.stepIndex + 1}:</strong>${esc(stepNote)}`;
  } else {
    banner.classList.add("hidden");
  }
}

function renderInspector() {
  if (!state.flow) return;
  const headerEl = $("inspector-header");
  const dataEl = $("panel-data");
  const codeEl = $("panel-code");

  if (state.selectedType === "edge") {
    const edge = (state.flow.edges || []).find((e) => e.id === state.selectedId);
    if (edge) {
      renderEdgeInspector({
        flow: state.flow,
        edge,
        headerEl,
        dataEl,
        codeEl,
        handlers: { onSelectNode: (id) => selectNode(id, true) },
      });
      return;
    }
  }

  const node = (state.flow.nodes || []).find((n) => n.id === state.selectedId);
  if (!node) {
    headerEl.innerHTML = "";
    dataEl.innerHTML = `<div class="empty-state">Bấm vào một node trên sơ đồ để xem vòng đời dữ liệu và mã nguồn.</div>`;
    codeEl.innerHTML = "";
    return;
  }

  const cacheKey = `${node.id}:${state.scenarioId || ""}`;
  const expandedCode = state.expandedCodeCache.get(cacheKey) || null;

  renderNodeInspector({
    flow: state.flow,
    node,
    scenarioId: state.scenarioId,
    dataViewMode: state.dataViewMode,
    activeInnerStepIdx: state.activeInnerStepIdx,
    expandedCode,
    headerEl,
    dataEl,
    codeEl,
    handlers: {
      onSelectNode: (id) => selectNode(id, true),
      onSelectEdge: (id) => selectEdge(id),
      onHoverEdge: (id) => setHoveredEdge(id),
      onOpenInExplorer: (sym, file) => openSymbolInExplorer(sym, file),
      onChangeDataMode: (mode) => {
        state.dataViewMode = mode;
        renderInspector();
      },
      onSelectInnerStep: (idx, switchToCodeIf2Col) => {
        state.activeInnerStepIdx = idx;
        if (switchToCodeIf2Col && state.layoutCols === 2) {
          setTab("code");
        }
        renderInspector();
      },
      onExpandCode: async (start, end) => {
        const eff = resolveNodeForScenario(node, state.scenarioId);
        const file = eff.codeRef?.file;
        if (!file) return;
        const res = await fetch(
          `/api/source?file=${encodeURIComponent(file)}&start=${start}&end=${end}`
        );
        if (!res.ok) return;
        const slice = await res.json();
        slice.status = eff.resolvedCode?.status || "exact";
        slice.lineOffset = eff.resolvedCode?.lineOffset || 0;
        state.expandedCodeCache.set(cacheKey, slice);
        renderInspector();
      },
    },
  });
}

function renderAll() {
  if (!state.flow) return;
  canvas.render(state.flow, state);
  renderBreadcrumbAndPlayer();
  renderInspector();
}

function goToStep(index) {
  const sc = getActiveScenario();
  if (!sc || !sc.steps.length) return;
  state.stepIndex = Math.max(0, Math.min(sc.steps.length - 1, index));
  state.selectedType = "node";
  state.selectedId = sc.steps[state.stepIndex].nodeId;
  state.activeInnerStepIdx = 0;
  renderAll();
  if (state.autoPan) {
    canvas.centerOnNode(state.selectedId, true);
  }
}

function selectNode(nodeId, pan = false) {
  state.selectedType = "node";
  state.selectedId = nodeId;
  state.activeInnerStepIdx = 0;

  const sc = getActiveScenario();
  if (sc) {
    const idx = sc.steps.findIndex((s) => s.nodeId === nodeId);
    if (idx !== -1) state.stepIndex = idx;
  }

  renderAll();
  if (pan) canvas.centerOnNode(nodeId, true);
}

function selectEdge(edgeId) {
  state.selectedType = "edge";
  state.selectedId = edgeId;
  if (state.layoutCols === 2) setTab("data");
  renderAll();
}

function setTab(tab) {
  state.activeTab = tab;
  const app = $("app");
  app.classList.toggle("tab-code", tab === "code");
  document.querySelectorAll("#inspector-tabs .tab-btn").forEach((b) => {
    b.classList.toggle("active", b.dataset.tab === tab);
  });
}

function bindToolbar() {
  $("mode-btn-flow").addEventListener("click", () => setMode("flow"));
  $("mode-btn-explore").addEventListener("click", () => setMode("explore"));

  $("flow-select").addEventListener("change", (e) => {
    if (e.target.value) loadFlow(e.target.value);
  });

  $("btn-prev").addEventListener("click", () => goToStep(state.stepIndex - 1));
  $("btn-next").addEventListener("click", () => goToStep(state.stepIndex + 1));
  $("btn-fit").addEventListener("click", () => canvas.fitAll(true));
  $("btn-zoom-in").addEventListener("click", () => canvas.zoomBy(1.15));
  $("btn-zoom-out").addEventListener("click", () => canvas.zoomBy(0.87));

  $("btn-autopan").addEventListener("click", (e) => {
    state.autoPan = !state.autoPan;
    e.currentTarget.classList.toggle("active", state.autoPan);
  });

  $("btn-callsites").addEventListener("click", (e) => {
    state.showCallSites = !state.showCallSites;
    e.currentTarget.classList.toggle("active", state.showCallSites);
    renderAll();
  });

  $("btn-reload").addEventListener("click", () => {
    if (state.mode === "explore") {
      explorer.reloadIndex(true);
    } else if (state.flow?.id) {
      loadFlow(state.flow.id);
    } else {
      loadFlowList();
    }
  });

  $("btn-layout").addEventListener("click", (e) => {
    state.layoutCols = state.layoutCols === 2 ? 3 : 2;
    const app = $("app");
    app.classList.toggle("layout-3col", state.layoutCols === 3);
    app.classList.toggle("layout-2col", state.layoutCols === 2);
    e.currentTarget.textContent = state.layoutCols === 3 ? "2 cột" : "3 cột";
    requestAnimationFrame(() => canvas.fitAll(true));
  });

  document.querySelectorAll("#inspector-tabs .tab-btn").forEach((btn) => {
    btn.addEventListener("click", () => setTab(btn.dataset.tab));
  });

  const openCast = () => {
    const cast = state.flow?.cast || [];
    const body = $("cast-body");
    const colorMap = {
      sender: "var(--sender)",
      receiver: "var(--receiver)",
      server: "var(--server)",
      accent: "var(--accent)",
      infra: "var(--infra)",
    };
    body.innerHTML = cast.length
      ? cast
          .map(
            (c) => `
          <div class="cast-card" style="--cast-color:${colorMap[c.theme] || "var(--server)"}">
            <b>${esc(c.name)}</b>
            <span>${esc(c.role)}</span>
          </div>`
          )
          .join("")
      : `<div class="empty-state">Flow này chưa khai báo danh sách nhân vật.</div>`;
    $("cast-modal").classList.remove("hidden");
  };
  $("btn-cast").addEventListener("click", openCast);
  $("btn-close-cast").addEventListener("click", () => $("cast-modal").classList.add("hidden"));
  $("cast-modal").addEventListener("click", (e) => {
    if (e.target.id === "cast-modal") $("cast-modal").classList.add("hidden");
  });
}

function bindSearch() {
  const input = $("search-input");
  const list = $("search-results");

  const update = () => {
    const q = input.value.trim().toLowerCase();
    if (!q || !state.flow) {
      list.classList.add("hidden");
      return;
    }

    const matches = (state.flow.nodes || []).filter((n) => {
      const hay = [
        n.title,
        n.symbol,
        n.summary,
        n.codeRef?.file,
        JSON.stringify(n.dataFlow || {}),
      ]
        .join(" ")
        .toLowerCase();
      return hay.includes(q);
    });

    if (!matches.length) {
      list.innerHTML = `<div class="empty-state" style="padding:14px">Không tìm thấy kết quả cho "${esc(q)}"</div>`;
    } else {
      list.innerHTML = matches
        .slice(0, 10)
        .map(
          (n) => `
          <button type="button" class="search-item" data-find-node="${esc(n.id)}">
            <strong>${esc(n.title)}</strong>
            <small>${esc(n.symbol || n.codeRef?.file || n.lane)}</small>
          </button>`
        )
        .join("");
      list.querySelectorAll("[data-find-node]").forEach((btn) => {
        btn.addEventListener("click", () => {
          list.classList.add("hidden");
          input.blur();
          selectNode(btn.dataset.findNode, true);
        });
      });
    }
    list.classList.remove("hidden");
  };

  input.addEventListener("input", update);
  input.addEventListener("focus", update);
  document.addEventListener("click", (e) => {
    if (!e.target.closest(".search-box")) list.classList.add("hidden");
  });
}

function bindResizer() {
  const resizer = $("resizer");
  let dragging = false;

  resizer.addEventListener("pointerdown", (e) => {
    dragging = true;
    resizer.classList.add("active");
    resizer.setPointerCapture(e.pointerId);
  });

  resizer.addEventListener("pointermove", (e) => {
    if (!dragging) return;
    const width = Math.max(360, Math.min(window.innerWidth - 360, window.innerWidth - e.clientX));
    document.documentElement.style.setProperty("--inspector-w", `${width}px`);
  });

  const end = () => {
    dragging = false;
    resizer.classList.remove("active");
  };
  resizer.addEventListener("pointerup", end);
  resizer.addEventListener("pointercancel", end);
}

function bindKeyboard() {
  document.addEventListener("keydown", (e) => {
    const tag = document.activeElement?.tagName;
    if (tag === "INPUT" || tag === "TEXTAREA" || tag === "SELECT") {
      if (e.key === "Escape") {
        document.activeElement.blur();
        $("search-results").classList.add("hidden");
      }
      return;
    }

    if (state.mode === "explore") {
      if (e.key === "f" || e.key === "F") {
        e.preventDefault();
        explorer.fitAll(true);
      } else if (e.key === "/") {
        e.preventDefault();
        $("explore-search").focus();
      }
      return;
    }

    if (e.key === "ArrowRight") {
      e.preventDefault();
      goToStep(state.stepIndex + 1);
    } else if (e.key === "ArrowLeft") {
      e.preventDefault();
      goToStep(state.stepIndex - 1);
    } else if (e.key === "f" || e.key === "F") {
      e.preventDefault();
      canvas.fitAll(true);
    } else if (e.key === "/") {
      e.preventDefault();
      $("search-input").focus();
    } else if (e.key === "Escape") {
      $("cast-modal").classList.add("hidden");
    }
  });
}

function esc(str) {
  return String(str ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

init();
