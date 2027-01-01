/**
 * Interactive 2D Flow Canvas (Swimlanes + Call-Site Anchored Edges + Pan/Zoom)
 */

const THEME_COLOR = {
  sender: "var(--sender)",
  server: "var(--server)",
  infra: "var(--infra)",
  receiver: "var(--receiver)",
  accent: "var(--accent)",
  error: "var(--error)",
};

const MECH_COLOR = {
  direct: "#60a5fa",
  di: "#4cc38a",
  callback: "#a78bfa",
  bloc_event: "#a78bfa",
  http: "#d4a756",
  socket: "#4cc38a",
  queue: "#e08b67",
  sql: "#38bdf8",
};

const NODE_W = 286;
const NODE_BASE_H = 104;
const CALLSITE_ROW_H = 24;
const CALLSITE_BOX_PAD = 10;
const COL_GAP = 124;
const ROW_GAP = 56;
const LANE_HEADER_W = 192;
const LANE_PAD_X = 32;
const LANE_PAD_Y = 30;
const LANE_GAP_Y = 40;
const CANVAS_PAD = 44;

export class FlowCanvas {
  constructor(elements, handlers) {
    this.viewport = elements.viewport;
    this.world = elements.world;
    this.lanesLayer = elements.lanesLayer;
    this.edgesLayer = elements.edgesLayer;
    this.edgeLabelsLayer = elements.edgeLabelsLayer;
    this.nodesLayer = elements.nodesLayer;
    this.zoomLabel = elements.zoomLabel;

    this.onSelectNode = handlers.onSelectNode;
    this.onSelectEdge = handlers.onSelectEdge;
    this.onHoverEdge = handlers.onHoverEdge || (() => {});

    this.tx = 0;
    this.ty = 0;
    this.scale = 1;
    this.layout = null;

    this._drag = null;
    this._bindPanZoom();
  }

  _bindPanZoom() {
    this.viewport.addEventListener("pointerdown", (e) => {
      if (e.target.closest(".node-card") || e.target.closest(".edge-pill") || e.target.closest(".edge-hit")) {
        return;
      }
      this._drag = { x: e.clientX, y: e.clientY, tx: this.tx, ty: this.ty };
      this.viewport.classList.add("dragging");
      this.viewport.setPointerCapture(e.pointerId);
    });

    this.viewport.addEventListener("pointermove", (e) => {
      if (!this._drag) return;
      this.tx = this._drag.tx + (e.clientX - this._drag.x);
      this.ty = this._drag.ty + (e.clientY - this._drag.y);
      this._applyTransform();
    });

    const endDrag = () => {
      this._drag = null;
      this.viewport.classList.remove("dragging");
    };
    this.viewport.addEventListener("pointerup", endDrag);
    this.viewport.addEventListener("pointercancel", endDrag);

    this.viewport.addEventListener(
      "wheel",
      (e) => {
        e.preventDefault();
        const rect = this.viewport.getBoundingClientRect();
        const mx = e.clientX - rect.left;
        const my = e.clientY - rect.top;
        const factor = e.deltaY < 0 ? 1.1 : 0.91;
        this.zoomAt(this.scale * factor, mx, my);
      },
      { passive: false }
    );
  }

  zoomAt(nextScale, pivotX, pivotY) {
    const clamped = Math.max(0.32, Math.min(2.0, nextScale));
    const ratio = clamped / this.scale;
    this.tx = pivotX - (pivotX - this.tx) * ratio;
    this.ty = pivotY - (pivotY - this.ty) * ratio;
    this.scale = clamped;
    this._applyTransform();
  }

  zoomBy(factor) {
    const rect = this.viewport.getBoundingClientRect();
    this.zoomAt(this.scale * factor, rect.width / 2, rect.height / 2);
  }

  _applyTransform(animate = false) {
    const x = Math.round(this.tx);
    const y = Math.round(this.ty);
    const isOne = Math.abs(this.scale - 1) < 0.002;
    this.world.style.transition = animate ? "transform 260ms cubic-bezier(.2,.8,.2,1)" : "none";
    this.world.style.transform = isOne
      ? `translate(${x}px, ${y}px)`
      : `translate(${x}px, ${y}px) scale(${this.scale})`;
    if (this.zoomLabel) {
      this.zoomLabel.textContent = `${Math.round(this.scale * 100)}%`;
    }
  }

