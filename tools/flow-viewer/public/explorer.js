/**
 * Layer 2: Interactive Code Reference Explorer
 * - Live TS & Dart floating code panes connected by exact-line reference edges
 * - Clickable edges (with argument count pills) & Card Inspector showing:
 *   1. Data passed between functions (automatic 1-to-1 argument -> parameter mapping + sample data + flow payloads)
 *   2. Step-by-step logic explanation (rich flow/custom notes when available + automatic AST step breakdown for any symbol)
 *   3. Click any step -> highlights & scrolls to the exact line inside the floating Code Card!
 */

const DEFAULT_CARD_W = 480;
const DEFAULT_BODY_H = 340;
const MIN_CARD_W = 340;
const MAX_CARD_W = 1440;
const MAX_AUTO_W = 1160;
const MIN_BODY_H = 100;
const MAX_BODY_H = 2400;
const MAX_AUTO_H = 1500;
const CARD_HEAD_H = 54;
const CARD_GAP_X = 84;
const CARD_GAP_Y = 38;
const COL_SPACING = 560;

const EDGE_PALETTE = [
  "#4daafc", // Blue
  "#4ec9b0", // Teal
  "#e5a95c", // Amber
  "#c586c0", // Orchid
  "#6ee7b7", // Mint
  "#f48771", // Coral
  "#a78bfa", // Violet
  "#dcdcaa", // Gold
  "#38bdf8", // Sky
  "#fb7185", // Rose
];

const MECH_META = {
  direct: { label: "Direct", color: "#60a5fa" },
  di: { label: "DI", color: "#4cc38a" },
  nested: { label: "Nested", color: "#a78bfa" },
  route: { label: "Route/MW", color: "#d4a756" },
  config: { label: "Config", color: "#e08b67" },
  bloc_event: { label: "BLoC Event", color: "#a78bfa" },
  static: { label: "Static", color: "#98a2b3" },
};

export class CodeExplorer {
  constructor(elements, handlers = {}) {
    this.el = elements;
    this.onOpenFlow = handlers.onOpenFlow || (() => {});
    this.indexData = null;
    this.langFilter = "all";
    this.query = "";

    this.cards = new Map(); // symbolId -> { detail, x, y, collapsed, el }
    this.selected = null; // { type: 'card', id } | { type: 'link', sourceId, line, targetId }
    this.activeHighlight = null; // { symbolId, startLine, endLine }
    this.inspectorOpen = true;

    this.tx = 40;
    this.ty = 40;
    this.scale = 1;
    this._panDrag = null;
    this._cardDrag = null;
    this._cardResize = null;
    this._activePopover = null;
    this._hoveredLinkKey = null;
    this.typeNames = new Set();
    this._typeCache = new Map();
    this._typeTooltip = null;
    this._typeHistory = [];
    this._typeAnchorRect = null;

    this._bindEvents();
    this._renderInspector();
  }

  async ensureLoaded() {
    if (this.indexData) return;
    await this.reloadIndex(false);
  }

  async reloadIndex(forceRefresh = false) {
    try {
      if (forceRefresh) {
        const refRes = await fetch("/api/explore/refresh");
        if (!refRes.ok) throw new Error(`HTTP ${refRes.status}`);
      }
      const res = await fetch("/api/explore/index");
      if (!res.ok) throw new Error(`HTTP ${res.status} tại /api/explore/index`);
      this.indexData = await res.json();
      this.typeNames = new Set(this.indexData.typeNames || []);
      this._typeCache.clear();
      if (this.el.statsBadge && this.indexData.stats) {
        const s = this.indexData.stats;
        this.el.statsBadge.className = "status-pill ok explore-only";
        this.el.statsBadge.textContent = `${s.symbolCount} symbols · ${s.tsFiles} TS / ${s.dartFiles} Dart`;
      }
      this._renderSidebar();
      this._renderQuickStarts();
      if (forceRefresh && this.cards.size > 0) {
        for (const id of [...this.cards.keys()]) {
          const resSym = await fetch(`/api/explore/symbol?id=${encodeURIComponent(id)}`);
          if (resSym.ok) this.cards.get(id).detail = await resSym.json();
        }
        this._renderCanvas();
        this._renderInspector();
      }
    } catch (err) {
      if (this.el.statsBadge) {
        this.el.statsBadge.className = "status-pill warn explore-only";
        this.el.statsBadge.textContent = "Server restart required";
      }
      const msg = `Không gọi được API Code Explorer (${err.message}). Hãy dừng (Ctrl+C) và chạy lại: node tools/flow-viewer/server.mjs`;
      this.el.list.innerHTML = `<div class="empty-state" style="text-align:left;line-height:1.6">${esc(msg)}</div>`;
      this.el.quickStarts.innerHTML = `<div style="color:var(--chg-fg);font-size:12.5px">${esc(msg)}</div>`;
    }
  }

  _bindEvents() {
    this.el.searchInput.addEventListener("input", () => {
      this.query = this.el.searchInput.value.trim().toLowerCase();
      this._renderSidebar();
    });

    this.el.filters.querySelectorAll("[data-lang]").forEach((btn) => {
      btn.addEventListener("click", () => {
        this.langFilter = btn.dataset.lang;
        this.el.filters.querySelectorAll("[data-lang]").forEach((b) => {
          b.classList.toggle("active", b === btn);
        });
        this._renderSidebar();
      });
    });

    const vp = this.el.viewport;
    vp.addEventListener("pointerdown", (e) => {
      if (e.button !== 0 && e.button !== 1) return;
      const isMiddle = e.button === 1;
      if (!isMiddle && (e.target.closest(".ex-card") || e.target.closest(".edge-pill") || e.target.closest(".ex-edge-hit"))) {
        return;
      }
      e.preventDefault();
      window.getSelection()?.removeAllRanges();
      this._closePopover();
      this._closeTypeTooltip();
      this._panDrag = { x: e.clientX, y: e.clientY, tx: this.tx, ty: this.ty };
      vp.classList.add("dragging");
      try { vp.setPointerCapture(e.pointerId); } catch {}
    });

    const onMove = (e) => {
      if (this._panDrag) {
        this.tx = this._panDrag.tx + (e.clientX - this._panDrag.x);
        this.ty = this._panDrag.ty + (e.clientY - this._panDrag.y);
        this._applyTransform();
      } else if (this._cardDrag) {
        const card = this.cards.get(this._cardDrag.id);
        if (!card) return;
        card.userMoved = true;
        const dx = (e.clientX - this._cardDrag.x) / this.scale;
        const dy = (e.clientY - this._cardDrag.y) / this.scale;
        card.x = Math.round(this._cardDrag.origX + dx);
        card.y = Math.round(this._cardDrag.origY + dy);
        if (card.el) {
          card.el.style.left = `${card.x}px`;
          card.el.style.top = `${card.y}px`;
        }
        this._redrawEdges();
      } else if (this._cardResize) {
        const r = this._cardResize;
        const card = this.cards.get(r.id);
        if (!card) return;
        const dx = (e.clientX - r.x) / this.scale;
        const dy = (e.clientY - r.y) / this.scale;
        if (r.axis === "x" || r.axis === "xy") {
          card.w = Math.max(MIN_CARD_W, Math.min(MAX_CARD_W, Math.round(r.origW + dx)));
          if (card.el) card.el.style.width = `${card.w}px`;
        }
        if (r.axis === "y" || r.axis === "xy") {
          card.bodyH = Math.max(MIN_BODY_H, Math.min(MAX_BODY_H, Math.round(r.origH + dy)));
          const bodyEl = card.el?.querySelector(".ex-card-body");
          if (bodyEl) {
            bodyEl.style.height = `${card.bodyH}px`;
            bodyEl.style.maxHeight = `${card.bodyH}px`;
          }
        }
        this._redrawEdges();
      }
    };

    const endDrag = () => {
      if (!this._panDrag && !this._cardDrag && !this._cardResize) return;
      this._panDrag = null;
      this._cardDrag = null;
      this._cardResize = null;
      vp.classList.remove("dragging");
    };
    window.addEventListener("pointermove", onMove);
    window.addEventListener("pointerup", endDrag);
    window.addEventListener("pointercancel", endDrag);
    window.addEventListener("blur", endDrag);

    vp.addEventListener(
      "wheel",
      (e) => {
        const body = e.target.closest(".ex-card-body");
        if (body && body.scrollHeight > body.clientHeight && !e.ctrlKey && !e.metaKey) {
          return;
        }
        e.preventDefault();
        const rect = vp.getBoundingClientRect();
        const mx = e.clientX - rect.left;
        const my = e.clientY - rect.top;
        const factor = e.deltaY < 0 ? 1.1 : 0.91;
        this.zoomAt(this.scale * factor, mx, my);
      },
      { passive: false }
    );

    this.el.zoomIn.addEventListener("click", () => this.zoomBy(1.15));
    this.el.zoomOut.addEventListener("click", () => this.zoomBy(0.87));
    this.el.fitBtn.addEventListener("click", () => this.fitAll(true));
    this.el.clearBtn.addEventListener("click", () => {
      this.cards.clear();
      this.selected = null;
      this.activeHighlight = null;
      this._renderSidebar();
      this._renderCanvas();
      this._renderInspector();
    });

    this.el.toggleInspBtn?.addEventListener("click", () => {
      this.inspectorOpen = !this.inspectorOpen;
      this.el.toggleInspBtn.classList.toggle("active", this.inspectorOpen);
      this.el.inspectorPane.classList.toggle("collapsed", !this.inspectorOpen);
      this.el.resizer?.classList.toggle("hidden", !this.inspectorOpen);
    });

    // Clickable type tokens inside Inspector (Params table, Return bar, Link bindings)
    this.el.inspBody?.addEventListener("click", (e) => {
      const typeEl = e.target.closest(".syn-typ-link");
      if (!typeEl) return;
      if (window.getSelection()?.toString()) return;
      e.stopPropagation();
      const fromFile = typeEl.dataset.fromFile || "";
      this._openTypeTooltip(typeEl.dataset.typeName, fromFile, typeEl, false);
    });

    // Dismiss type tooltip on outside click or Escape
    document.addEventListener("pointerdown", (e) => {
      if (!this._typeTooltip) return;
      if (e.target.closest(".ex-type-tooltip") || e.target.closest(".syn-typ-link")) return;
      this._closeTypeTooltip();
    });
    window.addEventListener("keydown", (e) => {
      if (e.key === "Escape") {
        this._closeTypeTooltip();
        this._closePopover();
      }
    });

    // Explorer resizer
    if (this.el.resizer) {
      let dragging = false;
      this.el.resizer.addEventListener("pointerdown", (e) => {
        dragging = true;
        this.el.resizer.classList.add("active");
        this.el.resizer.setPointerCapture(e.pointerId);
      });
      this.el.resizer.addEventListener("pointermove", (e) => {
        if (!dragging) return;
        const width = Math.max(340, Math.min(window.innerWidth - 480, window.innerWidth - e.clientX));
        document.documentElement.style.setProperty("--explore-insp-w", `${width}px`);
      });
      const endR = () => {
        dragging = false;
        this.el.resizer.classList.remove("active");
      };
      this.el.resizer.addEventListener("pointerup", endR);
      this.el.resizer.addEventListener("pointercancel", endR);
    }
  }