  computeLayout(flow, showCallSites = true) {
    const laneNodes = new Map();
    for (const lane of flow.lanes || []) {
      laneNodes.set(lane.id, []);
    }
    for (const node of flow.nodes || []) {
      if (!laneNodes.has(node.lane)) laneNodes.set(node.lane, []);
      laneNodes.get(node.lane).push(node);
    }

    // Group outgoing edges with ref.callSite per node
    const callSitesByNode = new Map();
    for (const edge of flow.edges || []) {
      if (edge.ref?.callSite) {
        if (!callSitesByNode.has(edge.from)) callSitesByNode.set(edge.from, []);
        callSitesByNode.get(edge.from).push(edge);
      }
    }
    for (const list of callSitesByNode.values()) {
      list.sort((a, b) => (a.ref.callSite.line || 0) - (b.ref.callSite.line || 0));
    }

    let maxCols = 1;
    for (const nodes of laneNodes.values()) {
      for (const n of nodes) {
        maxCols = Math.max(maxCols, (n.col || 0) + 1);
      }
    }

    const totalLaneWidth =
      LANE_HEADER_W + LANE_PAD_X + maxCols * NODE_W + Math.max(0, maxCols - 1) * COL_GAP + LANE_PAD_X;

    const lanes = [];
    const nodePos = new Map();
    let curY = CANVAS_PAD;

    for (const lane of flow.lanes || []) {
      const nodes = laneNodes.get(lane.id) || [];
      const rowHeights = new Map();

      for (const n of nodes) {
        const row = n.row || 0;
        const csCount = showCallSites ? (callSitesByNode.get(n.id)?.length || 0) : 0;
        const h = NODE_BASE_H + (csCount > 0 ? CALLSITE_BOX_PAD + csCount * CALLSITE_ROW_H : 0);
        rowHeights.set(row, Math.max(rowHeights.get(row) || NODE_BASE_H, h));
      }

      const maxRow = nodes.reduce((m, n) => Math.max(m, n.row || 0), 0);
      const rowOffsets = [];
      let ry = 0;
      for (let r = 0; r <= maxRow; r++) {
        rowOffsets[r] = ry;
        ry += (rowHeights.get(r) || NODE_BASE_H) + (r < maxRow ? ROW_GAP : 0);
      }

      const laneH = LANE_PAD_Y * 2 + Math.max(NODE_BASE_H, ry);

      lanes.push({
        ...lane,
        x: CANVAS_PAD,
        y: curY,
        w: totalLaneWidth,
        h: laneH,
        color: THEME_COLOR[lane.theme] || "var(--server)",
      });

      for (const n of nodes) {
        const col = n.col || 0;
        const row = n.row || 0;
        const callSites = showCallSites ? callSitesByNode.get(n.id) || [] : [];
        const h = NODE_BASE_H + (callSites.length > 0 ? CALLSITE_BOX_PAD + callSites.length * CALLSITE_ROW_H : 0);
        const x = CANVAS_PAD + LANE_HEADER_W + LANE_PAD_X + col * (NODE_W + COL_GAP);
        const y = curY + LANE_PAD_Y + (rowOffsets[row] || 0);

        // Precompute exact Y anchor for each outgoing call-site row
        const portYByEdge = new Map();
        callSites.forEach((edge, idx) => {
          portYByEdge.set(edge.id, y + NODE_BASE_H + 4 + idx * CALLSITE_ROW_H + CALLSITE_ROW_H / 2);
        });

        nodePos.set(n.id, {
          node: n,
          lane,
          callSites,
          portYByEdge,
          color: THEME_COLOR[n.theme || lane.theme] || "var(--server)",
          x,
          y,
          w: NODE_W,
          h,
          cx: x + NODE_W / 2,
          cy: y + h / 2,
        });
      }

      curY += laneH + LANE_GAP_Y;
    }

    this.layout = {
      lanes,
      nodePos,
      width: totalLaneWidth + CANVAS_PAD * 2,
      height: curY + CANVAS_PAD + 80,
    };
    return this.layout;
  }