  zoomAt(nextScale, pivotX, pivotY) {
    const clamped = Math.max(0.3, Math.min(1.8, nextScale));
    const ratio = clamped / this.scale;
    this.tx = pivotX - (pivotX - this.tx) * ratio;
    this.ty = pivotY - (pivotY - this.ty) * ratio;
    this.scale = clamped;
    this._applyTransform();
  }

  zoomBy(factor) {
    const rect = this.el.viewport.getBoundingClientRect();
    this.zoomAt(this.scale * factor, rect.width / 2, rect.height / 2);
  }

  _applyTransform(animate = false) {
    const x = Math.round(this.tx);
    const y = Math.round(this.ty);
    const isOne = Math.abs(this.scale - 1) < 0.002;
    this.el.world.style.transition = animate ? "transform 240ms cubic-bezier(.2,.8,.2,1)" : "none";
    this.el.world.style.transform = isOne
      ? `translate(${x}px, ${y}px)`
      : `translate(${x}px, ${y}px) scale(${this.scale})`;
    this.el.zoomLabel.textContent = `${Math.round(this.scale * 100)}%`;
  }

  _renderQuickStarts() {
    if (!this.indexData) return;
    const picks = [
      "ChatController.sendFromListing",
      "ChatService.sendFromListing",
      "ChatMessageService.sendMessage",
      "ConversationBloc._deliver",
      "bootstrap",
      "main",
    ];
    const buttons = [];
    for (const label of picks) {
      for (const f of this.indexData.files) {
        const sym = f.symbols.find((s) => s.label === label);
        if (sym) {
          buttons.push(
            `<button type="button" class="btn btn-sm" data-quick-open="${esc(sym.id)}">
              <span class="lang-tag ${f.lang}">${f.lang.toUpperCase()}</span>
              ${esc(sym.label)}
            </button>`
          );
          break;
        }
      }
    }
    this.el.quickStarts.innerHTML = buttons.join("");
    this.el.quickStarts.querySelectorAll("[data-quick-open]").forEach((btn) => {
      btn.addEventListener("click", () => this.openSymbol(btn.dataset.quickOpen));
    });
  }