  render(flow, state) {
    const showCallSites = state.showCallSites !== false;
    const layout = this.computeLayout(flow, showCallSites);
    this.world.style.width = `${layout.width}px`;
    this.world.style.height = `${layout.height}px`;

    const scenario = (flow.scenarios || []).find((s) => s.id === state.scenarioId) || null;
    const scenarioNodeOrder = new Map();
    const scenarioEdges = new Set();
    const visitedNodes = new Set();

    if (scenario) {
      scenario.steps.forEach((step, idx) => {
        if (!scenarioNodeOrder.has(step.nodeId)) {
          scenarioNodeOrder.set(step.nodeId, idx + 1);
        }
        if (idx < state.stepIndex) visitedNodes.add(step.nodeId);
        if (step.viaEdge) scenarioEdges.add(step.viaEdge);
        if (Array.isArray(step.viaEdges)) step.viaEdges.forEach((id) => scenarioEdges.add(id));
      });
    }

    const activeStep = scenario ? scenario.steps[state.stepIndex] : null;
    const activeEdges = new Set();
    if (activeStep?.viaEdge) activeEdges.add(activeStep.viaEdge);
    if (Array.isArray(activeStep?.viaEdges)) activeStep.viaEdges.forEach((id) => activeEdges.add(id));

    const neighborNodes = new Set();
    const connectedEdges = new Set();
    if (state.selectedType === "node" && state.selectedId) {
      for (const edge of flow.edges || []) {
        if (edge.from === state.selectedId || edge.to === state.selectedId) {
          connectedEdges.add(edge.id);
          neighborNodes.add(edge.from);
          neighborNodes.add(edge.to);
        }
      }
    }

    // 1. Render Swimlanes
    this.lanesLayer.innerHTML = layout.lanes
      .map(
        (l) => `
      <div class="lane-band" style="left:${l.x}px;top:${l.y}px;width:${l.w}px;height:${l.h}px;--lane-color:${l.color}">
        <div class="lane-header">
          <div class="lane-title">${esc(l.title)}</div>
          <div class="lane-sub">${esc(l.subtitle || "")}</div>
        </div>
      </div>`
      )
      .join("");

    // 2. Render Edges (anchored to exact call-site row ports when present!)
    this.edgesLayer.setAttribute("width", String(layout.width));
    this.edgesLayer.setAttribute("height", String(layout.height));

    const defs = `
      <defs>
        <marker id="arrow-default" viewBox="0 0 10 10" refX="8.5" refY="5" markerWidth="6" markerHeight="6" orient="auto">
          <path d="M0 1.5L8.5 5L0 8.5z" fill="#525e73"/>
        </marker>
        <marker id="arrow-active" viewBox="0 0 10 10" refX="8.5" refY="5" markerWidth="6.5" markerHeight="6.5" orient="auto">
          <path d="M0 1.5L8.5 5L0 8.5z" fill="#60a5fa"/>
        </marker>
        <marker id="arrow-connected" viewBox="0 0 10 10" refX="8.5" refY="5" markerWidth="6.5" markerHeight="6.5" orient="auto">
          <path d="M0 1.5L8.5 5L0 8.5z" fill="#60a5fa"/>
        </marker>
        <marker id="arrow-error" viewBox="0 0 10 10" refX="8.5" refY="5" markerWidth="6.5" markerHeight="6.5" orient="auto">
          <path d="M0 1.5L8.5 5L0 8.5z" fill="#e5646e"/>
        </marker>
      </defs>`;

    const edgePaths = [];
    const pillItems = [];

    // Spread vertical arrival X across target card top/bottom so converging edges never collide
    const incomingTopByNode = new Map();
    const incomingBotByNode = new Map();
    for (const edge of flow.edges || []) {
      const a = layout.nodePos.get(edge.from);
      const b = layout.nodePos.get(edge.to);
      if (!a || !b) continue;
      if (Math.abs(a.y - b.y) < 35) continue;
      const goingUp = b.y + b.h < a.y;
      const map = goingUp ? incomingBotByNode : incomingTopByNode;
      if (!map.has(edge.to)) map.set(edge.to, []);
      map.get(edge.to).push({ edgeId: edge.id, srcX: a.cx });
    }
    const targetXByEdge = new Map();
    for (const map of [incomingTopByNode, incomingBotByNode]) {
      for (const [nodeId, list] of map.entries()) {
        const b = layout.nodePos.get(nodeId);
        list.sort((u, v) => u.srcX - v.srcX);
        const n = list.length;
        list.forEach((item, idx) => {
          if (n === 1) {
            targetXByEdge.set(item.edgeId, b.cx);
          } else {
            const pad = 44;
            const span = Math.max(0, b.w - pad * 2);
            targetXByEdge.set(item.edgeId, b.x + pad + (span * idx) / (n - 1));
          }
        });
      }
    }

    for (const edge of flow.edges || []) {
      const a = layout.nodePos.get(edge.from);
      const b = layout.nodePos.get(edge.to);
      if (!a || !b) continue;

      const portY = a.portYByEdge.get(edge.id) ?? null;
      const targetX = targetXByEdge.get(edge.id) ?? null;
      const geom = computeEdgeGeometry(a, b, edge, portY, targetX);
      const isSelected = state.selectedType === "edge" && state.selectedId === edge.id;
      const isHovered = state.hoveredEdgeId === edge.id;
      const isActiveStep = activeEdges.has(edge.id);
      const isInScenario = !scenario || scenarioEdges.has(edge.id);
      const isConnected = connectedEdges.has(edge.id);
      const isDimmed = Boolean(scenario) && !isInScenario && !isSelected && !isConnected && !isHovered;

      const classes = ["edge-path", `kind-${edge.kind || "sync"}`];
      if (isDimmed) classes.push("dimmed");
      else if (isInScenario) classes.push("in-scenario");
      if (isConnected) classes.push("connected");
      if (isActiveStep) classes.push("active-step");
      if (isSelected || isHovered) classes.push("selected");

      let marker = "url(#arrow-default)";
      if (edge.kind === "error" && (isActiveStep || isSelected || isHovered)) marker = "url(#arrow-error)";
      else if (isActiveStep || isSelected || isHovered) marker = "url(#arrow-active)";
      else if (isConnected) marker = "url(#arrow-connected)";

      const dotColor =
        isSelected || isHovered || isActiveStep
          ? "#60a5fa"
          : MECH_COLOR[edge.ref?.mechanism] || "#60a5fa";

      const portDot =
        portY !== null
          ? `<circle cx="${geom.sx}" cy="${geom.sy}" r="${isSelected || isHovered ? 4 : 3}" fill="${dotColor}" opacity="${isDimmed ? 0.2 : 0.9}"/>`
          : "";

      edgePaths.push(
        `<g data-edge="${esc(edge.id)}">
          ${portDot}
          <path class="${classes.join(" ")}" d="${geom.d}" marker-end="${marker}"/>
          <path class="edge-hit" d="${geom.d}" data-edge-click="${esc(edge.id)}"/>
        </g>`
      );

      if (edge.label) {
        const pillCls = ["edge-pill", `kind-${edge.kind || "sync"}`];
        if (isDimmed) pillCls.push("dimmed");
        else if (isInScenario) pillCls.push("in-scenario");
        if (isActiveStep) pillCls.push("active-step");
        if (isSelected || isHovered) pillCls.push("selected");
        const priority = isSelected || isHovered ? 4 : isActiveStep ? 3 : isInScenario ? 2 : 1;
        pillItems.push({
          edge,
          cls: pillCls.join(" "),
          lx: geom.lx,
          ly: geom.ly,
          w: Math.min(180, Math.max(64, edge.label.length * 6.8 + 18)),
          h: 22,
          priority,
        });
      }
    }

    // Resolve pill-vs-card and pill-vs-pill overlaps so labels stay crisp and never clip behind cards
    const cardRects = [...layout.nodePos.values()].map((box) => ({
      x1: box.x - 4,
      y1: box.y - 4,
      x2: box.x + box.w + 4,
      y2: box.y + box.h + 4,
    }));
    const placedPills = [];
    pillItems.sort((a, b) => b.priority - a.priority);
    for (const p of pillItems) {
      const overlapsRect = (cx, cy, r) =>
        cx + p.w / 2 > r.x1 && cx - p.w / 2 < r.x2 && cy + p.h / 2 > r.y1 && cy - p.h / 2 < r.y2;
      const overlapsPlaced = (cx, cy) =>
        placedPills.some(
          (o) =>
            Math.abs(cx - o.lx) < (p.w + o.w) / 2 + 6 &&
            Math.abs(cy - o.ly) < (p.h + o.h) / 2 + 4
        );
      const overlapsCard = (cx, cy) => cardRects.some((r) => overlapsRect(cx, cy, r));

      if (overlapsCard(p.lx, p.ly) || overlapsPlaced(p.lx, p.ly)) {
        const candidates = [
          [0, 22], [0, -22], [0, 40], [0, -40],
          [42, 0], [-42, 0], [42, 22], [-42, 22],
          [0, 58], [0, -58], [84, 0], [-84, 0],
        ];
        let best = null;
        for (const [dx, dy] of candidates) {
          const nx = p.lx + dx;
          const ny = p.ly + dy;
          const hitCard = overlapsCard(nx, ny);
          const hitPill = overlapsPlaced(nx, ny);
          if (!hitCard && !hitPill) {
            best = [nx, ny];
            break;
          }
          if (!hitPill && !best) best = [nx, ny];
        }
        if (best) {
          p.lx = best[0];
          p.ly = best[1];
        }
      }
      placedPills.push(p);
    }

    const pillHtml = pillItems.map(
      (p) =>
        `<button type="button" class="${p.cls}" data-edge-click="${esc(p.edge.id)}" style="left:${Math.round(p.lx)}px;top:${Math.round(p.ly)}px" title="${esc(p.edge.label)} — Bấm để xem cầu nối Reference &amp; payload">${esc(p.edge.label)}</button>`
    );

    this.edgesLayer.innerHTML = defs + edgePaths.join("");
    this.edgeLabelsLayer.innerHTML = pillHtml.join("");

    // 3. Render Nodes (with Call-Site Reference rows inside!)
    const nodesHtml = [];
    for (const [id, box] of layout.nodePos.entries()) {
      const n = box.node;
      const isSelected = state.selectedType === "node" && state.selectedId === id;
      const stepNum = scenarioNodeOrder.get(id);
      const isInScenario = !scenario || Boolean(stepNum);
      const isNeighbor = neighborNodes.has(id) && !isSelected;
      const isDimmed = Boolean(scenario) && !isInScenario && !isSelected && !isNeighbor;

      const cls = ["node-card"];
      if (isDimmed) cls.push("dimmed");
      if (isInScenario && scenario) cls.push("in-scenario");
      if (isNeighbor) cls.push("neighbor");
      if (visitedNodes.has(id) && !isSelected) cls.push("visited");
      if (isSelected) cls.push("selected");

      const codeStatus = n.resolvedCode?.status;
      const warnIcon =
        codeStatus && codeStatus !== "exact"
          ? `<span class="node-warn" title="Code tham chiếu có thay đổi (${codeStatus})">!</span>`
          : "";

      const stepBadge = stepNum ? `<span class="step-pill">${stepNum}</span>` : "";
      const ioHtml = n.miniIO
        ? `<div class="node-io"><span>${esc(n.miniIO.in || "")}</span><span>→</span><span class="io-out">${esc(n.miniIO.out || "")}</span></div>`
        : "";

      const callSitesHtml =
        box.callSites.length > 0
          ? `<div class="node-callsites">
              ${box.callSites
                .map((edge) => {
                  const cs = edge.ref.callSite;
                  const mechColor = MECH_COLOR[edge.ref.mechanism] || "#7cc4ff";
                  const isEdgeAct =
                    (state.selectedType === "edge" && state.selectedId === edge.id) ||
                    state.hoveredEdgeId === edge.id ||
                    activeEdges.has(edge.id);
                  const exactSrcLine = edge.ref.resolvedCallSite?.lines
                    ?.find((l) => l.n === Number(cs.line))
                    ?.text?.trim();
                  const csCode = cs.code || exactSrcLine || cs.anchor || edge.label || "";
                  return `<button type="button" class="cs-row ${isEdgeAct ? "active" : ""}" data-cs-edge="${esc(edge.id)}" style="--mech:${mechColor}" title="Dòng ${cs.line}: ${esc(csCode)} — Bấm để xem cầu nối Reference">
                    <span class="cs-ln">L${cs.line}</span>
                    <span class="cs-code">${esc(csCode)}</span>
                    <span class="cs-port"></span>
                  </button>`;
                })
                .join("")}
            </div>`
          : "";

      nodesHtml.push(`
        <div class="${cls.join(" ")}" data-node-click="${esc(id)}"
             style="left:${box.x}px;top:${box.y}px;width:${box.w}px;height:${box.h}px;--node-color:${box.color}">
          <div class="node-head-box">
            <div class="node-top">
              <span class="node-kind"><span class="node-kind-dot"></span>${esc(n.kind || "step")}</span>
              <div class="node-badges">${warnIcon}${stepBadge}</div>
            </div>
            <div class="node-title">${esc(n.title)}</div>
            <div class="node-symbol" title="${esc(n.symbol || "")}">${esc(n.symbol || "")}</div>
            ${ioHtml}
          </div>
          ${callSitesHtml}
        </div>
      `);
    }
    this.nodesLayer.innerHTML = nodesHtml.join("");

    // Click & hover handlers
    this.nodesLayer.querySelectorAll("[data-node-click]").forEach((el) => {
      el.addEventListener("click", (e) => {
        if (e.target.closest("[data-cs-edge]")) return;
        e.stopPropagation();
        this.onSelectNode(el.dataset.nodeClick);
      });
    });

    this.nodesLayer.querySelectorAll("[data-cs-edge]").forEach((btn) => {
      btn.addEventListener("click", (e) => {
        e.stopPropagation();
        this.onSelectEdge(btn.dataset.csEdge);
      });
      btn.addEventListener("mouseenter", () => this.onHoverEdge(btn.dataset.csEdge));
      btn.addEventListener("mouseleave", () => this.onHoverEdge(null));
    });

    const bindEdgeEl = (el) => {
      el.addEventListener("click", (e) => {
        e.stopPropagation();
        this.onSelectEdge(el.dataset.edgeClick);
      });
      el.addEventListener("mouseenter", () => this.onHoverEdge(el.dataset.edgeClick));
      el.addEventListener("mouseleave", () => this.onHoverEdge(null));
    };
    this.edgesLayer.querySelectorAll("[data-edge-click]").forEach(bindEdgeEl);
    this.edgeLabelsLayer.querySelectorAll("[data-edge-click]").forEach(bindEdgeEl);
  }