  _renderSidebar() {
    if (!this.indexData) return;
    const files = this.indexData.files.filter((f) => {
      if (this.langFilter !== "all" && f.lang !== this.langFilter) return false;
      if (!this.query) return true;
      if (f.file.toLowerCase().includes(this.query)) return true;
      return f.symbols.some((s) => s.label.toLowerCase().includes(this.query));
    });

    if (!files.length) {
      this.el.list.innerHTML = `<div class="empty-state">Không tìm thấy hàm nào khớp "${esc(this.query)}".</div>`;
      return;
    }

    const html = [];
    let renderedSymbols = 0;
    const maxSymbols = this.query ? 180 : 120;

    for (const f of files) {
      const syms = this.query
        ? f.symbols.filter(
            (s) =>
              s.label.toLowerCase().includes(this.query) ||
              f.file.toLowerCase().includes(this.query)
          )
        : f.symbols;
      if (!syms.length) continue;

      const shortPath = f.file.replace(/^_backend\/src\//, "").replace(/^lib\//, "");
      html.push(`<div class="ex-file-group">
        <div class="ex-file-head">
          <span class="lang-tag ${f.lang}">${f.lang.toUpperCase()}</span>
          <span title="${esc(f.file)}">${esc(shortPath)}</span>
        </div>
        <div class="ex-file-syms">
          ${syms
            .map((s) => {
              const isOpen = this.cards.has(s.id);
              return `<button type="button" class="ex-sym-btn ${isOpen ? "open" : ""}" data-open-sym="${esc(s.id)}" title="${isOpen ? "Bấm lại để bỏ chọn và đóng card" : "Bấm để mở card trên canvas"}">
                <span class="ex-sym-name">${esc(s.label)}</span>
                <span class="ex-sym-counts" title="Số hàm gọi vào / gọi ra">←${s.inCount} · ${s.outCount}→</span>
              </button>`;
            })
            .join("")}
        </div>
      </div>`);

      renderedSymbols += syms.length;
      if (renderedSymbols >= maxSymbols) {
        html.push(
          `<div class="ex-more-hint">Đang hiển thị ${renderedSymbols} hàm đầu tiên — nhập tên hàm hoặc module vào ô tìm kiếm để lọc nhanh hơn.</div>`
        );
        break;
      }
    }

    const prevScroll = this.el.list.scrollTop;
    this.el.list.innerHTML = html.join("");
    this.el.list.scrollTop = prevScroll;
    this.el.list.querySelectorAll("[data-open-sym]").forEach((btn) => {
      btn.addEventListener("click", () => {
        const symId = btn.dataset.openSym;
        if (this.cards.has(symId)) {
          this.closeSymbol(symId);
        } else {
          this.openSymbol(symId);
        }
      });
    });
  }

  closeSymbol(symbolId) {
    if (!this.cards.has(symbolId)) return;
    this._closePopover();
    this.cards.delete(symbolId);
    if (
      this.selected?.id === symbolId ||
      this.selected?.sourceId === symbolId ||
      this.selected?.targetId === symbolId
    ) {
      const next = this.cards.keys().next().value || null;
      this.selected = next ? { type: "card", id: next } : null;
    }
    if (this.activeHighlight?.symbolId === symbolId) {
      this.activeHighlight = null;
    }
    this._renderSidebar();
    this._renderCanvas();
    this._renderInspector();
  }

  _estimateAutoSize(detail) {
    const lines = detail?.lines || [];
    const chipsByLine = new Map();
    for (const r of detail?.outgoing || []) {
      if (!chipsByLine.has(r.line)) chipsByLine.set(r.line, []);
      chipsByLine.get(r.line).push(r);
    }
    let maxW = (detail?.label?.length || 12) * 8.2 + 210;
    for (const ln of lines) {
      let lineW = 56 + (ln.text?.length || 0) * 7.8 + 26;
      for (const r of chipsByLine.get(ln.n) || []) {
        lineW += (r.targetLabel?.length || 8) * 6.8 + 42;
      }
      if (lineW > maxW) maxW = lineW;
    }
    const w = Math.max(MIN_CARD_W, Math.min(MAX_AUTO_W, Math.ceil(maxW)));
    const bodyH = Math.max(MIN_BODY_H, Math.min(MAX_AUTO_H, Math.ceil(lines.length * 21 + 20)));
    return { w, bodyH };
  }

  _getCardRect(card) {
    const w = card.w || card.el?.offsetWidth || DEFAULT_CARD_W;
    const h =
      card.el?.offsetHeight ||
      (card.collapsed ? CARD_HEAD_H : CARD_HEAD_H + (card.bodyH || DEFAULT_BODY_H));
    return { x: card.x, y: card.y, w, h };
  }

  _findNonOverlappingPos(startX, startY, newW, newH, excludeId = null) {
    const existing = [];
    for (const [cid, c] of this.cards.entries()) {
      if (cid === excludeId) continue;
      existing.push(this._getCardRect(c));
    }
    let x = Math.round(startX);
    let y = Math.round(startY);
    for (let guard = 0; guard < 120; guard++) {
      const hit = existing.find(
        (r) =>
          x < r.x + r.w + CARD_GAP_X &&
          x + newW + CARD_GAP_X > r.x &&
          y < r.y + r.h + CARD_GAP_Y &&
          y + newH + CARD_GAP_Y > r.y
      );
      if (!hit) break;
      y = Math.round(hit.y + hit.h + CARD_GAP_Y);
    }
    return { x, y };
  }

  _resolveCallLine(parentId, childId, direction, explicitLine = null) {
    if (Number.isFinite(explicitLine) && explicitLine > 0) return explicitLine;
    const parent = parentId ? this.cards.get(parentId) : null;
    if (!parent?.detail) return Number.MAX_SAFE_INTEGER;
    if (direction === "right") {
      const hit = (parent.detail.outgoing || []).find((r) => r.targetId === childId);
      return hit ? hit.line : Number.MAX_SAFE_INTEGER;
    }
    const hit = (parent.detail.incoming || []).find((r) => r.sourceId === childId);
    return hit ? hit.line : Number.MAX_SAFE_INTEGER;
  }

  _reflowSiblings(parentId, direction) {
    if (!parentId || !this.cards.has(parentId)) return;
    const parent = this.cards.get(parentId);
    const pr = this._getCardRect(parent);

    const siblings = [];
    for (const [cid, c] of this.cards.entries()) {
      if (c.parentId === parentId && c.direction === direction && !c.userMoved) {
        siblings.push({ id: cid, card: c });
      }
    }
    if (siblings.length === 0) return;

    siblings.sort((a, b) => (a.card.callLine ?? Infinity) - (b.card.callLine ?? Infinity));

    const siblingIds = new Set(siblings.map((s) => s.id));
    const fixedRects = [];
    for (const [cid, c] of this.cards.entries()) {
      if (!siblingIds.has(cid)) fixedRects.push(this._getCardRect(c));
    }

    let curY = pr.y;
    for (const { card } of siblings) {
      const r = this._getCardRect(card);
      const x = direction === "left" ? pr.x - (r.w + CARD_GAP_X) : pr.x + pr.w + CARD_GAP_X;
      let y = Math.round(curY);
      for (let guard = 0; guard < 120; guard++) {
        const hit = fixedRects.find(
          (o) =>
            x < o.x + o.w + CARD_GAP_X &&
            x + r.w + CARD_GAP_X > o.x &&
            y < o.y + o.h + CARD_GAP_Y &&
            y + r.h + CARD_GAP_Y > o.y
        );
        if (!hit) break;
        y = Math.round(hit.y + hit.h + CARD_GAP_Y);
      }
      card.x = Math.round(x);
      card.y = y;
      if (card.el) {
        card.el.style.left = `${card.x}px`;
        card.el.style.top = `${card.y}px`;
      }
      fixedRects.push({ x: card.x, y: card.y, w: r.w, h: r.h });
      curY = card.y + r.h + CARD_GAP_Y;
    }
    this._redrawEdges();
  }

  async openSymbol(symbolId, relativeTo = null, direction = "right", callLine = null) {
    this._closePopover();
    if (this.cards.has(symbolId)) {
      this._selectCard(symbolId, true);
      return;
    }

    const res = await fetch(`/api/explore/symbol?id=${encodeURIComponent(symbolId)}`);
    if (!res.ok) return;
    const detail = await res.json();

    const { w: newW, bodyH: newBodyH } = this._estimateAutoSize(detail);
    const newH = CARD_HEAD_H + newBodyH;
    const resolvedLine = relativeTo ? this._resolveCallLine(relativeTo, symbolId, direction, callLine) : null;
    let startX = 60;
    let startY = 60;
    if (relativeTo && this.cards.has(relativeTo)) {
      const parent = this.cards.get(relativeTo);
      const pr = this._getCardRect(parent);
      startX = direction === "left" ? pr.x - (newW + CARD_GAP_X) : pr.x + pr.w + CARD_GAP_X;
      startY = pr.y;
    } else if (this.cards.size > 0) {
      let maxRight = 0;
      for (const c of this.cards.values()) {
        const r = this._getCardRect(c);
        maxRight = Math.max(maxRight, r.x + r.w);
      }
      startX = maxRight + CARD_GAP_X;
      startY = 60;
    }
    const { x, y } = this._findNonOverlappingPos(startX, startY, newW, newH);

    this.cards.set(symbolId, {
      detail,
      x,
      y,
      w: newW,
      bodyH: newBodyH,
      parentId: relativeTo && this.cards.has(relativeTo) ? relativeTo : null,
      direction: relativeTo ? direction : null,
      callLine: resolvedLine,
      userMoved: false,
      needsAutoFit: true,
      collapsed: false,
      el: null,
    });
    this.selected = { type: "card", id: symbolId };
    this.activeHighlight = null;
    this._renderSidebar();
    this._renderCanvas();
    this._fitMeasuredCard(symbolId);
    if (relativeTo && this.cards.has(relativeTo)) {
      this._reflowSiblings(relativeTo, direction);
    }
    this._renderInspector();
    this._focusCard(symbolId);
  }

  _fitMeasuredCard(id) {
    const card = this.cards.get(id);
    if (!card || !card.needsAutoFit || card.collapsed || !card.el) return;
    card.needsAutoFit = false;
    const bodyEl = card.el.querySelector(".ex-card-body");
    if (!bodyEl) return;

    bodyEl.style.height = "auto";
    bodyEl.style.maxHeight = "none";
    const fitW = Math.max(MIN_CARD_W, Math.min(MAX_AUTO_W, Math.ceil(bodyEl.scrollWidth + 20)));
    const fitH = Math.max(MIN_BODY_H, Math.min(MAX_AUTO_H, Math.ceil(bodyEl.scrollHeight + 8)));
    card.w = fitW;
    card.bodyH = fitH;
    card.el.style.width = `${fitW}px`;
    bodyEl.style.height = `${fitH}px`;
    bodyEl.style.maxHeight = `${fitH}px`;

    if (!card.parentId) {
      const pos = this._findNonOverlappingPos(card.x, card.y, fitW, card.el.offsetHeight || CARD_HEAD_H + fitH, id);
      card.x = pos.x;
      card.y = pos.y;
      card.el.style.left = `${card.x}px`;
      card.el.style.top = `${card.y}px`;
    }
    this._redrawEdges();
  }

  _selectCard(symbolId, pan = false) {
    if (!this.cards.has(symbolId)) return;
    this.selected = { type: "card", id: symbolId };
    this.activeHighlight = null;
    this._applyHighlightOnCards();
    this._redrawEdges();
    this._renderInspector();
    if (pan) this._focusCard(symbolId);
  }

  _selectLink(sourceId, line, targetId) {
    this.selected = { type: "link", sourceId, line: Number(line), targetId };
    this.activeHighlight = { symbolId: sourceId, startLine: Number(line), endLine: Number(line) };
    if (!this.inspectorOpen) {
      this.inspectorOpen = true;
      this.el.toggleInspBtn?.classList.add("active");
      this.el.inspectorPane.classList.remove("collapsed");
      this.el.resizer?.classList.remove("hidden");
    }
    this._applyHighlightOnCards();
    this._redrawEdges();
    this._renderInspector();
  }

  _highlightCardLines(symbolId, startLine, endLine) {
    this.activeHighlight = { symbolId, startLine, endLine };
    this._applyHighlightOnCards();
  }

  _applyHighlightOnCards() {
    this.el.cardsLayer.querySelectorAll(".ex-card").forEach((el) => {
      const id = el.dataset.symId;
      const isFocused = this.selected?.type === "card" && this.selected.id === id;
      el.classList.toggle("focused", isFocused);
      el.querySelectorAll(".ex-code-line.hi").forEach((l) => l.classList.remove("hi"));
      if (this.activeHighlight && this.activeHighlight.symbolId === id) {
        let firstHit = null;
        for (let ln = this.activeHighlight.startLine; ln <= this.activeHighlight.endLine; ln++) {
          const row = el.querySelector(`[data-ex-line="${ln}"]`);
          if (row) {
            row.classList.add("hi");
            if (!firstHit) firstHit = row;
          }
        }
        if (firstHit) firstHit.scrollIntoView({ block: "nearest", behavior: "smooth" });
      }
    });
  }

  _focusCard(symbolId) {
    const card = this.cards.get(symbolId);
    if (!card) return;
    this._applyHighlightOnCards();
    const rect = this.el.viewport.getBoundingClientRect();
    const cw = card.w || DEFAULT_CARD_W;
    const cardH = card.el ? card.el.offsetHeight : 320;
    this.tx = rect.width / 2 - (card.x + cw / 2) * this.scale;
    this.ty = rect.height / 2 - (card.y + cardH / 2) * this.scale;
    this._applyTransform(true);
  }

  fitAll(animate = true) {
    if (this.cards.size === 0) return;
    const rect = this.el.viewport.getBoundingClientRect();
    let minX = Infinity, minY = Infinity, maxX = -Infinity, maxY = -Infinity;
    for (const c of this.cards.values()) {
      const cw = c.w || DEFAULT_CARD_W;
      const h = c.el ? c.el.offsetHeight : 320;
      minX = Math.min(minX, c.x);
      minY = Math.min(minY, c.y);
      maxX = Math.max(maxX, c.x + cw);
      maxY = Math.max(maxY, c.y + h);
    }
    const w = Math.max(200, maxX - minX);
    const h = Math.max(200, maxY - minY);
    const pad = 60;
    const scale = Math.min((rect.width - pad * 2) / w, (rect.height - pad * 2 - 48) / h, 1.0);
    this.scale = Math.max(0.32, scale);
    this.tx = (rect.width - w * this.scale) / 2 - minX * this.scale;
    this.ty = (rect.height - h * this.scale) / 2 - minY * this.scale;
    this._applyTransform(animate);
  }

  _closePopover() {
    if (this._activePopover) {
      this._activePopover.remove();
      this._activePopover = null;
    }
  }

  _closeTypeTooltip() {
    if (this._typeTooltip) {
      this._typeTooltip.remove();
      this._typeTooltip = null;
    }
    this._typeHistory = [];
    this._typeAnchorRect = null;
  }

  async _fetchTypeDetail(name, fromFile = "", targetFile = "") {
    const key = `${name}::${fromFile}::${targetFile}`;
    if (this._typeCache.has(key)) return this._typeCache.get(key);
    const params = new URLSearchParams({ name });
    if (fromFile) params.set("from", fromFile);
    if (targetFile) params.set("file", targetFile);
    const res = await fetch(`/api/explore/type?${params.toString()}`);
    if (!res.ok) return null;
    const data = await res.json();
    this._typeCache.set(key, data);
    return data;
  }

  async _openTypeTooltip(name, fromFile, anchorEl, pushHistory = false, targetFile = "") {
    if (!name) return;
    if (pushHistory && this._currentTypeState) {
      this._typeHistory.push(this._currentTypeState);
    } else if (!pushHistory) {
      this._typeHistory = [];
      this._typeAnchorRect = anchorEl ? anchorEl.getBoundingClientRect() : null;
    }

    const detail = await this._fetchTypeDetail(name, fromFile, targetFile);
    if (!detail) return;

    this._currentTypeState = { name, fromFile, targetFile: detail.file };
    this._renderTypeTooltip(detail);
  }

  _renderTypeTooltip(detail) {
    if (this._typeTooltip) {
      this._typeTooltip.remove();
      this._typeTooltip = null;
    }

    const tip = document.createElement("div");
    tip.className = "ex-type-tooltip";
    const shortFile = detail.file.replace(/^_backend\/src\//, "").replace(/^lib\//, "");
    const vscodeHref = detail.absPath ? `vscode://file/${encodeURI(detail.absPath)}:${detail.startLine}` : "";

    const linesHtml = (detail.lines || [])
      .map(
        (ln) =>
          `<div class="ex-tt-line"><span class="ex-tt-ln">${ln.n}</span><span class="ex-tt-code">${highlightLine(ln.text, detail.lang, this.typeNames)}</span></div>`
      )
      .join("");

    const altHtml =
      detail.alternatives && detail.alternatives.length > 1
        ? `<div class="ex-tt-alts">
            <span>Định nghĩa khác:</span>
            ${detail.alternatives
              .map((a) => {
                const sf = a.file.replace(/^_backend\/src\//, "").replace(/^lib\//, "");
                const active = a.file === detail.file;
                return `<button type="button" class="ex-tt-alt ${active ? "active" : ""}" data-alt-file="${esc(a.file)}" title="${esc(a.file)}:${a.startLine}">${esc(sf.split("/").pop())}:${a.startLine}</button>`;
              })
              .join("")}
          </div>`
        : "";

    const truncHtml = detail.truncated
      ? `<div class="ex-tt-foot">Đang hiện ${detail.shownEndLine - detail.startLine + 1}/${detail.totalLines} dòng — mở VS Code để xem toàn bộ.</div>`
      : "";

    tip.innerHTML = `
      <div class="ex-tt-head">
        <div class="ex-tt-title-row">
          ${this._typeHistory.length > 0 ? `<button type="button" class="btn btn-sm btn-ghost btn-icon ex-tt-back" title="Quay lại type trước"><svg width="11" height="11" viewBox="0 0 16 16" fill="none"><path d="M10 3.5L5.5 8L10 12.5" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/></svg></button>` : ""}
          <span class="ex-tt-kind kind-${esc(detail.kind)}">${esc(detail.kind)}</span>
          <strong class="ex-tt-name">${esc(detail.name)}</strong>
        </div>
        <div class="ex-tt-actions">
          ${vscodeHref ? `<a class="btn btn-sm btn-ghost btn-icon" href="${vscodeHref}" title="Mở trong VS Code"><svg width="11" height="11" viewBox="0 0 16 16" fill="none"><path d="M6 3H13V10M13 3L5.5 10.5" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/></svg></a>` : ""}
          <button type="button" class="btn btn-sm btn-ghost btn-icon ex-tt-close" title="Đóng (Esc)"><svg width="11" height="11" viewBox="0 0 16 16" fill="none"><path d="M4 4L12 12M12 4L4 12" stroke="currentColor" stroke-width="1.6" stroke-linecap="round"/></svg></button>
        </div>
      </div>
      <div class="ex-tt-meta" title="${esc(detail.file)}">${esc(shortFile)}:${detail.startLine}–${detail.endLine}</div>
      ${altHtml}
      <div class="ex-tt-body">${linesHtml}</div>
      ${truncHtml}
    `;

    // Prevent wheel inside tooltip from zooming canvas behind it
    tip.addEventListener("wheel", (e) => e.stopPropagation(), { passive: true });
    tip.addEventListener("pointerdown", (e) => e.stopPropagation());

    tip.querySelector(".ex-tt-close")?.addEventListener("click", () => this._closeTypeTooltip());
    tip.querySelector(".ex-tt-back")?.addEventListener("click", async () => {
      const prev = this._typeHistory.pop();
      if (!prev) return;
      const d = await this._fetchTypeDetail(prev.name, prev.fromFile, prev.targetFile);
      if (d) {
        this._currentTypeState = prev;
        this._renderTypeTooltip(d);
      }
    });

    tip.querySelectorAll("[data-alt-file]").forEach((btn) => {
      btn.addEventListener("click", async () => {
        const f = btn.dataset.altFile;
        if (f === detail.file) return;
        const d = await this._fetchTypeDetail(detail.name, detail.file, f);
        if (d) {
          this._currentTypeState = { name: detail.name, fromFile: detail.file, targetFile: d.file };
          this._renderTypeTooltip(d);
        }
      });
    });

    // Recursive click on nested types inside tooltip body
    tip.querySelector(".ex-tt-body")?.addEventListener("click", (e) => {
      const nestedTypeEl = e.target.closest(".syn-typ-link");
      if (!nestedTypeEl) return;
      const nextName = nestedTypeEl.dataset.typeName;
      if (!nextName || nextName === detail.name) return;
      e.stopPropagation();
      this._openTypeTooltip(nextName, detail.file, null, true);
    });

    document.body.appendChild(tip);
    this._typeTooltip = tip;

    // Position near clicked token, clamped cleanly inside viewport
    const rect = this._typeAnchorRect || { left: window.innerWidth / 2 - 240, bottom: 120, top: 100 };
    const tipRect = tip.getBoundingClientRect();
    const pad = 12;
    let left = Math.round(rect.left);
    if (left + tipRect.width > window.innerWidth - pad) {
      left = Math.max(pad, Math.round(window.innerWidth - tipRect.width - pad));
    }
    if (left < pad) left = pad;

    let top = Math.round(rect.bottom + 8);
    if (top + tipRect.height > window.innerHeight - pad) {
      const above = Math.round(rect.top - tipRect.height - 8);
      top = above >= pad ? above : Math.max(pad, Math.round(window.innerHeight - tipRect.height - pad));
    }
    tip.style.left = `${left}px`;
    tip.style.top = `${top}px`;
  }

  _renderCanvas() {
    this.el.emptyState.classList.toggle("hidden", this.cards.size > 0);
    this.el.cardsLayer.innerHTML = "";

    for (const [id, card] of this.cards.entries()) {
      const d = card.detail;
      const refsByLine = new Map();
      for (const ref of d.outgoing || []) {
        if (!refsByLine.has(ref.line)) refsByLine.set(ref.line, []);
        refsByLine.get(ref.line).push(ref);
      }

      const vscodeHref = d.absPath ? `vscode://file/${encodeURI(d.absPath)}:${d.startLine}` : "";
      const shortFile = d.file.replace(/^_backend\/src\//, "").replace(/^lib\//, "");

      const linesHtml = (d.lines || [])
        .map((line) => {
          const lineRefs = refsByLine.get(line.n) || [];
          const hasRef = lineRefs.length > 0;
          const chips = lineRefs
            .map((r) => {
              const meta = MECH_META[r.mechanism] || MECH_META.direct;
              const isOpen = this.cards.has(r.targetId);
              return `<button type="button" class="ex-ref-chip ${isOpen ? "linked" : ""}"
                style="--mech:${meta.color}"
                data-open-target="${esc(r.targetId)}"
                data-from-sym="${esc(id)}"
                data-from-line="${line.n}"
                title="[${meta.label}] ${esc(r.callText)} → ${esc(r.targetLabel)} (${esc(r.targetFile)}:${r.targetLine})">
                <span class="ex-mech-dot"></span>→ ${esc(r.targetLabel)}
              </button>`;
            })
            .join("");

          return `<div class="ex-code-line ${hasRef ? "has-ref" : ""}" data-ex-line="${line.n}">
            <span class="ex-ln">${line.n}</span>
            <span class="ex-txt">${highlightLine(line.text, d.lang, this.typeNames)}</span>
            ${chips ? `<span class="ex-line-chips">${chips}</span>` : ""}
          </div>`;
        })
        .join("");

      const cardEl = document.createElement("div");
      cardEl.className = `ex-card ${card.collapsed ? "collapsed" : ""}`;
      cardEl.dataset.symId = id;
      cardEl.style.left = `${card.x}px`;
      cardEl.style.top = `${card.y}px`;
      cardEl.style.width = `${card.w || DEFAULT_CARD_W}px`;

      const bodyStyle = card.bodyH
        ? `height:${card.bodyH}px;max-height:${card.bodyH}px`
        : `max-height:${DEFAULT_BODY_H}px`;

      cardEl.innerHTML = `
        <div class="ex-card-head" data-drag-head>
          <span class="ex-in-port" title="Cổng vào của hàm"></span>
          <div class="ex-card-title-wrap">
            <div class="ex-card-top">
              <span class="lang-tag ${d.lang}">${d.lang.toUpperCase()}</span>
              <span class="ex-card-title">${esc(d.label)}</span>
            </div>
            <div class="ex-card-file" title="${esc(d.file)}">${esc(shortFile)}:${d.startLine}–${d.endLine}</div>
          </div>
          <div class="ex-card-actions">
            <button type="button" class="btn btn-sm btn-ghost ex-callers-btn" title="Xem những hàm nào đang gọi vào hàm này" ${d.incoming.length === 0 ? "disabled" : ""}>
              ← ${d.incoming.length}
            </button>
            ${vscodeHref ? `<a class="btn btn-sm btn-ghost btn-icon" href="${vscodeHref}" title="Mở trong VS Code"><svg width="11" height="11" viewBox="0 0 16 16" fill="none"><path d="M6 3H13V10M13 3L5.5 10.5" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/></svg></a>` : ""}
            <button type="button" class="btn btn-sm btn-ghost btn-icon ex-collapse-btn" title="Thu gọn / Mở rộng code"><svg width="11" height="11" viewBox="0 0 16 16" fill="none"><path d="${card.collapsed ? "M4 6L8 10L12 6" : "M4 10L8 6L12 10"}" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/></svg></button>
            <button type="button" class="btn btn-sm btn-ghost btn-icon ex-close-btn" title="Đóng thẻ"><svg width="11" height="11" viewBox="0 0 16 16" fill="none"><path d="M4 4L12 12M12 4L4 12" stroke="currentColor" stroke-width="1.6" stroke-linecap="round"/></svg></button>
          </div>
        </div>
        <div class="ex-card-body" style="${bodyStyle}">
          ${linesHtml}
        </div>
        <div class="ex-resize-e" data-resize="x" title="Kéo để chỉnh chiều rộng"></div>
        <div class="ex-resize-s" data-resize="y" title="Kéo để chỉnh chiều cao"></div>
        <div class="ex-resize-se" data-resize="xy" title="Kéo để phóng to/thu nhỏ · Double-click để vừa khít code"></div>
      `;

      // Select card on click (or open Type Tooltip when clicking a known workspace type)
      cardEl.addEventListener("click", (e) => {
        const typeEl = e.target.closest(".syn-typ-link");
        if (typeEl) {
          if (window.getSelection()?.toString()) return;
          e.stopPropagation();
          this._openTypeTooltip(typeEl.dataset.typeName, d.file, typeEl, false);
          return;
        }
        if (e.target.closest("button") || e.target.closest("a")) return;
        this._selectCard(id, false);
      });

      const head = cardEl.querySelector("[data-drag-head]");
      head.addEventListener("pointerdown", (e) => {
        if (e.target.closest("button") || e.target.closest("a")) return;
        e.stopPropagation();
        this._selectCard(id, false);
        this._cardDrag = { id, x: e.clientX, y: e.clientY, origX: card.x, origY: card.y };
        this.el.viewport.setPointerCapture(e.pointerId);
      });

      const bodyEl = cardEl.querySelector(".ex-card-body");
      bodyEl.addEventListener("scroll", () => this._redrawEdges(), { passive: true });

      // Resize handles (right edge, bottom edge, bottom-right corner + double-click auto-fit)
      cardEl.querySelectorAll("[data-resize]").forEach((handle) => {
        handle.addEventListener("pointerdown", (e) => {
          e.stopPropagation();
          e.preventDefault();
          if (card.collapsed) return;
          this._cardResize = {
            id,
            axis: handle.dataset.resize,
            x: e.clientX,
            y: e.clientY,
            origW: card.w || cardEl.offsetWidth || DEFAULT_CARD_W,
            origH: card.bodyH || bodyEl.offsetHeight || DEFAULT_BODY_H,
          };
          this.el.viewport.setPointerCapture(e.pointerId);
        });
      });

      cardEl.querySelector(".ex-resize-se")?.addEventListener("dblclick", (e) => {
        e.stopPropagation();
        if (card.collapsed) return;
        const fitW = Math.max(MIN_CARD_W, Math.min(MAX_CARD_W, bodyEl.scrollWidth + 24));
        const fitH = Math.max(MIN_BODY_H, Math.min(MAX_BODY_H, bodyEl.scrollHeight + 12));
        card.w = fitW;
        card.bodyH = fitH;
        cardEl.style.width = `${fitW}px`;
        bodyEl.style.height = `${fitH}px`;
        bodyEl.style.maxHeight = `${fitH}px`;
        this._redrawEdges();
      });

      cardEl.querySelectorAll("[data-open-target]").forEach((btn) => {
        btn.addEventListener("click", async (e) => {
          e.stopPropagation();
          const targetId = btn.dataset.openTarget;
          const fromLine = Number(btn.dataset.fromLine);
          if (this.cards.has(targetId)) {
            this._selectLink(id, fromLine, targetId);
          } else {
            await this.openSymbol(targetId, id, "right", fromLine);
            this._selectLink(id, fromLine, targetId);
          }
        });
        btn.addEventListener("mouseenter", () => {
          this._hoveredLinkKey = `${id}::${btn.dataset.fromLine}::${btn.dataset.openTarget}`;
          this._redrawEdges();
        });
        btn.addEventListener("mouseleave", () => {
          this._hoveredLinkKey = null;
          this._redrawEdges();
        });
      });

      cardEl.querySelector(".ex-callers-btn")?.addEventListener("click", (e) => {
        e.stopPropagation();
        this._showCallersPopover(cardEl, d);
      });

      cardEl.querySelector(".ex-collapse-btn").addEventListener("click", (e) => {
        e.stopPropagation();
        card.collapsed = !card.collapsed;
        this._renderCanvas();
      });

      cardEl.querySelector(".ex-close-btn").addEventListener("click", (e) => {
        e.stopPropagation();
        this.closeSymbol(id);
      });

      card.el = cardEl;
      this.el.cardsLayer.appendChild(cardEl);
    }

    this._applyHighlightOnCards();
    requestAnimationFrame(() => this._redrawEdges());
  }

  _showCallersPopover(cardEl, detail) {
    this._closePopover();
    const pop = document.createElement("div");
    pop.className = "ex-callers-popover";
    pop.innerHTML = `
      <div class="ex-pop-head">Các hàm gọi tới ${esc(detail.label)} (${detail.incoming.length})</div>
      ${detail.incoming
        .map((inc) => {
          const meta = MECH_META[inc.mechanism] || MECH_META.direct;
          return `<button type="button" class="ex-pop-item" data-caller-id="${esc(inc.sourceId)}" data-caller-line="${inc.line}">
            <div><span class="ex-mech-pill" style="color:${meta.color}">${meta.label}</span> <strong>${esc(inc.sourceLabel)}</strong></div>
            <small>${esc(inc.sourceFile)}:${inc.line} · ${esc(inc.callText)}</small>
          </button>`;
        })
        .join("")}
    `;
    pop.querySelectorAll("[data-caller-id]").forEach((b) => {
      b.addEventListener("click", async (e) => {
        e.stopPropagation();
        const callerId = b.dataset.callerId;
        const line = Number(b.dataset.callerLine);
        await this.openSymbol(callerId, detail.id, "left", line);
        this._selectLink(callerId, line, detail.id);
      });
    });
    cardEl.appendChild(pop);
    this._activePopover = pop;
  }

  _redrawEdges() {
    const svg = this.el.edgesLayer;
    const labelsLayer = this.el.edgeLabelsLayer;
    if (!svg) return;

    const markers = [];
    const paths = [];
    const pillItems = [];
    const drawnKeys = new Set();
    let maxW = 1600;
    let maxH = 1200;
    let edgeIdx = 0;

    this.el.cardsLayer.querySelectorAll(".ex-ref-chip").forEach((chip) => {
      chip.style.removeProperty("border-color");
      const dot = chip.querySelector(".ex-mech-dot");
      if (dot) dot.style.removeProperty("background");
    });

    const edgesToDraw = [];
    for (const [sourceId, srcCard] of this.cards.entries()) {
      for (const ref of srcCard.detail.outgoing || []) {
        if (!this.cards.has(ref.targetId)) continue;
        const key = `${sourceId}::${ref.line}::${ref.targetId}`;
        if (drawnKeys.has(key)) continue;
        drawnKeys.add(key);
        const argCount = ref.flowEdge?.bindings?.length || ref.argBindings?.length || 0;
        edgesToDraw.push({
          sourceId,
          targetId: ref.targetId,
          line: ref.line,
          argCount,
          isCallbackRef: false,
          title: `Bấm xem dữ liệu truyền từ ${srcCard.detail.label} sang ${ref.targetLabel}`,
        });
      }
    }
    for (const [targetId, tgtCard] of this.cards.entries()) {
      for (const inc of tgtCard.detail.incoming || []) {
        if (!this.cards.has(inc.sourceId)) continue;
        const key = `${inc.sourceId}::${inc.line}::${targetId}`;
        if (drawnKeys.has(key)) continue;
        drawnKeys.add(key);
        edgesToDraw.push({
          sourceId: inc.sourceId,
          targetId,
          line: inc.line,
          argCount: 0,
          isCallbackRef: true,
          title: `${inc.sourceLabel} (L${inc.line}) → ${tgtCard.detail.label}`,
        });
      }
    }

    for (const card of this.cards.values()) {
      const w = card.w || DEFAULT_CARD_W;
      maxW = Math.max(maxW, card.x + w + 200);
      maxH = Math.max(maxH, card.y + (card.el?.offsetHeight || 400) + 200);
    }

    for (const edge of edgesToDraw) {
      const { sourceId, targetId, line, argCount, isCallbackRef, title } = edge;
      const srcCard = this.cards.get(sourceId);
      const tgtCard = this.cards.get(targetId);
      if (!srcCard || !tgtCard) continue;

      const srcW = srcCard.w || DEFAULT_CARD_W;
      const tgtW = tgtCard.w || DEFAULT_CARD_W;
      const bodyEl = srcCard.el?.querySelector(".ex-card-body");
      const headH = srcCard.el?.querySelector(".ex-card-head")?.offsetHeight || 50;
      const cardRect = srcCard.el?.getBoundingClientRect();
      const bodyRect = bodyEl?.getBoundingClientRect();

      let sy = srcCard.y + headH / 2;
      if (!srcCard.collapsed && bodyEl && cardRect && bodyRect) {
        const lineEl = bodyEl.querySelector(`[data-ex-line="${line}"]`);
        if (lineEl) {
          const actualScale = (cardRect.width / (srcCard.el.offsetWidth || srcW)) || this.scale || 1;
          const lineRect = lineEl.getBoundingClientRect();
          const lineMidInCard = (lineRect.top + lineRect.height / 2 - cardRect.top) / actualScale;
          const bodyTopInCard = (bodyRect.top - cardRect.top) / actualScale;
          const bodyBotInCard = (bodyRect.bottom - cardRect.top) / actualScale;
          const clampedY = Math.max(bodyTopInCard + 8, Math.min(bodyBotInCard - 8, lineMidInCard));
          sy = srcCard.y + clampedY;
        }
      }

      let ey = tgtCard.y + 26;
      const tgtPort = tgtCard.el?.querySelector(".ex-in-port");
      if (tgtPort && tgtCard.el) {
        const tCardRect = tgtCard.el.getBoundingClientRect();
        const tScale = (tCardRect.width / (tgtCard.el.offsetWidth || tgtW)) || this.scale || 1;
        const tPortRect = tgtPort.getBoundingClientRect();
        ey = tgtCard.y + (tPortRect.top + tPortRect.height / 2 - tCardRect.top) / tScale;
      }

      const targetRight = tgtCard.x + tgtW / 2 >= srcCard.x + srcW / 2;
      const sx = targetRight ? srcCard.x + srcW : srcCard.x;
      const ex = targetRight ? tgtCard.x : tgtCard.x + tgtW;

      const dx = Math.max(70, Math.abs(ex - sx) * 0.48);
      const c1x = targetRight ? sx + dx : sx - dx;
      const c2x = targetRight ? ex - dx : ex + dx;
      const dPath = `M ${sx} ${sy} C ${c1x} ${sy}, ${c2x} ${ey}, ${ex} ${ey}`;
      const lx = 0.125 * sx + 0.375 * c1x + 0.375 * c2x + 0.125 * ex;
      const ly = (sy + ey) / 2;

      const key = `${sourceId}::${line}::${targetId}`;
      const isSelected =
        this.selected?.type === "link" &&
        this.selected.sourceId === sourceId &&
        this.selected.line === line &&
        this.selected.targetId === targetId;
      const isHot = this._hoveredLinkKey === key || isSelected;

      const color = EDGE_PALETTE[edgeIdx % EDGE_PALETTE.length];
      const markerId = `ex-arr-${edgeIdx}`;
      edgeIdx++;

      markers.push(
        `<marker id="${markerId}" viewBox="0 0 10 10" refX="8.5" refY="5" markerWidth="${isHot ? 7 : 6}" markerHeight="${isHot ? 7 : 6}" orient="auto">
          <path d="M0 1.5L8.5 5L0 8.5z" fill="${color}"/>
        </marker>`
      );

      const chipEl = srcCard.el?.querySelector(
        `.ex-ref-chip[data-from-line="${line}"][data-open-target="${CSS.escape(targetId)}"]`
      );
      if (chipEl) {
        chipEl.style.borderColor = color;
        const dot = chipEl.querySelector(".ex-mech-dot");
        if (dot) dot.style.background = color;
      }

      paths.push(
        `<g>
          <circle cx="${sx}" cy="${sy}" r="${isHot ? 4.6 : 3.5}" fill="${color}"/>
          <path d="${dPath}" fill="none" stroke="${color}" stroke-width="${isHot ? 2.8 : 1.9}" stroke-opacity="${isHot ? 1 : 0.85}" ${isCallbackRef ? 'stroke-dasharray="6 4"' : ""} marker-end="url(#${markerId})"/>
          <path class="ex-edge-hit" d="${dPath}" data-link-src="${esc(sourceId)}" data-link-line="${line}" data-link-tgt="${esc(targetId)}"/>
        </g>`
      );

      const pillText = argCount > 0 ? `L${line} · ${argCount} args` : isCallbackRef ? `L${line} · ref` : `L${line}`;
      pillItems.push({ sourceId, line, targetId, lx, ly, color, isSelected, pillText, title });
    }

    const placed = [];
    for (const p of pillItems) {
      let py = p.ly;
      for (let g = 0; g < 16; g++) {
        const hit = placed.some((o) => Math.abs(p.lx - o.lx) < 88 && Math.abs(py - o.ly) < 24);
        if (!hit) break;
        py += 24;
      }
      p.ly = py;
      placed.push(p);
    }

    const pills = pillItems.map(
      (p) =>
        `<button type="button" class="edge-pill ${p.isSelected ? "selected" : ""}"
          style="left:${Math.round(p.lx)}px;top:${Math.round(p.ly)}px;border-color:${p.color}"
          data-link-src="${esc(p.sourceId)}" data-link-line="${p.line}" data-link-tgt="${esc(p.targetId)}"
          title="${esc(p.title)}">
          <span style="display:inline-block;width:6px;height:6px;border-radius:50%;background:${p.color};margin-right:5px;vertical-align:middle"></span>${esc(p.pillText)}
        </button>`
    );

    svg.setAttribute("width", String(maxW));
    svg.setAttribute("height", String(maxH));
    svg.innerHTML = `<defs>${markers.join("")}</defs>` + paths.join("");
    if (labelsLayer) labelsLayer.innerHTML = pills.join("");

    const bindClick = (el) => {
      el.addEventListener("click", (e) => {
        e.stopPropagation();
        this._selectLink(el.dataset.linkSrc, Number(el.dataset.linkLine), el.dataset.linkTgt);
      });
    };
    svg.querySelectorAll("[data-link-src]").forEach(bindClick);
    labelsLayer?.querySelectorAll("[data-link-src]").forEach(bindClick);
  }

  // ─── Right Inspector: Data Passing & Step-by-Step Logic ──────

  _renderInspector() {
    const headerEl = this.el.inspHeader;
    const bodyEl = this.el.inspBody;
    if (!headerEl || !bodyEl) return;

    if (!this.selected) {
      headerEl.innerHTML = `
        <div class="insp-meta-row"><span class="insp-kind-pill">Code Explorer / Inspector</span></div>
        <h2 class="insp-title">Chọn hàm hoặc dây nối</h2>
      `;
      bodyEl.innerHTML = `<div class="empty-state">Bấm vào một thẻ code để xem tham số, ví dụ dữ liệu và giải thích từng bước; hoặc bấm vào <strong>sợi dây nối giữa 2 thẻ</strong> để xem dữ liệu truyền từ hàm gọi sang hàm nhận.</div>`;
      return;
    }

    if (this.selected.type === "link") {
      this._renderLinkInspector(headerEl, bodyEl);
    } else {
      this._renderCardInspector(headerEl, bodyEl);
    }
  }

  _renderLinkInspector(headerEl, bodyEl) {
    const srcCard = this.cards.get(this.selected.sourceId);
    const tgtCard = this.cards.get(this.selected.targetId);
    if (!srcCard) return;
    let ref = (srcCard.detail.outgoing || []).find(
      (r) => r.line === this.selected.line && r.targetId === this.selected.targetId
    );
    let isCallbackRef = false;
    if (!ref && tgtCard) {
      const inc = (tgtCard.detail.incoming || []).find(
        (i) => i.sourceId === this.selected.sourceId && i.line === this.selected.line
      );
      if (inc) {
        isCallbackRef = true;
        ref = {
          line: inc.line,
          lineText: inc.callText || "",
          mechanism: inc.mechanism || "direct",
          targetLabel: tgtCard.detail.label,
          targetFile: tgtCard.detail.file,
          targetLine: tgtCard.detail.startLine,
          targetReturnType: tgtCard.detail.returnType,
          argBindings: [],
        };
      }
    }
    if (!ref) return;

    const meta = MECH_META[ref.mechanism] || MECH_META.direct;
    const fe = ref.flowEdge || null;

    headerEl.innerHTML = `
      <div class="insp-meta-row">
        <span class="insp-kind-pill">${isCallbackRef ? "Callback / Handler Reference" : `Data Passing · ${esc(fe?.mechanismLabel || meta.label)}`}</span>
        <span class="ex-source-badge ${fe ? "rich" : ""}">${fe ? "Có ví dụ từ Flow" : isCallbackRef ? "Tham chiếu hàm" : "Auto-mapped từ AST"}</span>
      </div>
      <h2 class="insp-title">${esc(srcCard.detail.name)} → ${esc(ref.targetLabel)}</h2>
      <div class="insp-symbol-row">
        <span>${esc(srcCard.detail.file)}:${ref.line}</span>
        <span>→</span>
        <span>${esc(ref.targetFile)}:${ref.targetLine}</span>
      </div>
      <div class="neighbor-nav">
        <button type="button" class="neighbor-chip" id="ex-jump-src">← Hàm gọi: <b>${esc(srcCard.detail.label)}</b></button>
        ${tgtCard ? `<button type="button" class="neighbor-chip" id="ex-jump-tgt">Hàm nhận: <b>${esc(tgtCard.detail.label)}</b> →</button>` : ""}
      </div>
    `;

    headerEl.querySelector("#ex-jump-src")?.addEventListener("click", () => this._selectCard(srcCard.detail.id, true));
    headerEl.querySelector("#ex-jump-tgt")?.addEventListener("click", () => this._selectCard(tgtCard.detail.id, true));

    // Combine AST bindings with richer sample values from flowEdge if available
    const astBindings = ref.argBindings || [];
    const flowBindings = fe?.bindings || [];
    const mergedBindings = astBindings.length
      ? astBindings.map((b) => {
          const match = flowBindings.find(
            (fb) => fb.param === b.param || fb.param.endsWith("." + b.param) || fb.arg === b.arg
          );
          return {
            arg: b.arg,
            param: b.param,
            type: b.type,
            sample: match?.sample || b.sample,
          };
        })
      : flowBindings.map((fb) => ({ arg: fb.arg, param: fb.param, type: "", sample: fb.sample }));

    // Build concrete sample input object passed into target function
    const sampleInputObj = {};
    for (const b of mergedBindings) {
      sampleInputObj[b.param] = parseSampleLiteral(b.sample);
    }

    const viaHtml = fe?.via
      ? `<div class="via-banner"><b>Cơ chế kết nối</b><code>${esc(fe.via)}</code></div>`
      : "";

    const callLineHtml = `
      <section class="insp-section">
        <div class="section-head">
          <span class="section-title">01 · Dòng gọi ở hàm nguồn (L${ref.line})</span>
        </div>
        <div class="json-box"><pre class="json-pre">${esc(ref.lineText)}</pre></div>
      </section>
    `;

    const bindingsHtml = mergedBindings.length
      ? `<section class="insp-section">
          <div class="section-head">
            <span class="section-title">02 · Dữ liệu truyền (Đối số → Tham số)</span>
          </div>
          <table class="binding-table">
            <thead>
              <tr><th>Truyền từ hàm gọi</th><th>Nhận ở hàm đích</th><th>Ví dụ dữ liệu</th></tr>
            </thead>
            <tbody>
              ${mergedBindings
                .map(
                  (b) => `<tr>
                    <td class="bind-arg">${esc(b.arg)}</td>
                    <td class="bind-param">${esc(b.param)}${b.type ? `<div style="color:var(--dim);font-size:10.5px">${linkifyTypeText(b.type, this.typeNames, ref.targetFile || srcCard.detail.file)}</div>` : ""}</td>
                    <td class="bind-sample">${esc(b.sample || "—")}</td>
                  </tr>`
                )
                .join("")}
            </tbody>
          </table>
        </section>`
      : `<section class="insp-section"><div class="empty-state" style="padding:12px">Lời gọi không truyền đối số nào.</div></section>`;

    const payloadObj = fe?.payload ?? (Object.keys(sampleInputObj).length ? sampleInputObj : null);
    const payloadHtml = payloadObj
      ? `<section class="insp-section">
          <div class="section-head">
            <span class="section-title">03 · Ví dụ cục dữ liệu vào ${esc(ref.targetLabel)}</span>
          </div>
          <div class="json-box"><pre class="json-pre">${highlightJson(payloadObj)}</pre></div>
          ${ref.targetReturnType ? `<div class="ex-ret-bar"><span>Kiểu dữ liệu trả về cho hàm gọi</span><strong>${linkifyTypeText(ref.targetReturnType, this.typeNames, ref.targetFile || srcCard.detail.file)}</strong></div>` : ""}
        </section>`
      : "";

    bodyEl.innerHTML =
      (fe?.description ? `<p class="summary-text">${esc(fe.description)}</p>` : "") +
      viaHtml +
      callLineHtml +
      bindingsHtml +
      payloadHtml;
  }

  _renderCardInspector(headerEl, bodyEl) {
    const card = this.cards.get(this.selected.id);
    if (!card) return;
    const d = card.detail;
    const rich = d.customNote || d.flowDoc || null;
    const vscodeHref = d.absPath ? `vscode://file/${encodeURI(d.absPath)}:${d.startLine}` : "";

    headerEl.innerHTML = `
      <div class="insp-meta-row">
        <span class="ex-source-badge ${rich ? "rich" : ""}">
          ${rich ? (d.flowDoc ? `Từ Flow: ${esc(d.flowDoc.flowTitle)}` : "Custom Note") : "Auto-analyzed từ code"}
        </span>
        <div class="insp-actions">
          ${d.flowDoc ? `<button type="button" class="btn btn-sm btn-ghost" id="ex-open-flow">Mở Flow</button>` : ""}
          <button type="button" class="btn btn-sm btn-ghost" id="ex-copy-prompt" title="Copy prompt chuẩn để nhờ AI bổ sung ví dụ data &amp; giải thích sâu cho hàm này">Prompt AI</button>
          ${vscodeHref ? `<a class="insp-link" href="${vscodeHref}">VS Code</a>` : ""}
        </div>
      </div>
      <h2 class="insp-title">${esc(rich?.title || d.label)}</h2>
      <div class="insp-symbol-row">
        <span>${esc(d.label)}</span>
        <span>· ${esc(d.file)}:${d.startLine}–${d.endLine}</span>
      </div>
    `;

    headerEl.querySelector("#ex-open-flow")?.addEventListener("click", () => {
      if (d.flowDoc) this.onOpenFlow(d.flowDoc.flowId, d.flowDoc.nodeId);
    });

    const promptBtn = headerEl.querySelector("#ex-copy-prompt");
    promptBtn?.addEventListener("click", async () => {
      const prompt = [
        `Hãy đọc hàm \`${d.label}\` tại \`${d.file}:${d.startLine}-${d.endLine}\` và bổ sung giải thích chi tiết step-by-step + ví dụ dữ liệu Before/Transform/After vào \`docs/flows/symbol-notes.json\` dưới key \`"${d.id}"\` theo schema \`dataFlow\` trong \`docs/flows/SCHEMA.md\`.`,
      ].join("\n");
      try {
        await navigator.clipboard.writeText(prompt);
        promptBtn.textContent = "Đã copy";
        setTimeout(() => (promptBtn.textContent = "Prompt AI"), 1400);
      } catch {
        promptBtn.textContent = "Copy lỗi";
      }
    });

    // 1. Parameters & Sample Input Table
    const paramsHtml =
      d.params && d.params.length
        ? `<section class="insp-section">
            <div class="section-head">
              <span class="section-title">Tham số đầu vào &amp; Dữ liệu mẫu</span>
            </div>
            <table class="binding-table">
              <thead><tr><th>Tham số</th><th>Kiểu</th><th>Ví dụ</th></tr></thead>
              <tbody>
                ${d.params
                  .map(
                    (p) => `<tr>
                      <td class="bind-param">${esc(p.name)}${p.optional ? "?" : ""}</td>
                      <td style="color:var(--muted)">${linkifyTypeText(p.type || "any", this.typeNames, d.file)}</td>
                      <td class="bind-sample">${esc(p.sample || "—")}</td>
                    </tr>`
                  )
                  .join("")}
              </tbody>
            </table>
            ${d.returnType ? `<div class="ex-ret-bar"><span>Return</span><strong>${linkifyTypeText(d.returnType, this.typeNames, d.file)}</strong></div>` : ""}
          </section>`
        : d.returnType
        ? `<section class="insp-section"><div class="ex-ret-bar"><span>Return</span><strong>${linkifyTypeText(d.returnType, this.typeNames, d.file)}</strong></div></section>`
        : "";

    // 2. Rich DataFlow (Before -> Steps -> After) OR Auto-Extracted Steps
    let logicHtml = "";
    if (rich?.dataFlow) {
      const df = rich.dataFlow;
      const beforeHtml = df.before
        ? `<section class="insp-section">
            <div class="section-head">
              <span class="section-title">Đầu vào (Before)</span>
              <span class="section-sub">${esc(df.before.label || "")}</span>
            </div>
            <div class="json-box"><pre class="json-pre">${highlightJson(df.before.data)}</pre></div>
          </section>`
        : "";

      const steps = df.steps || [];
      const stepsHtml = steps.length
        ? `<section class="insp-section">
            <div class="section-head">
              <span class="section-title">Giải thích logic từng bước</span>
              <span class="section-sub">Bấm bước để tô sáng dòng trên Card</span>
            </div>
            <div class="step-timeline">
              ${steps
                .map((st, idx) => {
                  const hasLines = Array.isArray(st.lines) && st.lines.length === 2;
                  const lnLabel = hasLines ? (st.lines[0] === st.lines[1] ? `L${st.lines[0]}` : `L${st.lines[0]}–${st.lines[1]}`) : "";
                  const diffs = (st.diff || []).map(renderDiffRow).join("");
                  return `<div class="inner-step" data-hi-start="${hasLines ? st.lines[0] : ""}" data-hi-end="${hasLines ? st.lines[1] : ""}">
                    <div class="inner-step-head">
                      <div class="inner-step-title"><span class="inner-step-num">${String(idx + 1).padStart(2, "0")}</span>${esc(st.title)}</div>
                      ${lnLabel ? `<span class="line-tag">${lnLabel}</span>` : ""}
                    </div>
                    <p class="inner-step-detail">${esc(st.detail || "")}</p>
                    ${diffs ? `<div class="diff-rows">${diffs}</div>` : ""}
                  </div>`;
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
              <span class="section-title">Kết quả &amp; Tác động (After)</span>
              <span class="section-sub">${esc(df.after.label || "")}</span>
            </div>
            ${df.after.data !== undefined ? `<div class="json-box"><pre class="json-pre">${highlightJson(df.after.data)}</pre></div>` : ""}
            ${afterEffects}
          </section>`
        : "";

      logicHtml =
        (rich.summary ? `<p class="summary-text">${esc(rich.summary)}</p>` : "") +
        (rich.analogy ? `<div class="analogy-box"><b>Hình dung</b>${esc(rich.analogy)}</div>` : "") +
        beforeHtml +
        stepsHtml +
        afterHtml;
    } else {
      const auto = d.autoSteps || [];
      logicHtml = auto.length
        ? `<section class="insp-section">
            <div class="section-head">
              <span class="section-title">Các bước logic (trích tự động)</span>
              <span class="section-sub">Bấm để tô sáng dòng trên Card</span>
            </div>
            <div class="step-timeline">
              ${auto
                .map(
                  (st, idx) => `<div class="inner-step" data-hi-start="${st.lines[0]}" data-hi-end="${st.lines[1]}">
                    <div class="inner-step-head">
                      <div class="inner-step-title"><span class="inner-step-num">${String(idx + 1).padStart(2, "0")}</span>${esc(st.title)}</div>
                      <span class="line-tag">L${st.lines[0]}</span>
                    </div>
                    <p class="inner-step-detail">${esc(st.detail)}</p>
                  </div>`
                )
                .join("")}
            </div>
          </section>`
        : "";
    }

    // 3. Outgoing calls list (click to open target & inspect passed data!)
    const outHtml =
      d.outgoing && d.outgoing.length
        ? `<section class="insp-section">
            <div class="section-head">
              <span class="section-title">Các hàm được gọi từ đây (${d.outgoing.length})</span>
              <span class="section-sub">Bấm để xem data truyền sang</span>
            </div>
            <div class="ref-summary-list">
              ${d.outgoing
                .map((r) => {
                  const meta = MECH_META[r.mechanism] || MECH_META.direct;
                  const argN = r.argBindings?.length || 0;
                  return `<button type="button" class="ref-summary-row" data-insp-out-tgt="${esc(r.targetId)}" data-insp-out-line="${r.line}" style="--mech:${meta.color}">
                    <span class="cs-ln">L${r.line}</span>
                    <span class="mech-badge">${esc(meta.label)}</span>
                    <span class="ref-summary-code">${esc(r.targetLabel)}</span>
                    <span class="ref-summary-arrow">${argN ? `${argN} args →` : "→"}</span>
                  </button>`;
                })
                .join("")}
            </div>
          </section>`
        : "";

    bodyEl.innerHTML = logicHtml + paramsHtml + outHtml;

    bodyEl.querySelectorAll("[data-hi-start]").forEach((row) => {
      row.addEventListener("click", () => {
        const s = Number(row.dataset.hiStart);
        const e = Number(row.dataset.hiEnd);
        if (!s) return;
        bodyEl.querySelectorAll(".inner-step.active").forEach((el) => el.classList.remove("active"));
        row.classList.add("active");
        this._highlightCardLines(d.id, s, e || s);
      });
    });

    bodyEl.querySelectorAll("[data-insp-out-tgt]").forEach((btn) => {
      btn.addEventListener("click", async () => {
        const tgt = btn.dataset.inspOutTgt;
        const ln = Number(btn.dataset.inspOutLine);
        if (!this.cards.has(tgt)) {
          await this.openSymbol(tgt, d.id, "right", ln);
        }
        this._selectLink(d.id, ln, tgt);
      });
    });
  }
}

function parseSampleLiteral(raw) {
  if (typeof raw !== "string") return raw;
  const trimmed = raw.trim();
  if ((trimmed.startsWith('"') && trimmed.endsWith('"')) || (trimmed.startsWith("{") && trimmed.endsWith("}")) || (trimmed.startsWith("[") && trimmed.endsWith("]"))) {
    try {
      return JSON.parse(trimmed);
    } catch {
      return trimmed.replace(/^"|"$/g, "");
    }
  }
  if (trimmed === "true") return true;
  if (trimmed === "false") return false;
  if (/^-?\d+(\.\d+)?$/.test(trimmed)) return Number(trimmed);
  return trimmed;
}

function renderDiffRow(d) {
  const op = d.op || "keep";
  const sym = op === "add" ? "+" : op === "change" ? "~" : op === "remove" ? "−" : "=";
  const valHtml =
    op === "change"
      ? `<span class="diff-old">${esc(formatVal(d.from))}</span><span class="diff-arrow">→</span><span>${esc(formatVal(d.to))}</span>`
      : `<span>${esc(formatVal(d.value))}</span>`;
  return `<div class="diff-row op-${esc(op)}"><span class="diff-op">${sym}</span><span class="diff-path">${esc(d.path)}:</span><span class="diff-val">${valHtml}</span></div>`;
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

function highlightLine(rawLine, lang, typeNames = null) {
  const line = String(rawLine ?? "");
  let comStart = -1;
  let inStr = null;
  for (let i = 0; i < line.length; i++) {
    const ch = line[i];
    if (inStr) {
      if (ch === "\\" && i + 1 < line.length) {
        i++;
        continue;
      }
      if (ch === inStr) inStr = null;
      continue;
    }
    if (ch === "'" || ch === '"' || ch === "`") {
      inStr = ch;
      continue;
    }
    if (ch === "/" && line[i + 1] === "/") {
      comStart = i;
      break;
    }
  }

  const codePart = comStart === -1 ? line : line.slice(0, comStart);
  const comPart = comStart === -1 ? "" : `<span class="syn-com">${esc(line.slice(comStart))}</span>`;

  const ctrlKwSet = new Set([
    "return", "if", "else", "for", "of", "in", "while", "do", "switch", "case",
    "default", "break", "continue", "try", "catch", "finally", "throw", "await",
    "yield", "import", "export", "from", "as",
  ]);
  const kwSet =
    lang === "dart"
      ? new Set(["final", "const", "var", "void", "async", "class", "extends", "implements", "with", "mixin", "enum", "typedef", "super", "this", "new", "true", "false", "null", "is", "required", "late", "static", "abstract", "sealed", "base", "get", "set"])
      : new Set(["const", "let", "var", "function", "async", "new", "class", "extends", "implements", "type", "interface", "enum", "private", "public", "protected", "readonly", "static", "abstract", "get", "set", "this", "super", "true", "false", "null", "undefined", "typeof", "void", "keyof", "infer"]);

  const tokenRe = /("(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|`(?:\\.|[^`\\])*`)|(\b[a-zA-Z_]\w*\b)|(\b\d+(?:\.\d+)?\b)/g;
  let out = "";
  let lastIdx = 0;
  let m;
  while ((m = tokenRe.exec(codePart)) !== null) {
    if (m.index > lastIdx) out += esc(codePart.slice(lastIdx, m.index));
    const [full, strTok, ident, numTok] = m;
    if (strTok) {
      out += `<span class="syn-str">${esc(strTok)}</span>`;
    } else if (ident) {
      if (ctrlKwSet.has(ident)) {
        out += `<span class="syn-ctrl">${esc(ident)}</span>`;
      } else if (kwSet.has(ident)) {
        out += `<span class="syn-kw">${esc(ident)}</span>`;
      } else if (/^_?[A-Z][A-Za-z0-9_]*$/.test(ident)) {
        if (typeNames && typeNames.has(ident)) {
          out += `<span class="syn-typ syn-typ-link" data-type-name="${esc(ident)}" title="Bấm xem định nghĩa ${esc(ident)}">${esc(ident)}</span>`;
        } else {
          out += `<span class="syn-typ">${esc(ident)}</span>`;
        }
      } else {
        const afterTok = codePart.slice(m.index + full.length);
        if (/^\s*(?:<[^()>{};]*>)?\s*\(/.test(afterTok)) {
          out += `<span class="syn-fn">${esc(ident)}</span>`;
        } else {
          out += `<span class="syn-var">${esc(ident)}</span>`;
        }
      }
    } else if (numTok) {
      out += `<span class="syn-num">${esc(numTok)}</span>`;
    }
    lastIdx = m.index + full.length;
  }
  if (lastIdx < codePart.length) out += esc(codePart.slice(lastIdx));
  return out + comPart;
}

function linkifyTypeText(typeStr, typeNames, fromFile = "") {
  const safe = esc(typeStr);
  if (!typeNames || typeNames.size === 0) return safe;
  return safe.replace(/\b(_?[A-Z][A-Za-z0-9_]*)\b/g, (m) => {
    if (typeNames.has(m)) {
      return `<span class="syn-typ syn-typ-link" data-type-name="${m}" data-from-file="${esc(fromFile)}" title="Bấm xem định nghĩa ${m}">${m}</span>`;
    }
    return m;
  });
}

function esc(str) {
  return String(str ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}