  fitAll(animate = true) {
    if (!this.layout) return;
    const rect = this.viewport.getBoundingClientRect();
    if (!rect.width || !rect.height) return;
    const padX = 28;
    const padTop = 44;
    const padBottom = 104;
    const availW = Math.max(200, rect.width - padX * 2);
    const availH = Math.max(200, rect.height - padTop - padBottom);
    const fitScale = Math.min(availW / this.layout.width, availH / this.layout.height, 1.02);
    this.scale = Math.max(0.35, fitScale);
    this.tx = (rect.width - this.layout.width * this.scale) / 2;
    this.ty = padTop + (availH - this.layout.height * this.scale) / 2;
    this._applyTransform(animate);
  }

  centerOnNode(nodeId, animate = true) {
    if (!this.layout) return;
    const box = this.layout.nodePos.get(nodeId);
    if (!box) return;
    const rect = this.viewport.getBoundingClientRect();
    if (!rect.width || !rect.height) return;
    if (this.scale < 0.72) this.scale = 0.86;
    this.tx = rect.width / 2 - box.cx * this.scale;
    this.ty = (rect.height - 90) / 2 - box.cy * this.scale;
    this._applyTransform(animate);
  }
}

function computeEdgeGeometry(a, b, edge, portY = null, targetX = null) {
  const sameRow = Math.abs(a.y - b.y) < 35;
  const goingUp = b.y + b.h < a.y;

  let sx, sy, ex, ey, d, lx, ly;

  if (portY !== null) {
    // Anchor cleanly at the exact call-site row port on the left or right edge of card A
    const targetIsLeft = b.cx < a.cx - 30;
    const directlyBelowOrAbove = Math.abs(b.cx - a.cx) <= 30;
    sx = targetIsLeft ? a.x : a.x + a.w;
    sy = portY;

    if (sameRow) {
      ex = targetIsLeft ? b.x + b.w : b.x;
      ey = b.y + 34;
      const midX = (sx + ex) / 2;
      const dist = Math.abs(ex - sx);
      const skipsCard = dist > COL_GAP + 60;
      const arcY = skipsCard ? -Math.max(54, Math.min(96, dist * 0.14)) : 0;
      d = `M ${sx} ${sy} C ${midX} ${sy + arcY}, ${midX} ${ey + arcY}, ${ex} ${ey}`;
      lx = midX;
      ly = skipsCard ? Math.min(a.y, b.y) - 18 : (sy + ey) / 2;
    } else {
      ex = targetX !== null ? targetX : b.cx;
      ey = goingUp ? b.y + b.h : b.y;
      const outDir = targetIsLeft ? -1 : 1;
      const stub = directlyBelowOrAbove ? 30 : 44;
      const c1x = sx + outDir * stub;
      const c1y = goingUp ? sy - 10 : sy + 12;
      const c2x = ex;
      const c2y = goingUp ? ey + 46 : ey - 46;
      d = `M ${sx} ${sy} C ${c1x} ${c1y}, ${c2x} ${c2y}, ${ex} ${ey}`;
      // Place label in open corridor between source card and target card
      lx = 0.125 * sx + 0.375 * c1x + 0.375 * c2x + 0.125 * ex;
      ly = 0.125 * sy + 0.375 * c1y + 0.375 * c2y + 0.125 * ey;
      if (!goingUp && ly < a.y + a.h + 14) {
        ly = Math.min(ey - 16, (a.y + a.h + ey) / 2);
      } else if (goingUp && ly > a.y - 14) {
        ly = Math.max(ey + 16, (a.y + ey) / 2);
      }
    }
    return { sx, sy, d, lx, ly };
  }

  // Fallback when call-site rows are hidden or edge has no ref.callSite
  if (sameRow) {
    const goRight = b.cx >= a.cx;
    sx = goRight ? a.x + a.w : a.x;
    sy = a.cy;
    ex = goRight ? b.x : b.x + b.w;
    ey = b.cy;
    const midX = (sx + ex) / 2;
    const dist = Math.abs(ex - sx);
    const skipsCard = dist > COL_GAP + 60;
    const arcY = skipsCard ? -Math.max(54, Math.min(96, dist * 0.14)) : 0;
    d = `M ${sx} ${sy} C ${midX} ${sy + arcY}, ${midX} ${ey + arcY}, ${ex} ${ey}`;
    lx = midX;
    ly = skipsCard ? Math.min(a.y, b.y) - 18 : (sy + ey) / 2;
  } else if (goingUp) {
    const offset = edge.kind === "return" ? 26 : -26;
    sx = a.x + a.w / 2 + offset;
    sy = a.y;
    ex = targetX !== null ? targetX : b.x + b.w / 2 + offset;
    ey = b.y + b.h;
    const bendX = Math.max(sx, ex) + (Math.abs(sx - ex) < 40 ? 90 : 35);
    d = `M ${sx} ${sy} C ${bendX} ${sy - 40}, ${bendX} ${ey + 40}, ${ex} ${ey}`;
    lx = (sx + ex) / 2 + (bendX - (sx + ex) / 2) * 0.72;
    ly = (sy + ey) / 2;
  } else {
    sx = a.cx;
    sy = a.y + a.h;
    ex = targetX !== null ? targetX : b.cx;
    ey = b.y;
    const dy = Math.max(36, (ey - sy) * 0.48);
    d = `M ${sx} ${sy} C ${sx} ${sy + dy}, ${ex} ${ey - dy}, ${ex} ${ey}`;
    lx = 0.125 * sx + 0.375 * sx + 0.375 * ex + 0.125 * ex;
    ly = 0.125 * sy + 0.375 * (sy + dy) + 0.375 * (ey - dy) + 0.125 * ey;
  }

  return { sx, sy, d, lx, ly };
}

function esc(str) {
  return String(str ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}
