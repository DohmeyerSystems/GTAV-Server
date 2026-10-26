/* ============================================================
   YouTool Manager Console — preview app
   Data: window.ZONES_DATA (loaded from zones_data.js)
   Map render is rotated 90° CW; projection math here matches.
   ============================================================ */

(() => {
  const data = window.ZONES_DATA;
  if (!data) {
    console.error('ZONES_DATA missing — check zones_data.js loads before app.js');
    return;
  }

  // Image natural pixel size (forui render after CW 90° rotation)
  const MAP_W = 1914;
  const MAP_H = 1500;

  const fb = data.forui_bounds;
  const fbXrange = fb.maxX - fb.minX;  // world X span (image vertical after rotation)
  const fbYrange = fb.maxY - fb.minY;  // world Y span (image horizontal after rotation)

  const state = {
    onZones: new Set(data.zones.map(z => z.id)),
    selectedZoneId: null,
    activeTool: 'map',
    zoom: 1.0,
    panX: 0,
    panY: 0,
  };

  const ZOOM_MIN = 0.25;
  const ZOOM_MAX = 6.0;
  const ZOOM_STEP_BTN = 1.25;   // multiplier when clicking +/-

  const roomLabel = (room) => room.replace(/_/g, '·');

  const RESOURCE = 'prompt_youtool_store_system';
  function nuiPost(callback, payload) {
    return fetch(`https://${RESOURCE}/${callback}`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(payload || {}),
    }).catch(() => {});
  }

  // ============================================================
  // ELEMENTS
  // ============================================================

  const THEME_KEY = 'youtool_manager_theme';
  const VALID_THEMES = ['light', 'dark'];

  function loadTheme() {
    let t;
    try { t = localStorage.getItem(THEME_KEY); } catch (_) { /* private mode, etc. */ }
    return VALID_THEMES.includes(t) ? t : 'light';
  }

  function saveTheme(t) {
    try { localStorage.setItem(THEME_KEY, t); } catch (_) {}
  }

  function applyTheme(t) {
    // Manager theme is scoped to #manager-shell so it doesn't leak into the
    // customer .ui-shell that shares the same NUI page.
    const ms = document.getElementById('manager-shell');
    if (ms) ms.setAttribute('data-theme', t);
    // Also expose on the documentElement for any code that watches it (no
    // visual effect since manager.css selectors are scoped).
    document.documentElement.setAttribute('data-theme', t);
  }

  // Apply ASAP so when the manager-shell is first revealed it's themed correctly.
  // (#manager-shell may not exist yet at script load — applyTheme is no-op then;
  //  init() will call applyTheme again once the DOM is parsed.)
  applyTheme(loadTheme());

  const el = {
    stage:        document.getElementById('map-stage'),
    transform:    document.getElementById('map-transform'),
    image:        document.getElementById('map-image'),
    overlays:     document.getElementById('map-overlays'),
    tooltip:      document.getElementById('map-tooltip'),
    inspector:    document.getElementById('map-inspector'),

    btnAllOn:     document.getElementById('btn-all-on'),
    btnAllOff:    document.getElementById('btn-all-off'),

    btnZoomIn:    document.getElementById('zoom-in'),
    btnZoomOut:   document.getElementById('zoom-out'),
    btnZoomFit:   document.getElementById('zoom-fit'),
    zoomReadout:  document.getElementById('zoom-readout'),

    themeToggle:  document.getElementById('theme-toggle'),

    ftrZonesOn:    document.getElementById('ftr-zones-on'),
    metaMapCount:  document.getElementById('meta-map-count'),
    layerMetaZones:document.getElementById('layer-meta-zones'),

    tools: document.querySelectorAll('.tool[data-tool]'),
    panels: document.querySelectorAll('.panel[data-panel]'),
  };

  // ============================================================
  // PROJECTION (90° CW rotation built in)
  //
  //   Original render: image_x = world_X, image_y = -world_Y
  //   Rotated  render: image_x = world_Y, image_y =  world_X
  //
  //   So a zone bbox (minX, minY, maxX, maxY) projects to:
  //     left   = (minY - fb.minY) / fbYrange
  //     width  = (maxY - minY)    / fbYrange
  //     top    = (minX - fb.minX) / fbXrange
  //     height = (maxX - minX)    / fbXrange
  // ============================================================

  function projectBbox(b) {
    return {
      left:   ((b.minY - fb.minY) / fbYrange) * 100,
      width:  ((b.maxY - b.minY)    / fbYrange) * 100,
      top:    ((b.minX - fb.minX) / fbXrange) * 100,
      height: ((b.maxX - b.minX)    / fbXrange) * 100,
    };
  }

  function unionBbox(zone) {
    return {
      minX: Math.min(...zone.parts.map(p => p.bbox.minX)),
      maxX: Math.max(...zone.parts.map(p => p.bbox.maxX)),
      minY: Math.min(...zone.parts.map(p => p.bbox.minY)),
      maxY: Math.max(...zone.parts.map(p => p.bbox.maxY)),
    };
  }

  // ============================================================
  // OVERLAYS (zones)
  // ============================================================

  function buildZoneRenders() {
    const layer = document.createElement('div');
    layer.className = 'zone-renders';
    el.overlays.appendChild(layer);

    data.zones.forEach((zone) => {
      const ub = unionBbox(zone);
      const r = projectBbox(ub);
      const img = document.createElement('img');
      img.className = 'zone-render';
      img.dataset.id = zone.id;
      img.src = `manager_assets/zones/${zone.id}.webp`;
      img.alt = '';
      img.loading = 'lazy';
      img.style.left = r.left + '%';
      img.style.top = r.top + '%';
      img.style.width = r.width + '%';
      img.style.height = r.height + '%';
      layer.appendChild(img);
    });
  }

  function buildOverlay() {
    el.overlays.innerHTML = '';
    buildZoneRenders();

    data.zones.forEach((zone) => {
      zone.parts.forEach((part) => {
        const r = projectBbox(part.bbox);
        const z = document.createElement('div');
        z.className = 'zone on';
        z.dataset.id = zone.id;
        z.dataset.room = zone.room;
        z.dataset.index = zone.index;
        z.style.left   = r.left + '%';
        z.style.top    = r.top + '%';
        z.style.width  = r.width + '%';
        z.style.height = r.height + '%';

        z.addEventListener('click', (e) => {
          e.stopPropagation();
          if (state._dragMoved) return;
          selectZone(zone.id);
        });
        z.addEventListener('mouseenter', (e) => onZoneEnter(e, zone));
        z.addEventListener('mousemove',  (e) => moveTooltip(e));
        z.addEventListener('mouseleave', () => onZoneLeave());

        el.overlays.appendChild(z);
      });
    });
  }

  // ============================================================
  // ZOOM + PAN
  // ============================================================

  function applyTransform() {
    el.transform.style.transform =
      `translate(${state.panX}px, ${state.panY}px) scale(${state.zoom})`;
    el.zoomReadout.textContent = Math.round(state.zoom * 100) + '%';
  }

  function fitToStage() {
    const r = el.stage.getBoundingClientRect();
    const fitW = r.width  / MAP_W;
    const fitH = r.height / MAP_H;
    const fit = Math.min(fitW, fitH) * 0.96; // gentle padding
    state.zoom = fit;
    state.panX = (r.width  - MAP_W * fit) / 2;
    state.panY = (r.height - MAP_H * fit) / 2;
    applyTransform();
  }

  function zoomAt(stageX, stageY, newZoom) {
    newZoom = Math.max(ZOOM_MIN, Math.min(ZOOM_MAX, newZoom));
    if (newZoom === state.zoom) return;
    // keep the world point under (stageX, stageY) fixed
    state.panX = stageX - (stageX - state.panX) * (newZoom / state.zoom);
    state.panY = stageY - (stageY - state.panY) * (newZoom / state.zoom);
    state.zoom = newZoom;
    applyTransform();
  }

  function bindZoomControls() {
    // mouse wheel
    el.stage.addEventListener('wheel', (e) => {
      e.preventDefault();
      const r = el.stage.getBoundingClientRect();
      const cx = e.clientX - r.left;
      const cy = e.clientY - r.top;
      // exponential feels natural
      const factor = Math.exp(-e.deltaY * 0.0015);
      zoomAt(cx, cy, state.zoom * factor);
    }, { passive: false });

    // buttons (zoom relative to stage center)
    const zoomFromCenter = (factor) => {
      const r = el.stage.getBoundingClientRect();
      zoomAt(r.width / 2, r.height / 2, state.zoom * factor);
    };
    el.btnZoomIn.addEventListener('click',  () => zoomFromCenter(ZOOM_STEP_BTN));
    el.btnZoomOut.addEventListener('click', () => zoomFromCenter(1 / ZOOM_STEP_BTN));
    el.btnZoomFit.addEventListener('click', () => fitToStage());

    // pan via drag
    let panStart = null;
    state._dragMoved = false;

    el.stage.addEventListener('mousedown', (e) => {
      // don't pan via right-click
      if (e.button !== 0) return;
      panStart = { x: e.clientX, y: e.clientY, panX: state.panX, panY: state.panY };
      state._dragMoved = false;
      el.stage.classList.add('panning');
    });

    window.addEventListener('mousemove', (e) => {
      if (!panStart) return;
      const dx = e.clientX - panStart.x;
      const dy = e.clientY - panStart.y;
      if (Math.abs(dx) > 3 || Math.abs(dy) > 3) state._dragMoved = true;
      state.panX = panStart.panX + dx;
      state.panY = panStart.panY + dy;
      applyTransform();
    });

    window.addEventListener('mouseup', () => {
      panStart = null;
      el.stage.classList.remove('panning');
      // clear dragMoved on next tick so click handlers can read it first
      setTimeout(() => { state._dragMoved = false; }, 0);
    });
  }

  // ============================================================
  // ZONE STATE
  // ============================================================

  function toggleZone(id) {
    if (state.onZones.has(id)) state.onZones.delete(id);
    else                        state.onZones.add(id);
    refreshZone(id);
    refreshCounters();
    if (state.selectedZoneId === id) renderInspector(getZone(id));

    var store = window.CURRENT_STORE;
    if (store && store.id) {
      nuiPost('mgrToggleEntitySet', {
        storeId: store.id,
        setName: id,
        enabled: state.onZones.has(id),
      });
    }
  }

  function setAll(on) {
    if (on) data.zones.forEach(z => state.onZones.add(z.id));
    else    state.onZones.clear();
    document.querySelectorAll('.zone').forEach(z => {
      const isOn = state.onZones.has(z.dataset.id);
      z.classList.toggle('on', isOn);
      z.classList.toggle('off', !isOn);
    });
    document.querySelectorAll('.zone-render').forEach(img => {
      img.classList.toggle('off', !state.onZones.has(img.dataset.id));
    });
    refreshCounters();
    if (state.selectedZoneId) renderInspector(getZone(state.selectedZoneId));

    var store = window.CURRENT_STORE;
    if (store && store.id) {
      var sets = {};
      data.zones.forEach(z => { sets[z.id] = on; });
      nuiPost('mgrBatchToggleEntitySets', { storeId: store.id, sets: sets });
    }
  }

  function refreshZone(id) {
    const isOn = state.onZones.has(id);
    document.querySelectorAll(`.zone[data-id="${id}"]`).forEach(z => {
      z.classList.toggle('on', isOn);
      z.classList.toggle('off', !isOn);
    });
    document.querySelectorAll(`.zone-render[data-id="${id}"]`).forEach(img => {
      img.classList.toggle('off', !isOn);
    });
  }

  function getZone(id) {
    return data.zones.find(z => z.id === id);
  }

  // ============================================================
  // HOVER / TOOLTIP / INSPECTOR
  // ============================================================

  function selectZone(id) {
    state.selectedZoneId = id;
    document.querySelectorAll('.zone.focus').forEach(z => z.classList.remove('focus'));
    document.querySelectorAll(`.zone[data-id="${id}"]`).forEach(z => z.classList.add('focus'));
    renderInspector(getZone(id));
  }

  function onZoneEnter(e, zone) {
    document.querySelectorAll('.zone.hover').forEach(z => z.classList.remove('hover'));
    document.querySelectorAll(`.zone[data-id="${zone.id}"]`).forEach(z => z.classList.add('hover'));

    const isOn = state.onZones.has(zone.id);
    el.tooltip.innerHTML = `<strong>${escapeHtml(roomLabel(zone.room))} ${escapeHtml(zone.index)}</strong>${escapeHtml(isOn ? t('mgr_on') : t('mgr_off'))} · ${escapeHtml(t('mgr_zone_click_select'))}`;
    el.tooltip.classList.add('show');
    moveTooltip(e);
  }

  function onZoneLeave() {
    el.tooltip.classList.remove('show');
    document.querySelectorAll('.zone.hover').forEach(z => z.classList.remove('hover'));
  }

  function moveTooltip(e) {
    const r = el.stage.getBoundingClientRect();
    el.tooltip.style.left = (e.clientX - r.left) + 'px';
    el.tooltip.style.top  = (e.clientY - r.top)  + 'px';
  }

  function renderInspector(zone) {
    const isOn = state.onZones.has(zone.id);
    const partCount = zone.parts.length;
    const area = zone.parts.reduce((a, p) =>
      a + (p.bbox.maxX - p.bbox.minX) * (p.bbox.maxY - p.bbox.minY), 0);
    const p0 = zone.parts[0].bbox;
    const w = (p0.maxX - p0.minX).toFixed(1);
    const d = (p0.maxY - p0.minY).toFixed(1);

    // Per-zone members (raw model names + counts). Match at render time so newly-added
    // catalog items become "matched" immediately without re-running Blender.
    const zoneModels = (window.ZONE_CATALOG_DATA && window.ZONE_CATALOG_DATA[zone.id]) || [];
    const baseItems = (window.CATALOG_DATA && window.CATALOG_DATA.items) || [];

    // Build model -> item lookup across base + additions
    const itemByModel = {};
    for (const it of baseItems) {
      if (it.model) itemByModel[it.model] = it;
    }
    if (typeof CATALOG !== 'undefined') {
      for (const it of CATALOG.additions) {
        if (it.model) itemByModel[it.model] = it;
      }
    }

    let totalValue = 0;
    let hiddenInZone = 0;
    const matched   = [];
    const unlisted  = [];

    for (const z of zoneModels) {
      const base = itemByModel[z.model];
      if (!base) {
        unlisted.push({ model: z.model, count: z.count });
        continue;
      }
      let price = base.price;
      let name  = base.name;
      let visible = true;
      if (typeof CATALOG !== 'undefined') {
        const ov = CATALOG.overrides[base.id];
        if (ov && ov.price != null) price = ov.price;
        if (ov && ov.name != null)  name  = ov.name;
        if (CATALOG.hidden[base.id]) visible = false;
      }
      totalValue += (Number(price) || 0) * z.count;
      if (!visible) hiddenInZone += 1;
      matched.push({ id: base.id, count: z.count, name, price, image: base.image, visible });
    }

    const totalUnits = matched.reduce((a, b) => a + b.count, 0);

    el.inspector.innerHTML = `
      <div class="insp-section">
        <span class="insp-label">${escapeHtml(t('mgr_insp_selected_zone'))}</span>
        <span class="insp-zone-id">${escapeHtml(roomLabel(zone.room))} ${escapeHtml(zone.index)}</span>
        <span class="insp-room-tag">${escapeHtml(roomLabel(zone.room))}</span>
      </div>

      <div class="insp-state ${isOn ? 'on' : 'off'}">
        <span class="insp-state-label">${isOn ? '● ' + escapeHtml(t('mgr_insp_active')) : '○ ' + escapeHtml(t('mgr_insp_inactive'))}</span>
        <button class="insp-toggle" type="button" data-req="zones.edit">${escapeHtml(isOn ? t('mgr_insp_disable') : t('mgr_insp_enable'))}</button>
      </div>

      <div class="insp-section">
        <span class="insp-label">${escapeHtml(t('mgr_insp_layout'))}</span>
        <div class="insp-meta-grid">
          <div><span class="k">${escapeHtml(t('mgr_insp_parts'))}</span><span class="v">${partCount}</span></div>
          <div><span class="k">${escapeHtml(t('mgr_insp_area'))}</span><span class="v">${escapeHtml(t('mgr_insp_sq_m', area.toFixed(1)))}</span></div>
          <div><span class="k">${escapeHtml(t('mgr_insp_width'))}</span><span class="v">${escapeHtml(t('mgr_insp_m', w))}</span></div>
          <div><span class="k">${escapeHtml(t('mgr_insp_depth'))}</span><span class="v">${escapeHtml(t('mgr_insp_m', d))}</span></div>
        </div>
      </div>

      <div class="insp-section">
        <span class="insp-label">
          ${escapeHtml(hiddenInZone
            ? t('mgr_insp_products_delisted', matched.length, totalUnits, hiddenInZone)
            : t('mgr_insp_products', matched.length, totalUnits))}
        </span>
        <div class="insp-prop-total">
          ${escapeHtml(t('mgr_insp_total_value'))} <strong>${escapeHtml(fmtPrice(totalValue))}</strong>
        </div>
        <div class="insp-prop-list">
          ${matched.length === 0
            ? '<div class="insp-prop-empty">' + escapeHtml(t('mgr_insp_no_products')) + '</div>'
            : matched.map(it => `
              <div class="insp-prop-row${it.visible ? '' : ' delisted'}" data-go-cat="${escapeHtml(it.id)}" title="${escapeHtml(t('mgr_insp_click_edit'))}">
                <div class="insp-prop-img">
                  ${it.image
                    ? `<img loading="lazy" src="../${escapeHtml(it.image)}" onerror="this.replaceWith(Object.assign(document.createElement('i'),{className:'fas fa-image'}))">`
                    : `<i class="fas fa-image"></i>`}
                </div>
                <div class="insp-prop-main">
                  <div class="insp-prop-name">${escapeHtml(it.name || t('mgr_unnamed'))}</div>
                  <div class="insp-prop-id">${escapeHtml(it.id)}</div>
                </div>
                <div class="insp-prop-meta">
                  <div class="insp-prop-price">${escapeHtml(fmtPrice(it.price))}</div>
                  ${it.count > 1 ? `<div class="insp-prop-count">×${it.count}</div>` : ''}
                </div>
              </div>
            `).join('')}
        </div>
      </div>

      ${unlisted.length > 0 ? `
        <div class="insp-section">
          <span class="insp-label">${escapeHtml(t('mgr_insp_unlisted', unlisted.length))}</span>
          <div class="insp-prop-list">
            ${unlisted.map(u => `
              <div class="insp-prop-row insp-prop-unlisted">
                <div class="insp-prop-img"><i class="fas fa-image"></i></div>
                <div class="insp-prop-main">
                  <div class="insp-prop-name" style="color:var(--yt-text-muted);">${escapeHtml(t('mgr_insp_not_in_catalog'))}</div>
                  <div class="insp-prop-id">${escapeHtml(u.model)}</div>
                </div>
                <div class="insp-prop-meta">
                  ${u.count > 1 ? `<div class="insp-prop-count">×${u.count}</div>` : ''}
                </div>
              </div>
            `).join('')}
          </div>
        </div>
      ` : ''}

      <div class="insp-section">
        <span class="insp-label">${escapeHtml(t('mgr_insp_entity_set'))}</span>
        <span style="font-family:'JetBrains Mono',monospace;font-size:10.5px;color:var(--yt-text-muted);">${escapeHtml(zone.id)}</span>
      </div>
    `;

    const btn = el.inspector.querySelector('.insp-toggle');
    if (btn) btn.addEventListener('click', () => toggleZone(zone.id));

    el.inspector.querySelectorAll('[data-go-cat]').forEach(row => {
      row.addEventListener('click', () => goToCatalogItem(row.dataset.goCat));
    });

  }

  function goToCatalogItem(id) {
    switchTool('catalog');
    requestAnimationFrame(() => {
      catInit();
      // Clear filters/search so the item is reachable
      CATALOG.searchTerm = '';
      CATALOG.filterCat  = '';
      CATALOG.filterVis  = 'all';
      CATALOG.filterMod  = 'all';
      const ss = document.getElementById('cat-search');
      const sc = document.getElementById('cat-search-clear');
      if (ss) ss.value = '';
      if (sc) sc.classList.add('hidden');
      const fc = document.getElementById('cat-filter-cat');  if (fc) fc.value = '';
      const fv = document.getElementById('cat-filter-vis');  if (fv) fv.value = 'all';
      const fm = document.getElementById('cat-filter-mod');  if (fm) fm.value = 'all';

      CATALOG.selectedId = id;
      catRenderList();
      catRenderEdit();

      setTimeout(() => {
        const row = document.querySelector(`.cat-row[data-id="${CSS.escape(id)}"]`);
        if (row) row.scrollIntoView({ behavior: 'smooth', block: 'center' });
      }, 60);
    });
  }

  // ============================================================
  // COUNTERS
  // ============================================================

  function refreshCounters() {
    const onCount = state.onZones.size;
    const total = data.zones.length;
    el.ftrZonesOn.textContent = onCount;
    document.querySelector('.ftr-mute').textContent = t('mgr_ftr_zones_on', total);
    el.metaMapCount.textContent = `${onCount}/${total}`;
    el.layerMetaZones.textContent = total;
  }

  // ============================================================
  // TOOL SWITCHER + LAYERS
  // ============================================================

  function switchTool(name) {
    state.activeTool = name;
    el.tools.forEach(t => t.classList.toggle('active', t.dataset.tool === name));
    el.panels.forEach(p => p.classList.toggle('hidden', p.dataset.panel !== name));
    if (name === 'map') requestAnimationFrame(fitToStage);
    if (name === 'catalog') catInit();
    if (name === 'sets') setsRefresh();
    if (name === 'stock') stockInit();
    if (name === 'markup') markupInit();
    if (name === 'staff') staffInit();
    if (name === 'sales') salesInit();
    if (name === 'vault') vaultInit();
    applyPerms();   // re-sweep gating after the panel (re)renders its controls
  }

  // ============================================================
  // STOCK TOOL — view per-class levels + restock (Active mode only)
  // ============================================================
  // Freight ordering state (Phase 8). The Stock tab is a freight purchase order:
  // add pallets per class to a draft, see the cost vs the vault, then pay.
  let freightOrder = {};   // { [class]: pallets } — the draft order
  let freightRates = {};   // { [class]: $/pallet } from the server
  let freightVault = 0;    // current store vault balance
  let freightMode = 'instant';
  let freightWageReserve = 0;   // vault-held unload wage per physical pallet (0 = none)
  let currentShipment = null;   // active shipment (Phase 9) — gates ordering while open

  const STOCK_ICONS = {
    clutter: 'fa-shapes', lighting: 'fa-lightbulb', soft: 'fa-bed',
    electronics: 'fa-tv', surfaces: 'fa-table', seating: 'fa-chair',
    storage: 'fa-box-archive', fixtures: 'fa-sink', bulky: 'fa-warehouse'
  };
  const fmtMoney = function (n) { return '$' + Math.round(n || 0).toLocaleString(); };

  // Any stock class at or below Config.Stock.lowPercent of its ceiling turns the
  // Stock tab red, so a manager sees it from any panel instead of having to open
  // Stock to find out. Reads the pools already pushed at tablet open — no fetch.
  function stockWarnRefresh() {
    const tab = document.querySelector('.tool[data-tool="stock"]');
    if (!tab) return;
    const low = [];
    if (window.YT_ECONOMY_MODE === 'Active') {
      const pools = window.YT_STOCK_POOLS || {};
      const mx = window.YT_STOCK_MAX || {};
      const pct = Number(window.YT_STOCK_LOW_PCT) || 20;
      Object.keys(pools).forEach(function (cls) {
        const max = Number(mx[cls]) || 0;
        if (max <= 0) return;
        if (((Number(pools[cls]) || 0) / max) * 100 <= pct) low.push(cls);
      });
    }
    tab.classList.toggle('tool-warn', low.length > 0);
    let dot = tab.querySelector('.tool-warn-dot');
    if (low.length) {
      if (!dot) {
        dot = document.createElement('span');
        dot.className = 'tool-warn-dot';
        tab.appendChild(dot);
      }
      tab.dataset.tip = low.length === 1 ? t('mgr_stock_low_one', low.length, low.join(', '))
        : t('mgr_stock_low_many', low.length, low.join(', '));
    } else {
      if (dot) dot.remove();
      delete tab.dataset.tip;
    }
  }
  window.ytStockWarn = stockWarnRefresh;

  function stockInit() {
    stockWarnRefresh();
    const grid = document.getElementById('stock-grid');
    const note = document.getElementById('stock-note');
    const cart = document.getElementById('freight-cart');
    if (!grid || !note) return;

    const pill = document.getElementById('stock-mode-pill');
    if (pill) {
      const active = window.YT_ECONOMY_MODE === 'Active';
      pill.textContent = active ? t('mgr_on') : t('mgr_off');
      pill.classList.toggle('off', !active);
    }

    if (window.YT_ECONOMY_MODE !== 'Active') {
      note.textContent = t('mgr_stock_passive');
      grid.innerHTML = '';
      if (cart) cart.innerHTML = '';
      return;
    }

    // Pull the active shipment (Phase 9), then rates + vault, then render.
    const store = window.YT_STORE || {};
    fetch('https://prompt_youtool_store_system/getShipment', {
      method: 'POST', body: JSON.stringify({ storeId: store.id })
    }).then(function (r) { return r.json(); }).then(function (s) {
      currentShipment = (s && s.id) ? s : null;
    }).catch(function () { currentShipment = null; }).finally(function () {
      renderShipmentStrip();
      fetch('https://prompt_youtool_store_system/getFreightRates', {
        method: 'POST', body: JSON.stringify({ storeId: store.id })
      }).then(function (r) { return r.json(); }).then(function (data) {
        data = data || {};
        freightRates = data.rates || {};
        freightVault = data.vault || 0;
        freightMode = data.mode || 'instant';
        freightWageReserve = data.wageReservePerPallet || 0;
        renderStock(data);
      }).catch(function () {
        freightRates = {}; freightVault = 0; freightWageReserve = 0; renderStock({});
      });
    });
  }

  // Active-shipment strip: state badge, per-pallet progress, dispatch/cancel.
  function renderShipmentStrip() {
    const el = document.getElementById('freight-shipment-strip');
    if (!el) return;
    const s = currentShipment;
    if (!s) { el.classList.add('hidden'); el.innerHTML = ''; return; }

    const stateLabel = {
      ordered: t('mgr_ship_ordered'),
      in_transit: t('mgr_ship_in_transit'),
      at_dock: t('mgr_ship_at_dock'),
    }[s.state] || s.state;

    const pallets = s.pallets || [];
    const rows = pallets.map(function (p) {
      const pct = Math.round(((p.boxesDone || 0) / (p.boxesTotal || 1)) * 100);
      return '<div class="ship-pallet' + (p.done ? ' done' : '') + '">' +
        '<span class="ship-class"><i class="fas ' + (STOCK_ICONS[p.class] || 'fa-cube') + '"></i> ' + escapeHtml(p.class) + '</span>' +
        '<span class="ship-boxes">' + (p.done ? '✓ ' + escapeHtml(t('mgr_ship_stocked')) : escapeHtml(t('mgr_ship_boxes', p.boxesDone || 0, p.boxesTotal || 0))) + '</span>' +
        '<span class="ship-bar"><i style="width:' + (p.done ? 100 : pct) + '%"></i></span>' +
      '</div>';
    }).join('');

    const dispatchBtn = (s.mode === 'self' && s.state === 'ordered')
      ? '<button class="ship-btn ship-dispatch" id="ship-dispatch" type="button"><i class="fas fa-truck-fast"></i> ' + escapeHtml(t('mgr_ship_dispatch')) + '</button>' : '';
    const wages = (s.wagePot && s.wagePot > 0) ? ' · ' + t('mgr_ship_wages', fmtMoney(s.wagePot)) : '';

    el.innerHTML =
      '<div class="ship-head">' +
        '<span class="ship-badge ship-' + escapeHtml(s.state) + '">' + escapeHtml(stateLabel) + '</span>' +
        '<span class="ship-meta">' + escapeHtml(t('mgr_ship_meta', pallets.length, fmtMoney(s.freightCost || 0)) + wages) + '</span>' +
        '<span class="ship-actions">' + dispatchBtn +
          '<button class="ship-btn ship-cancel" id="ship-cancel" type="button">' + escapeHtml(t('ui_cancel')) + '</button>' +
        '</span>' +
      '</div>' +
      '<div class="ship-pallets">' + rows + '</div>';
    el.classList.remove('hidden');

    const store = window.YT_STORE || {};
    const d = document.getElementById('ship-dispatch');
    if (d) d.addEventListener('click', function () {
      fetch('https://prompt_youtool_store_system/dispatchTruck', {
        method: 'POST', body: JSON.stringify({ storeId: store.id })
      }).catch(function () {});
    });
    // two-click arm instead of window.confirm (unreliable in CEF)
    const c = document.getElementById('ship-cancel');
    if (c) c.addEventListener('click', function () {
      if (!c.dataset.armed) {
        c.dataset.armed = '1';
        c.textContent = t('mgr_ship_cancel_confirm');
        setTimeout(function () {
          if (c && c.dataset) { delete c.dataset.armed; c.textContent = t('ui_cancel'); }
        }, 3500);
        return;
      }
      fetch('https://prompt_youtool_store_system/cancelShipment', {
        method: 'POST', body: JSON.stringify({ storeId: store.id })
      }).catch(function () {});
    });
  }

  function renderStock(data) {
    const grid = document.getElementById('stock-grid');
    const note = document.getElementById('stock-note');
    const pools = window.YT_STOCK_POOLS || {};
    const cp = (data && data.classPoints) || window.YT_STOCK_CLASS_POINTS || {};
    const mx = window.YT_STOCK_MAX || {};
    const pp = (data && data.palletPoints) || window.YT_PALLET_POINTS || 100;
    const store = window.YT_STORE || {};

    note.innerHTML = tHtml('mgr_stock_note', '<b>' + escapeHtml(store.name || store.id || '—') + '</b>', pp,
      '<b>' + escapeHtml(freightMode) + '</b>');

    const catItems = (window.CATALOG_DATA && window.CATALOG_DATA.items) || [];
    const byClass = {};
    catItems.forEach(function (it) {
      const c = it.stockClass || 'unknown';
      (byClass[c] = byClass[c] || []).push(it);
    });

    let html = '';
    Object.keys(cp).sort().forEach(function (cls) {
      const pts = pools[cls] || 0;
      const units = Math.floor(pts / (cp[cls] || 1));
      const max = mx[cls] || 0;                       // 0 = uncapped (no bar)
      const pct = max > 0 ? Math.min(100, Math.round((pts / max) * 100)) : 0;
      const lvl = pct < 25 ? 'lvl-low' : (pct < 60 ? 'lvl-mid' : 'lvl-high');
      const icon = STOCK_ICONS[cls] || 'fa-cube';
      const itemCount = (byClass[cls] || []).length;
      const full = max > 0 && pts >= max;             // at capacity — can't order
      const ppl = freightRates[cls] || 0;
      const qty = freightOrder[cls] || 0;
      const unitsPerPallet = Math.floor(pp / (cp[cls] || 1));   // whole items a pallet adds
      // Green preview segment = what this draft order will ADD (clamped to room).
      const pendPts = max > 0 ? Math.min(qty * pp, Math.max(0, max - pts)) : 0;
      const pendPct = max > 0 ? Math.min(100 - pct, Math.round((pendPts / max) * 100)) : 0;
      const ptsLabel = max > 0
        ? (escapeHtml(t('mgr_stock_pts_of', pts, max)) + ' <small>(' + escapeHtml(t('mgr_stock_units_pct', units, pct)) + (full ? ' · ' + escapeHtml(t('mgr_stock_full')) : '') + ')</small>')
        : (escapeHtml(t('mgr_stock_pts', pts)) + ' <small>(' + escapeHtml(t('mgr_stock_units_inf', units)) + ')</small>');
      html += '' +
        '<div class="stock-row' + (full ? ' is-full' : '') + '">' +
          '<div class="stock-row-head">' +
            '<span class="stock-class"><i class="fas ' + icon + ' stock-ico"></i> ' + escapeHtml(cls) + '</span>' +
            '<span class="stock-pts">' + ptsLabel + '</span>' +
          '</div>' +
          (max > 0 ? '<div class="stock-bar"><div class="stock-bar-fill ' + lvl + '" style="width:' + pct + '%"></div>' +
                     '<div class="stock-bar-pending" data-class="' + escapeHtml(cls) + '" style="width:' + pendPct + '%"></div></div>' : '') +
          '<div class="stock-act">' +
            (full
              ? '<span class="stock-fulltag">' + escapeHtml(t('mgr_stock_full_cant_order')) + '</span>'
              : '<div class="stepper" data-class="' + escapeHtml(cls) + '">' +
                  '<button class="step-dn" type="button">−</button>' +
                  '<span class="step-qty">' + qty + '</span>' +
                  '<button class="step-up" type="button">+</button>' +
                '</div>' +
                '<span class="stock-ppl">' + escapeHtml(t('mgr_stock_per_plt', fmtMoney(ppl))) + ' <small>· ' + escapeHtml(t('mgr_stock_plt_info', pp, unitsPerPallet)) + '</small></span>') +
            '<button class="stock-toggle" data-class="' + escapeHtml(cls) + '" type="button"><i class="fas fa-chevron-down"></i> ' + escapeHtml(t('mgr_items_many', itemCount)) + '</button>' +
          '</div>' +
          '<div class="stock-items hidden" data-class="' + escapeHtml(cls) + '"></div>' +
        '</div>';
    });
    grid.innerHTML = html;

    // Phase 9: while a shipment is open, ordering is locked (dock must clear first).
    if (currentShipment) {
      grid.querySelectorAll('.stepper button').forEach(function (b) { b.disabled = true; });
      grid.classList.add('order-gated');
    } else {
      grid.classList.remove('order-gated');
    }

    // Pallet steppers → edit the draft order (capped to what fits the class).
    grid.querySelectorAll('.stepper').forEach(function (st) {
      const cls = st.dataset.class;
      const max = mx[cls] || 0;
      const pts = pools[cls] || 0;
      const maxPallets = max > 0 ? Math.ceil(Math.max(0, max - pts) / pp) : 999;
      const curPct = max > 0 ? Math.min(100, Math.round((pts / max) * 100)) : 0;
      const qtyEl = st.querySelector('.step-qty');
      const pendEl = grid.querySelector('.stock-bar-pending[data-class="' + cls + '"]');
      function syncPend() {
        if (!pendEl || max <= 0) return;
        const pendPts = Math.min((freightOrder[cls] || 0) * pp, Math.max(0, max - pts));
        pendEl.style.width = Math.min(100 - curPct, Math.round((pendPts / max) * 100)) + '%';
      }
      st.querySelector('.step-up').addEventListener('click', function () {
        freightOrder[cls] = Math.min(maxPallets, (freightOrder[cls] || 0) + 1);
        qtyEl.textContent = freightOrder[cls];
        syncPend(); renderFreightCart();
      });
      st.querySelector('.step-dn').addEventListener('click', function () {
        freightOrder[cls] = Math.max(0, (freightOrder[cls] || 0) - 1);
        qtyEl.textContent = freightOrder[cls];
        syncPend(); renderFreightCart();
      });
    });

    // Expand/collapse the catalog list for a class (lazy-rendered on first open).
    grid.querySelectorAll('.stock-toggle').forEach(function (btn) {
      btn.addEventListener('click', function () {
        const cls = btn.dataset.class;
        const box = grid.querySelector('.stock-items[data-class="' + cls + '"]');
        if (!box) return;
        if (!box.dataset.filled) {
          const items = (byClass[cls] || []).slice().sort(function (a, b) {
            return (a.name || '').localeCompare(b.name || '');
          });
          box.innerHTML = items.map(function (it) {
            return '<div class="stock-item"><span class="si-name">' + escapeHtml(it.name || it.model || it.id) +
                   '</span><span class="si-cat">' + escapeHtml(it.category || '') + '</span></div>';
          }).join('') || '<div class="stock-item"><span class="si-name">' + escapeHtml(t('mgr_stock_no_items')) + '</span></div>';
          box.dataset.filled = '1';
        }
        const collapsed = box.classList.toggle('hidden');
        btn.classList.toggle('open', !collapsed);
      });
    });

    renderFreightCart();
  }

  // Render the freight order sidebar: line items, totals, vault check, confirm.
  function renderFreightCart() {
    const cart = document.getElementById('freight-cart');
    if (!cart) return;
    const pools = window.YT_STOCK_POOLS || {};
    const mx = window.YT_STOCK_MAX || {};
    const pp = window.YT_PALLET_POINTS || 100;

    let lines = '', totalCost = 0, totalPallets = 0, totalPoints = 0, wageReserve = 0;
    Object.keys(freightOrder).sort().forEach(function (cls) {
      const pallets = freightOrder[cls] || 0;
      if (pallets <= 0) return;
      const max = mx[cls] || 0;
      const pts = pools[cls] || 0;
      const room = max > 0 ? Math.max(0, max - pts) : pallets * pp;
      const points = Math.min(pallets * pp, room);          // only what actually fits
      if (points <= 0) return;
      const ppt = (freightRates[cls] || 0) / pp;            // $/point from $/pallet
      const cost = Math.floor(points * ppt);
      totalCost += cost; totalPallets += pallets; totalPoints += points;
      wageReserve += Math.ceil(points / pp) * freightWageReserve;   // server splits lines into pp-point pallets
      lines += '<div class="fc-line"><span class="fc-l">' + escapeHtml(cls) + ' × ' + escapeHtml(t('mgr_fc_plt', pallets)) +
               ' <small>(' + escapeHtml(t('mgr_fc_pt', points)) + ')</small></span><span class="fc-r">' + fmtMoney(cost) + '</span></div>';
    });

    // The vault pays freight + the reserved wage pot in one debit.
    const due = totalCost + wageReserve;
    const after = freightVault - due;
    let btn;
    if (currentShipment) {
      btn = '<button class="fc-confirm dis" disabled>' + escapeHtml(t('mgr_fc_shipment_open')) + '</button>';
    } else if (totalCost <= 0) {
      btn = '<button class="fc-confirm dis" disabled>' + escapeHtml(t('mgr_fc_add_pallets')) + '</button>';
    } else if (due > freightVault) {
      btn = '<button class="fc-confirm dis" disabled>' + escapeHtml(t('mgr_fc_need_more', fmtMoney(due - freightVault))) + '</button>';
    } else {
      btn = '<button class="fc-confirm" id="fc-confirm" type="button" data-req="stock.order">' + escapeHtml(t('mgr_fc_confirm_pay', fmtMoney(due))) + '</button>';
    }

    cart.innerHTML =
      '<div class="fc-head"><i class="fas fa-truck"></i> ' + escapeHtml(t('mgr_fc_title')) +
        (totalCost > 0 ? '<button class="fc-clear" id="fc-clear" type="button">' + escapeHtml(t('mgr_fc_clear')) + '</button>' : '') + '</div>' +
      (lines || '<div class="fc-empty">' + escapeHtml(t('mgr_fc_empty')) + '</div>') +
      '<div class="fc-tot"><span>' + escapeHtml(t('mgr_fc_plt', totalPallets) + ' · ' + t('mgr_fc_pt', totalPoints) +
        (wageReserve > 0 ? ' · ' + t('mgr_ship_wages', fmtMoney(wageReserve)) : '')) + '</span><span class="fc-big">' + fmtMoney(due) + '</span></div>' +
      '<div class="fc-vault"><span>' + escapeHtml(t('mgr_fc_vault_balance')) + '</span><span>' + fmtMoney(freightVault) + '</span></div>' +
      '<div class="fc-vault"><span>' + escapeHtml(t('mgr_fc_after_order')) + '</span><span class="' + (after < 0 ? 'bad' : 'ok') + '">' + fmtMoney(after) + '</span></div>' +
      btn;

    const confirm = document.getElementById('fc-confirm');
    if (confirm) confirm.addEventListener('click', function () {
      const store = window.YT_STORE || {};
      fetch('https://prompt_youtool_store_system/orderFreight', {
        method: 'POST', body: JSON.stringify({ storeId: store.id, order: freightOrder })
      }).catch(function () {});
      freightOrder = {};                 // optimistic clear; stockChanged broadcast re-renders
      renderFreightCart();
    });
    const clr = document.getElementById('fc-clear');
    if (clr) clr.addEventListener('click', function () { freightOrder = {}; stockInit(); });
  }

  window.ytStockRefresh = stockInit;

  // Debounce per key so spinner clicks / typing don't fire a server set on every
  // step — only the final value after the user pauses (~0.6s) is committed.
  const _markupTimers = {};
  function debounceMarkup(key, fn, ms) {
    clearTimeout(_markupTimers[key]);
    _markupTimers[key] = setTimeout(fn, ms || 600);
  }

  // ============================================================
  // MARKUP TOOL — per-category franchise margin (sets store profit)
  // ============================================================
  function markupInit() {
    const grid = document.getElementById('markup-grid');
    const note = document.getElementById('markup-note');
    if (!grid || !note) return;

    const mk = window.YT_MARKUP || { global: 0, categories: {} };
    const cats = (window.CATALOG_DATA && window.CATALOG_DATA.items)
      ? Array.from(new Set(window.CATALOG_DATA.items.map(function (i) { return i.category; }).filter(Boolean))).sort()
      : [];
    note.textContent = t('mgr_markup_note');

    const allowNeg = !!window.YT_ALLOW_NEGATIVE;
    const minPct = allowNeg ? -100 : 0;   // single source of truth for the floor
    const capPct = (window.YT_MARKUP_MAX && window.YT_MARKUP_MAX > 0) ? window.YT_MARKUP_MAX : 0;
    const numMax = capPct > 0 ? capPct : 10000;     // server-owner ceiling (0 = none)
    const sliderMax = capPct > 0 ? Math.min(capPct, 100) : 100;
    if (capPct > 0) note.textContent += ' ' + t('mgr_markup_cap', capPct);
    if (allowNeg) note.textContent += ' ' + t('mgr_markup_neg_note');
    function signClass(v) { return v < 0 ? 'neg' : (v > 0 ? 'pos' : 'zero'); }
    function applySign(slider, v) {
      slider.classList.remove('neg', 'pos', 'zero');
      slider.classList.add(signClass(v));
    }
    function row(scope, label, value, isOverride) {
      const v = Math.round(value || 0);
      const sliderVal = Math.max(minPct, Math.min(sliderMax, v));
      return '' +
        '<div class="markup-row" data-req="markup.edit" data-scope="' + encodeURIComponent(scope) + '">' +
          '<span class="markup-label">' + escapeHtml(label) + (isOverride ? '' : ' <small>(' + escapeHtml(t('mgr_markup_global_tag')) + ')</small>') + '</span>' +
          '<input type="range" min="' + minPct + '" max="' + sliderMax + '" step="1" value="' + sliderVal + '" class="markup-slider ' + signClass(v) + '">' +
          '<span class="markup-val"><input type="number" min="' + minPct + '" max="' + numMax + '" value="' + v + '" class="markup-num">%</span>' +
        '</div>';
    }

    let html = '';
    html += '<div class="markup-section">' + escapeHtml(t('mgr_markup_global_default')) + '</div>';
    html += row('global', t('mgr_markup_all_cats'), mk.global || 0, true);
    html += '<div class="markup-section">' + escapeHtml(t('mgr_markup_per_category')) + '</div>';
    cats.forEach(function (c) {
      const has = Object.prototype.hasOwnProperty.call(mk.categories || {}, c);
      const val = has ? mk.categories[c] : (mk.global || 0);
      html += row(c, c, val, has);
    });
    grid.innerHTML = html;

    function apply(scope, percent) {
      const kind = scope === 'global' ? 'global' : 'category';
      const key = kind === 'category' ? scope : null;
      const store = window.YT_STORE || {};
      fetch('https://prompt_youtool_store_system/setMarkup', {
        method: 'POST', body: JSON.stringify({ storeId: store.id, kind: kind, key: key, percent: percent })
      }).catch(function () {});
    }

    grid.querySelectorAll('.markup-row').forEach(function (rowEl) {
      const scope = decodeURIComponent(rowEl.dataset.scope);
      const slider = rowEl.querySelector('.markup-slider');
      const num = rowEl.querySelector('.markup-num');
      // While dragging ('input') only update the number + line color — do NOT
      // apply. Apply on 'change', which fires when the slider is released.
      slider.addEventListener('input', function () {
        num.value = slider.value;
        applySign(slider, parseInt(num.value, 10) || 0);
      });
      slider.addEventListener('change', function () {
        debounceMarkup(scope, function () { apply(scope, parseInt(num.value, 10) || 0); });
      });
      num.addEventListener('input', function () {
        let nv = parseInt(num.value, 10) || 0;
        if (nv > numMax) { nv = numMax; num.value = nv; }   // honor the server cap in-UI
        slider.value = Math.min(sliderMax, Math.max(minPct, nv));
        applySign(slider, nv);
        debounceMarkup(scope, function () { apply(scope, nv); });
      });
    });
  }
  window.ytMarkupRefresh = markupInit;

  // ============================================================
  // STAFF TOOL (Phase 5b) — roster + role/permission editor
  // ============================================================
  function sEsc(s) {
    return String(s == null ? '' : s).replace(/[&<>"]/g, function (c) {
      return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c];
    });
  }

  // In-NUI text prompt — window.prompt() freezes CEF. Returns Promise<string|null>
  // (trimmed; null on empty/cancel). Requires #mgr-prompt-modal in the DOM.
  function ytPrompt(title, opts) {
    opts = opts || {};
    return new Promise(function (resolve) {
      const modal = document.getElementById('mgr-prompt-modal');
      const input = document.getElementById('mgr-prompt-input');
      const titleEl = document.getElementById('mgr-prompt-title');
      const okBtn = document.getElementById('mgr-prompt-ok');
      const cancelBtn = document.getElementById('mgr-prompt-cancel');
      const xBtn = document.getElementById('mgr-prompt-x');
      if (!modal || !input) { resolve(null); return; }
      titleEl.textContent = title || t('mgr_prompt_enter_value');
      input.value = opts.default || '';
      input.placeholder = opts.placeholder || '';
      modal.classList.remove('hidden');
      setTimeout(function () { input.focus(); input.select(); }, 30);
      function done(val) {
        modal.classList.add('hidden');
        okBtn.onclick = cancelBtn.onclick = xBtn.onclick = input.onkeydown = null;
        resolve(val);
      }
      okBtn.onclick = function () { const v = input.value.trim(); done(v || null); };
      cancelBtn.onclick = function () { done(null); };
      xBtn.onclick = function () { done(null); };
      input.onkeydown = function (e) {
        if (e.key === 'Enter') { e.preventDefault(); done(input.value.trim() || null); }
        else if (e.key === 'Escape') { e.preventDefault(); done(null); }
      };
    });
  }

  // Plain-language descriptions shown on hover (native title tooltip, ~1s delay)
  // so people understand what each permission actually grants.
  // Values are locale keys (strings arrive after this file loads) — read via t().
  const PERM_DESC = {
    'markup.view':      'mgr_perm_markup_view',
    'markup.edit':      'mgr_perm_markup_edit',
    'markup.negative':  'mgr_perm_markup_negative',
    'delist.edit':      'mgr_perm_delist_edit',
    'sets.view':        'mgr_perm_sets_view',
    'sets.edit':        'mgr_perm_sets_edit',
    'stock.view':       'mgr_perm_stock_view',
    'stock.order':      'mgr_perm_stock_order',
    'freight.dispatch': 'mgr_perm_freight_dispatch',
    'freight.cancel':   'mgr_perm_freight_cancel',
    'freight.unload':   'mgr_perm_freight_unload',
    'placements.edit':  'mgr_perm_placements_edit',
    'zones.edit':       'mgr_perm_zones_edit',
    'vault.view':       'mgr_perm_vault_view',
    'vault.withdraw':   'mgr_perm_vault_withdraw',
    'vault.deposit':    'mgr_perm_vault_deposit',
    'sales.view':       'mgr_perm_sales_view',
    'staff.view':       'mgr_perm_staff_view',
    'staff.edit':       'mgr_perm_staff_edit'
  };

  const expandedRoles = new Set();   // which role cards are expanded (persists across re-renders)

  // ---- Permission gating ---------------------------------------------------
  // PERM = the viewer's OWN resolved permission map for the current store
  // (server getPermMap). Absent key = not granted. Drives which tabs are shown
  // and which controls are locked. The SERVER enforces every mutation
  // (Roles.Has) — this is the UX reflection, not the security boundary.
  let PERM = {};
  let _permGuard = false;
  let _permLoaded = false;   // stay dormant until the real perm map arrives
  function hasPerm(p) { return !!PERM[p]; }

  function applyPerms() {
    const shell = document.getElementById('manager-shell');
    if (!shell) return;
    // Until the viewer's perms have loaded, don't gate anything — otherwise the
    // owner sees a flash of "all locked" on open, and a failed fetch fails OPEN
    // in the UI (the server still enforces every mutation regardless).
    if (!_permLoaded) return;

    // One-time capture-phase guard: swallow clicks on locked controls before
    // their own handlers can fire (belt-and-braces; server rejects them too).
    if (!_permGuard) {
      _permGuard = true;
      shell.addEventListener('click', function (e) {
        const lk = e.target.closest && e.target.closest('.perm-locked');
        if (lk) { e.preventDefault(); e.stopPropagation(); }
      }, true);
    }

    // 1. Nav tabs — hide any whose view-permission the viewer lacks.
    shell.querySelectorAll('.tool[data-perm]').forEach(function (t) {
      t.classList.toggle('perm-hidden', !hasPerm(t.dataset.perm));
    });
    // If the active tab just got hidden, jump to the first still-visible one.
    const active = shell.querySelector('.tool.active');
    if (active && active.classList.contains('perm-hidden')) {
      const first = shell.querySelector('.tool[data-tool]:not(.perm-hidden)');
      if (first) switchTool(first.dataset.tool);
    }

    // 2. Controls — lock any whose edit-permission the viewer lacks.
    shell.querySelectorAll('[data-req]').forEach(function (elx) {
      const need = elx.dataset.req, ok = hasPerm(need);
      const reqTip = t('mgr_perm_requires', PERM_DESC[need] ? t(PERM_DESC[need]) : need);
      elx.classList.toggle('perm-locked', !ok);
      if (!ok) {
        elx.setAttribute('data-tip', reqTip);
      } else {
        const t = elx.getAttribute('data-tip');
        if (t && t === reqTip) elx.removeAttribute('data-tip');
      }
    });

    // 3. Read-only banners — show where the viewer can view but not edit.
    shell.querySelectorAll('[data-show-unless]').forEach(function (b) {
      b.classList.toggle('hidden', hasPerm(b.dataset.showUnless));
    });

    ytInitTooltips();
  }

  // Fetch the viewer's perm map for the current store, then gate the UI.
  function refreshPerms() {
    return nuiPost('mgrGetPermMap', {})
      .then(function (r) { return r && r.json ? r.json() : {}; })
      .then(function (m) { PERM = m || {}; _permLoaded = true; applyPerms(); })
      .catch(function () { PERM = {}; /* leave _permLoaded false → UI fails open */ });
  }
  window.addEventListener('youtool-manager-open', refreshPerms);
  window.addEventListener('youtool-manager-open', stockWarnRefresh);
  // Dev "view-as" changed our effective role on the server → re-gate live.
  window.addEventListener('message', function (e) {
    if (e && e.data && e.data.action === 'youtoolPermsChanged') refreshPerms();
  });

  // initials avatar with a deterministic color from the seed (cid)
  function ytAvatar(name, seed) {
    const s = String(seed || name || '?');
    let h = 0; for (let i = 0; i < s.length; i++) h = (h * 31 + s.charCodeAt(i)) | 0;
    const hue = ((h % 360) + 360) % 360;
    const parts = String(name || '?').trim().split(/\s+/).filter(Boolean);
    const ini = ((parts[0] || '?')[0] + (parts.length > 1 ? parts[parts.length - 1][0] : '')).toUpperCase();
    return '<div class="yt-avatar" style="background:hsl(' + hue + ' 52% 42%)">' + sEsc(ini || '?') + '</div>';
  }

  // custom hover tooltip — native title doesn't render in this CEF
  let _tipReady = false;
  function ytInitTooltips() {
    if (_tipReady) return; _tipReady = true;
    const shell = document.getElementById('manager-shell') || document.body;
    const tip = document.createElement('div'); tip.className = 'yt-tip'; shell.appendChild(tip);
    let timer = null;
    const hide = function () { clearTimeout(timer); tip.classList.remove('show'); };
    shell.addEventListener('mouseover', function (e) {
      const el = e.target.closest && e.target.closest('[data-tip]'); if (!el) return;
      clearTimeout(timer);
      timer = setTimeout(function () {
        tip.textContent = el.getAttribute('data-tip');
        const r = el.getBoundingClientRect(), tw = tip.offsetWidth, th = tip.offsetHeight;
        const left = Math.max(8, Math.min(r.left + r.width / 2 - tw / 2, window.innerWidth - tw - 8));
        let top = r.top - th - 8; if (top < 8) top = r.bottom + 8;
        tip.style.left = left + 'px'; tip.style.top = top + 'px';
        tip.classList.add('show');
      }, 450);
    });
    shell.addEventListener('mouseout', function (e) { if (e.target.closest && e.target.closest('[data-tip]')) hide(); });
    shell.addEventListener('click', hide, true);
  }

  function renderStaff(d) {
    const rosterEl = document.getElementById('staff-roster');
    const rolesEl = document.getElementById('staff-roles');
    const note = document.getElementById('staff-note');
    if (!rosterEl) return;
    if (!d) {
      note.textContent = t('mgr_staff_no_perm');
      rosterEl.innerHTML = ''; rolesEl.innerHTML = ''; return;
    }
    const canEdit = !!d.canEdit;
    const roles = d.roles || {}, staff = d.staff || {}, owner = d.owner, PERMS = d.perms || [];
    const names = d.names || {};
    const nameFor = function (cid) { const n = names[cid]; return (n && String(n).trim()) ? n : cid; };
    // hierarchy: you may only manage roles/staff strictly BELOW your own rank
    const viewerRank = (typeof d.viewerRank === 'number') ? d.viewerRank : -Infinity;
    const rankOf = function (rid) { return (roles[rid] && typeof roles[rid].rank === 'number') ? roles[rid].rank : 0; };
    const roleIds = Object.keys(roles).sort(function (a, b) { return rankOf(b) - rankOf(a); });   // senior first
    const canManageRole = function (rid) { return canEdit && !roles[rid].locked && rankOf(rid) < viewerRank; };
    const canManageStaffer = function (cid) { return canEdit && rankOf(staff[cid]) < viewerRank; };
    const assignableIds = roleIds.filter(function (rid) { return !roles[rid].locked && rankOf(rid) < viewerRank; });
    const reorderIds = roleIds.filter(canManageRole);

    // ---- roster (staff cards) ----
    let rh = '';
    if (owner) {
      rh += '<div class="staff-card owner">' + ytAvatar(nameFor(owner), owner) +
        '<div class="staff-meta"><div class="staff-name">' + sEsc(nameFor(owner)) + '</div><div class="staff-id">' + sEsc(owner) + '</div></div>' +
        '<div class="staff-actions"><span class="role-badge owner"><i class="fas fa-crown"></i> ' + escapeHtml(t('mgr_staff_owner')) + '</span></div></div>';
    }
    Object.keys(staff).forEach(function (cid) {
      const rid = staff[cid], role = roles[rid];
      let acts;
      if (canManageStaffer(cid)) {
        let opts = '';
        assignableIds.forEach(function (k) { opts += '<option value="' + sEsc(k) + '"' + (k === rid ? ' selected' : '') + '>' + sEsc(roles[k].name) + '</option>'; });
        acts = '<select class="staff-role-sel" data-cid="' + sEsc(cid) + '">' + opts + '</select>' +
               '<button class="staff-remove" data-cid="' + sEsc(cid) + '" data-tip="' + escapeHtml(t('mgr_staff_remove')) + '"><i class="fas fa-user-minus"></i></button>';
      } else {
        acts = '<span class="role-badge">' + sEsc(role ? role.name : rid) + '</span>';
      }
      rh += '<div class="staff-card">' + ytAvatar(nameFor(cid), cid) +
        '<div class="staff-meta"><div class="staff-name">' + sEsc(nameFor(cid)) + '</div><div class="staff-id">' + sEsc(cid) + '</div></div>' +
        '<div class="staff-actions">' + acts + '</div></div>';
    });
    if (!owner && !Object.keys(staff).length) {
      rh = '<div class="staff-empty"><i class="fas fa-user-slash" style="font-size:22px;display:block;margin-bottom:8px;opacity:.55"></i>' + escapeHtml(t('mgr_staff_no_owner')) + '<br><code>/youtool_setowner &lt;playerId&gt; &lt;storeId&gt;</code></div>';
    }
    rosterEl.innerHTML = rh;

    // ---- positions (collapsible role cards) ----
    let lh = '';
    roleIds.forEach(function (rid) {
      const role = roles[rid], locked = !!role.locked;
      const editable = canManageRole(rid), ro = !editable;
      const permCount = PERMS.reduce(function (n, p) { return n + ((locked || (role.perms && role.perms[p])) ? 1 : 0); }, 0);
      const open = expandedRoles.has(rid);
      let head = '<div class="role-head" data-rid="' + sEsc(rid) + '"><i class="fas fa-chevron-right role-caret"></i>';
      head += '<input class="role-name" data-rid="' + sEsc(rid) + '" value="' + sEsc(role.name) + '"' + (ro ? ' disabled' : '') + '>';
      head += '<span class="perm-count">' + escapeHtml(permCount === 1 ? t('mgr_staff_ability_one', permCount) : t('mgr_staff_ability_many', permCount)) + '</span><div class="role-actions">';
      if (editable) {
        const i = reorderIds.indexOf(rid);
        head += '<button class="role-move" data-rid="' + sEsc(rid) + '" data-dir="up" data-tip="' + escapeHtml(t('mgr_staff_move_up')) + '"' + (i <= 0 ? ' disabled' : '') + '><i class="fas fa-chevron-up"></i></button>';
        head += '<button class="role-move" data-rid="' + sEsc(rid) + '" data-dir="down" data-tip="' + escapeHtml(t('mgr_staff_move_down')) + '"' + (i >= reorderIds.length - 1 ? ' disabled' : '') + '><i class="fas fa-chevron-down"></i></button>';
        head += '<button class="role-del" data-rid="' + sEsc(rid) + '" data-tip="' + escapeHtml(t('mgr_staff_delete_role')) + '"><i class="fas fa-trash"></i></button>';
      } else {
        head += '<span class="role-lock" data-tip="' + escapeHtml(locked ? t('mgr_staff_owner_locked') : t('mgr_staff_rank_locked')) + '"><i class="fas fa-lock"></i></span>';
      }
      head += '</div></div>';
      let perms = '<div class="role-perms-wrap"><div class="role-perms-inner"><div class="role-perms">';
      PERMS.forEach(function (p) {
        const on = locked || !!(role.perms && role.perms[p]);
        perms += '<label class="perm-chk' + (on ? ' on' : '') + (ro ? ' ro' : '') + '" data-tip="' + sEsc(PERM_DESC[p] ? t(PERM_DESC[p]) : p) + '"><input type="checkbox" data-rid="' + sEsc(rid) + '" data-perm="' + sEsc(p) + '"' + (on ? ' checked' : '') + (ro ? ' disabled' : '') + '><span>' + sEsc(p) + '</span></label>';
      });
      perms += '</div></div></div>';
      lh += '<div class="role-card' + (open ? ' expanded' : '') + '" data-rid="' + sEsc(rid) + '">' + head + perms + '</div>';
    });
    rolesEl.innerHTML = lh;
    note.textContent = canEdit ? '' : t('mgr_staff_read_only');
    ytInitTooltips();

    // expand/collapse a role card (ignore clicks on the name input / action buttons)
    rolesEl.querySelectorAll('.role-head').forEach(function (h) {
      h.onclick = function (e) {
        if (e.target.closest('input, button, select')) return;
        const rid = h.dataset.rid, card = h.closest('.role-card');
        if (expandedRoles.has(rid)) { expandedRoles.delete(rid); card.classList.remove('expanded'); }
        else { expandedRoles.add(rid); card.classList.add('expanded'); }
      };
    });

    if (!canEdit) return;
    rosterEl.querySelectorAll('.staff-remove').forEach(function (b) {
      b.onclick = function () { nuiPost('mgrRoleFire', { cid: b.dataset.cid }); setTimeout(staffInit, 300); };
    });
    rosterEl.querySelectorAll('.staff-role-sel').forEach(function (s) {
      s.onchange = function () { nuiPost('mgrRoleAssign', { cid: s.dataset.cid, roleId: s.value }); };
    });
    rolesEl.querySelectorAll('.role-del').forEach(function (b) {
      b.onclick = function (e) { e.stopPropagation(); nuiPost('mgrRoleDelete', { roleId: b.dataset.rid }); setTimeout(staffInit, 300); };
    });
    rolesEl.querySelectorAll('.role-move').forEach(function (b) {
      b.onclick = function (e) { e.stopPropagation(); nuiPost('mgrRoleReorder', { roleId: b.dataset.rid, dir: b.dataset.dir }); setTimeout(staffInit, 300); };
    });
    rolesEl.querySelectorAll('.role-name').forEach(function (inp) {
      inp.onclick = function (e) { e.stopPropagation(); };
      inp.onchange = function () { nuiPost('mgrRoleUpdate', { roleId: inp.dataset.rid, name: inp.value }); };
    });
    rolesEl.querySelectorAll('.perm-chk input').forEach(function (chk) {
      chk.onchange = function () {
        const rid = chk.dataset.rid, perms = {};
        rolesEl.querySelectorAll('.perm-chk input[data-rid="' + rid + '"]').forEach(function (c) { if (c.checked) perms[c.dataset.perm] = true; });
        nuiPost('mgrRoleUpdate', { roleId: rid, perms: perms });
        chk.closest('.perm-chk').classList.toggle('on', chk.checked);
        const card = chk.closest('.role-card'), cnt = card.querySelectorAll('.perm-chk input:checked').length, pc = card.querySelector('.perm-count');
        if (pc) pc.textContent = cnt === 1 ? t('mgr_staff_ability_one', cnt) : t('mgr_staff_ability_many', cnt);
      };
    });
  }

  function staffInit() {
    nuiPost('mgrGetRoles', {}).then(function (r) { return r && r.json ? r.json() : null; }).then(renderStaff).catch(function () { renderStaff(null); });
    const hb = document.getElementById('staff-hire-btn');
    if (hb) hb.onclick = openHireNearby;
    const nb = document.getElementById('role-add-btn');
    if (nb) nb.onclick = function () {
      ytPrompt(t('mgr_staff_new_role')).then(function (n) {
        if (n) { nuiPost('mgrRoleCreate', { name: n, perms: {} }); setTimeout(staffInit, 400); }
      });
    };
  }

  // ---- hire flow: scan players within 10 m, pick one, hire ----
  function openHireNearby() {
    const modal = document.getElementById('hire-modal');
    if (!modal) return;
    modal.classList.remove('hidden');
    const close = document.getElementById('hire-close'); if (close) close.onclick = function () { modal.classList.add('hidden'); };
    const rescan = document.getElementById('hire-rescan'); if (rescan) rescan.onclick = scanHireNearby;
    const byId = document.getElementById('hire-by-id');
    if (byId) byId.onclick = function () {
      modal.classList.add('hidden');
      ytPrompt(t('mgr_hire_by_cid'), { placeholder: t('mgr_hire_cid_ph') }).then(function (cid) { if (cid) hireCid(cid); });
    };
    scanHireNearby();
  }
  function scanHireNearby() {
    const list = document.getElementById('hire-list'); if (!list) return;
    list.innerHTML = '<div class="hire-scan"><span class="spin"></span><div>' + escapeHtml(t('mgr_hire_scanning')) + '</div></div>';
    Promise.all([
      nuiPost('mgrGetRoles', {}).then(function (r) { return r && r.json(); }).catch(function () { return null; }),
      nuiPost('mgrScanNearby', {}).then(function (r) { return r && r.json(); }).catch(function () { return null; })
    ]).then(function (res) {
      const d = res[0] || {}, near = res[1] || [];
      const roles = d.roles || {};
      const vr = (typeof d.viewerRank === 'number') ? d.viewerRank : -Infinity;
      const rk = function (k) { return (roles[k] && typeof roles[k].rank === 'number') ? roles[k].rank : 0; };
      const assign = Object.keys(roles).filter(function (k) { return !roles[k].locked && rk(k) < vr; }).sort(function (a, b) { return rk(a) - rk(b); });
      if (!assign.length) { list.innerHTML = '<div class="hire-empty"><i class="fas fa-lock"></i>' + escapeHtml(t('mgr_hire_no_role')) + '</div>'; return; }
      if (!near.length) { list.innerHTML = '<div class="hire-empty"><i class="fas fa-street-view"></i>' + escapeHtml(t('mgr_hire_none_near')) + '<br>' + escapeHtml(t('mgr_hire_walk_up')) + '</div>'; return; }
      let h = '';
      near.forEach(function (p) {
        let opts = '';
        assign.forEach(function (k) { opts += '<option value="' + sEsc(k) + '">' + sEsc(roles[k].name) + '</option>'; });
        h += '<div class="hire-row">' + ytAvatar(p.name, p.cid) +
          '<div class="hire-meta"><div class="hire-name">' + sEsc(p.name || p.cid) + '</div><div class="hire-dist"><i class="fas fa-location-dot"></i> ' + escapeHtml(p.dist != null ? t('mgr_hire_dist', p.dist) : t('mgr_hire_nearby')) + '</div></div>' +
          '<select class="hire-role" data-cid="' + sEsc(p.cid) + '">' + opts + '</select>' +
          '<button class="hire-do" data-cid="' + sEsc(p.cid) + '"><i class="fas fa-user-plus"></i> ' + escapeHtml(t('mgr_hire_btn')) + '</button></div>';
      });
      list.innerHTML = h;
      list.querySelectorAll('.hire-do').forEach(function (b) {
        b.onclick = function () {
          const cid = b.dataset.cid, sel = list.querySelector('.hire-role[data-cid="' + cid + '"]');
          hireCid(cid, sel ? sel.value : null);
          const modal = document.getElementById('hire-modal'); if (modal) modal.classList.add('hidden');
        };
      });
    });
  }
  function hireCid(cid, roleId) {
    if (roleId) { nuiPost('mgrRoleHire', { cid: cid, roleId: roleId }); setTimeout(staffInit, 350); return; }
    nuiPost('mgrGetRoles', {}).then(function (r) { return r && r.json(); }).then(function (d) {
      if (!d || !d.roles) return;
      const vr = (typeof d.viewerRank === 'number') ? d.viewerRank : -Infinity;
      const rk = function (k) { return (d.roles[k] && typeof d.roles[k].rank === 'number') ? d.roles[k].rank : 0; };
      const pick = Object.keys(d.roles).filter(function (k) { return !d.roles[k].locked && rk(k) < vr; }).sort(function (a, b) { return rk(a) - rk(b); })[0];
      if (pick) { nuiPost('mgrRoleHire', { cid: cid, roleId: pick }); setTimeout(staffInit, 350); }
    });
  }
  window.ytStaffRefresh = staffInit;

  // Re-sync the manager Catalog tool when prices re-bake (scale / markup / override),
  // so its list never shows stale prices. Updates base always; re-renders if open.
  window.ytCatalogRefresh = function () {
    if (window.CATALOG_DATA) CATALOG.base = window.CATALOG_DATA;
    if (CATALOG.initialized && state.activeTool === 'catalog') {
      catRenderList();
      catRenderEdit();
      catRefreshCounts();
    }
  };

  function bindLayers() {
    document.querySelectorAll('.layer-toggle input').forEach(input => {
      input.addEventListener('change', () => {
        const layer = input.dataset.layer;
        const wrapper = input.closest('.layer-toggle');
        wrapper.classList.toggle('on', input.checked);
        if (layer === 'zones') {
          el.overlays.style.opacity = input.checked ? '1' : '0';
          el.overlays.style.pointerEvents = input.checked ? '' : 'none';
        }
      });
    });
  }

  // ============================================================
  // CATALOG TOOL
  // ============================================================

  const CATALOG = {
    base: window.CATALOG_DATA || { items: [] },
    overrides: {},   // { id: { field: value } }
    additions: [],   // [{...new item}]
    hidden: {},      // { id: true }
    selectedId: null,
    searchTerm: '',
    filterCat: '',
    filterVis: 'all',
    filterMod: 'all',
    sortBy: 'name',
    recentEdits: [],
    initialized: false,
  };

  const OVR_KEY = 'youtool_manager_catalog_overrides';
  const ADD_KEY = 'youtool_manager_catalog_additions';
  const HID_KEY = 'youtool_manager_catalog_hidden';
  const BATCH_SIZE = 80;
  let catVisibleCount = BATCH_SIZE;

  function catLoad() {
    try {
      CATALOG.additions = JSON.parse(localStorage.getItem(ADD_KEY) || '[]');
      CATALOG.hidden    = JSON.parse(localStorage.getItem(HID_KEY) || '{}');
    } catch (_) { /* ignore */ }

    // Seed from server overrides file, then layer localStorage edits on top.
    fetch('data/catalog_overrides.json').then(r => r.ok ? r.json() : null).then(data => {
      const serverOvr = {};
      if (data && data.prices) {
        const modelToId = {};
        for (const it of CATALOG.base.items) modelToId[it.model] = it.id;
        for (const [model, price] of Object.entries(data.prices)) {
          const id = modelToId[model] || model;
          serverOvr[id] = { price: price };
        }
      }
      let localOvr = {};
      try { localOvr = JSON.parse(localStorage.getItem(OVR_KEY) || '{}'); } catch (_) {}
      CATALOG.overrides = Object.assign(serverOvr, localOvr);
      catRenderList();
      catRenderEdit();
    }).catch(() => {
      try { CATALOG.overrides = JSON.parse(localStorage.getItem(OVR_KEY) || '{}'); } catch (_) {}
    });
  }
  function catSave() {
    try {
      localStorage.setItem(OVR_KEY, JSON.stringify(CATALOG.overrides));
      localStorage.setItem(ADD_KEY, JSON.stringify(CATALOG.additions));
      localStorage.setItem(HID_KEY, JSON.stringify(CATALOG.hidden));
    } catch (_) {}
  }

  function catEffective(baseItem) {
    const ov = CATALOG.overrides[baseItem.id] || {};
    const merged = Object.assign({}, baseItem, ov);
    merged._isModified = Object.keys(ov).length > 0;
    merged._isAdded = false;
    merged._visible = !baseItem.delisted;   // server-authoritative global delist
    return merged;
  }

  function catGetItem(id) {
    const a = CATALOG.additions.find(x => x.id === id);
    if (a) return Object.assign({}, a, { _isModified: false, _isAdded: true, _visible: !CATALOG.hidden[id] });
    const b = CATALOG.base.items.find(x => x.id === id);
    return b ? catEffective(b) : null;
  }

  function catAllItems() {
    const base = CATALOG.base.items.map(catEffective);
    const adds = CATALOG.additions.map(a => Object.assign({}, a, { _isModified: false, _isAdded: true, _visible: !CATALOG.hidden[a.id] }));
    return base.concat(adds);
  }

  function catFilteredSorted() {
    const all = catAllItems();
    const term = CATALOG.searchTerm.toLowerCase().trim();
    const filt = all.filter(it => {
      if (term) {
        const haystack = [it.name, it.id, it.model, it.category, it.subcategory].filter(Boolean).join(' ').toLowerCase();
        if (!haystack.includes(term)) return false;
      }
      if (CATALOG.filterCat && it.category !== CATALOG.filterCat) return false;
      if (CATALOG.filterVis === 'visible' && !it._visible) return false;
      if (CATALOG.filterVis === 'hidden' && it._visible) return false;
      if (CATALOG.filterMod === 'modified' && !it._isModified) return false;
      if (CATALOG.filterMod === 'added' && !it._isAdded) return false;
      if (CATALOG.filterMod === 'default' && (it._isModified || it._isAdded)) return false;
      return true;
    });
    const cmp = {
      'name':       (a, b) => (a.name || '').localeCompare(b.name || ''),
      'price-asc':  (a, b) => (a.price || 0) - (b.price || 0),
      'price-desc': (a, b) => (b.price || 0) - (a.price || 0),
      'category':   (a, b) => (a.category || '').localeCompare(b.category || '') || (a.name || '').localeCompare(b.name || ''),
      'recent':     (a, b) => {
        const ai = CATALOG.recentEdits.indexOf(a.id);
        const bi = CATALOG.recentEdits.indexOf(b.id);
        if (ai === -1 && bi === -1) return 0;
        if (ai === -1) return 1;
        if (bi === -1) return -1;
        return ai - bi;
      },
    }[CATALOG.sortBy] || cmp.name;
    filt.sort(cmp);
    return filt;
  }

  function escapeHtml(s) {
    if (s == null) return '';
    return String(s).replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
  }

  // t() for innerHTML when an argument is an HTML snippet ('<b>' + escapeHtml(x) + '</b>'):
  // the translated text is escaped, then each %s is filled with the (already safe) snippet.
  function tHtml(key) {
    const args = Array.prototype.slice.call(arguments, 1);
    const marks = args.map((_, i) => '\u0001' + i + '\u0002');
    let s = escapeHtml(t.apply(null, [key].concat(marks)));
    marks.forEach((m, i) => { s = s.split(m).join(String(args[i])); });
    return s;
  }

  // ============================================================
  // SALES TOOL — per-store sales history (server gates on sales.view)
  // ============================================================
  let SALES = [];

  function salesInit() {
    const btn = document.getElementById('sales-refresh-btn');
    if (btn) btn.onclick = salesFetch;
    salesFetch();
  }

  function salesFetch() {
    return nuiPost('mgrGetSales', {})
      .then(function (r) { return r && r.json ? r.json() : null; })
      .then(function (res) { SALES = (res && res.rows) || []; renderSales(); })
      .catch(function () { SALES = []; renderSales(); });
  }

  // Server sends os.time() (Unix seconds); JS wants milliseconds.
  function saleDate(row) { return new Date((Number(row && row.t) || 0) * 1000); }

  function isToday(d) {
    const n = new Date();
    return d.getFullYear() === n.getFullYear() && d.getMonth() === n.getMonth() && d.getDate() === n.getDate();
  }

  function renderSales() {
    const list = document.getElementById('sales-list');
    const sum = document.getElementById('sales-summary');
    const meta = document.getElementById('meta-sales-count');
    if (meta) meta.textContent = SALES.length ? String(SALES.length) : '—';
    if (!list || !sum) return;

    let tCount = 0, tGross = 0, tVault = 0, aGross = 0, aVault = 0;
    SALES.forEach(function (r) {
      aGross += Number(r.gross) || 0;
      aVault += Number(r.vault) || 0;
      if (isToday(saleDate(r))) { tCount++; tGross += Number(r.gross) || 0; tVault += Number(r.vault) || 0; }
    });

    sum.innerHTML =
      salesStat(t('mgr_sales_today'), tCount === 1 ? t('mgr_sales_one', tCount) : t('mgr_sales_many', tCount), fmtPrice(tGross) + ' · ' + t('mgr_sales_to_vault', fmtPrice(tVault))) +
      salesStat(t('mgr_sales_on_record'), SALES.length === 1 ? t('mgr_sales_one', SALES.length) : t('mgr_sales_many', SALES.length), t('mgr_sales_last_kept', SALES.length)) +
      salesStat(t('mgr_sales_revenue'), fmtPrice(aGross), t('mgr_sales_revenue_sub')) +
      salesStat(t('mgr_sales_profit'), fmtPrice(aVault), t('mgr_sales_profit_sub'));

    if (!SALES.length) {
      list.innerHTML = '<div class="sales-empty"><i class="fas fa-receipt"></i>' +
        '<p>' + escapeHtml(t('mgr_sales_empty')) + '</p><span>' + escapeHtml(t('mgr_sales_empty_sub')) + '</span></div>';
      return;
    }

    list.innerHTML = SALES.map(function (r, i) {
      const d = saleDate(r);
      const partial = (Number(r.delivered) || 0) < (Number(r.units) || 0);
      const who = r.buyerName || r.buyer || t('mgr_sales_unknown');
      return '' +
        '<div class="sale-row" data-i="' + i + '">' +
          '<button type="button" class="sale-head">' +
            '<span class="sale-when"><b>' + escapeHtml(timeHM(d)) + '</b><em>' + escapeHtml(dateMD(d)) + '</em></span>' +
            '<span class="sale-buyer"><i class="fas fa-user"></i>' + escapeHtml(who) + '</span>' +
            '<span class="sale-units">' + escapeHtml(Number(r.delivered) === 1 ? t('mgr_items_one', Number(r.delivered) || 0) : t('mgr_items_many', Number(r.delivered) || 0)) +
              (partial ? '<em class="sale-partial" title="' + escapeHtml(t('mgr_sale_partial_tip')) + '">' +
                (Number(r.delivered) || 0) + '/' + (Number(r.units) || 0) + '</em>' : '') +
            '</span>' +
            '<span class="sale-gross">' + escapeHtml(fmtPrice(r.gross)) + '</span>' +
            '<span class="sale-vault' + ((Number(r.vault) || 0) < 0 ? ' neg' : '') + '" title="' + escapeHtml(t('mgr_sale_vault_tip')) + '">' + escapeHtml(fmtSigned(r.vault)) + '</span>' +
            '<i class="fas fa-chevron-down sale-caret"></i>' +
          '</button>' +
          '<div class="sale-lines hidden">' + saleLines(r) + '</div>' +
        '</div>';
    }).join('');
  }

  // +$12 / −$40: below-cost sales take money out of the vault.
  function fmtSigned(v) { v = Number(v) || 0; return (v < 0 ? '\u2212' : '+') + fmtPrice(Math.abs(v)); }

  // ============================================================
  // VAULT TOOL — balance, withdraw / deposit, recent activity. The server checks
  // vault.view / vault.withdraw / vault.deposit on every call; this only shows.
  // ============================================================
  let VAULT = { balance: 0, ledger: [], names: {} };
  const VAULT_TYPES = {
    sale: 'mgr_vault_type_sale', withdraw: 'mgr_vault_type_withdraw', deposit: 'mgr_vault_type_deposit',
    freight: 'mgr_vault_type_freight', 'freight-refund': 'mgr_vault_type_freight_refund',
    discount: 'mgr_vault_type_discount', 'discount-return': 'mgr_vault_type_discount_return',
  };

  function vaultInit() {
    const r = document.getElementById('vault-refresh-btn');
    if (r) r.onclick = vaultFetch;
    const w = document.getElementById('vault-withdraw-btn');
    if (w) w.onclick = function () { vaultMove('mgrVaultWithdraw', 'vault-withdraw-amount'); };
    const d = document.getElementById('vault-deposit-btn');
    if (d) d.onclick = function () { vaultMove('mgrVaultDeposit', 'vault-deposit-amount'); };
    vaultFetch();
  }

  function vaultFetch() {
    return nuiPost('mgrGetVault', {})
      .then(function (r) { return r && r.json ? r.json() : null; })
      .then(function (res) { VAULT = res || { balance: 0, ledger: [] }; renderVault(); })
      .catch(function () { renderVault(); });
  }

  // vaultChanged from the server (app.js): refresh while the tab is open.
  window.ytVaultRefresh = function () {
    const panel = document.querySelector('[data-panel="vault"]');
    if (panel && !panel.classList.contains('hidden')) vaultFetch();
  };

  function vaultMove(callback, inputId) {
    const input = document.getElementById(inputId);
    const amount = Math.floor(Number(input && input.value) || 0);
    if (amount < 1) { if (input) input.focus(); return; }
    input.value = '';
    nuiPost(callback, { amount: amount });   // the server answers with a notice + vaultChanged
  }

  function renderVault() {
    const balance = Number(VAULT.balance) || 0;
    const bal = document.getElementById('vault-balance');
    const meta = document.getElementById('meta-vault-balance');
    if (bal) bal.textContent = fmtPrice(balance);
    if (meta) meta.textContent = fmtPrice(balance);
    const wBox = document.getElementById('vault-withdraw-box');
    const dBox = document.getElementById('vault-deposit-box');
    if (wBox) wBox.classList.toggle('hidden', !VAULT.canWithdraw);
    if (dBox) dBox.classList.toggle('hidden', !VAULT.canDeposit);

    const list = document.getElementById('vault-list');
    if (!list) return;
    const rows = VAULT.ledger || [];
    if (!rows.length) {
      list.innerHTML = '<div class="sales-empty"><i class="fas fa-vault"></i><p>' + escapeHtml(t('mgr_vault_empty')) + '</p></div>';
      return;
    }
    const names = VAULT.names || {};
    list.innerHTML = rows.map(function (e) {
      const d = new Date((Number(e.t) || 0) * 1000);
      const amt = Number(e.amount) || 0;
      const type = VAULT_TYPES[e.type] ? t(VAULT_TYPES[e.type]) : String(e.type || '');
      const who = names[e.by] || e.by || '';
      return '<div class="vault-row">' +
        '<span class="sale-when"><b>' + escapeHtml(timeHM(d)) + '</b><em>' + escapeHtml(dateMD(d)) + '</em></span>' +
        '<span class="vault-type">' + escapeHtml(type) + '</span>' +
        '<span class="vault-who">' + escapeHtml(who) + '</span>' +
        '<span class="vault-amt ' + (amt < 0 ? 'neg' : 'pos') + '">' + escapeHtml(fmtSigned(amt)) + '</span>' +
      '</div>';
    }).join('');
  }

  function salesStat(label, value, sub) {
    return '<div class="sales-stat"><span class="sales-stat-label">' + escapeHtml(label) + '</span>' +
      '<span class="sales-stat-value">' + escapeHtml(value) + '</span>' +
      '<span class="sales-stat-sub">' + escapeHtml(sub) + '</span></div>';
  }

  function timeHM(d) {
    return String(d.getHours()).padStart(2, '0') + ':' + String(d.getMinutes()).padStart(2, '0');
  }
  function dateMD(d) {
    return d.toLocaleDateString('en-US', { month: 'short', day: 'numeric' });
  }

  function saleLines(r) {
    const items = (r && r.items) || [];
    let html = '<table class="sale-table"><tbody>';
    items.forEach(function (it) {
      html += '<tr>' +
        '<td class="sl-qty">' + (Number(it.qty) || 0) + '&times;</td>' +
        '<td class="sl-name">' + escapeHtml(it.name || it.model || '') + '</td>' +
        '<td class="sl-each">' + escapeHtml(fmtPrice(it.price)) + '</td>' +
        '<td class="sl-line">' + escapeHtml(fmtPrice((Number(it.price) || 0) * (Number(it.qty) || 0))) + '</td>' +
        '</tr>';
    });
    if (r && r.extra) {
      html += '<tr class="sl-more"><td></td><td colspan="3">' + escapeHtml(t('mgr_sale_more_items', Number(r.extra) || 0)) + '</td></tr>';
    }
    html += '</tbody></table>';
    html += '<div class="sale-breakdown">' +
      '<span>' + escapeHtml(t('mgr_sale_corp_cost')) + ' <b>' + escapeHtml(fmtPrice(r.corpBase)) + '</b></span>' +
      '<span>' + escapeHtml(t('mgr_sale_store_margin')) + ' <b>' + escapeHtml(fmtSigned(r.vault)) + '</b></span>' +
      ((Number(r.refund) || 0) > 0 ? '<span class="sb-refund">' + escapeHtml(t('mgr_sale_refunded')) + ' <b>' + escapeHtml(fmtPrice(r.refund)) + '</b></span>' : '') +
      '</div>';
    return html;
  }

  // Expand/collapse a sale (delegated — rows are re-rendered on every refresh).
  document.addEventListener('click', function (e) {
    const head = e.target && e.target.closest && e.target.closest('.sale-head');
    if (!head) return;
    const row = head.closest('.sale-row');
    if (!row) return;
    const lines = row.querySelector('.sale-lines');
    if (!lines) return;
    lines.classList.toggle('hidden');
    row.classList.toggle('open');
  });

  // ----- Currency state (display-only; values stay numeric) -----
  const CURR = { symbol: '$', pos: 'before' };
  const CURR_KEY = 'youtool_manager_currency';

  function loadCurrency() {
    try {
      const saved = JSON.parse(localStorage.getItem(CURR_KEY));
      if (saved && typeof saved.symbol === 'string') {
        CURR.symbol = saved.symbol.slice(0, 6) || '$';
        CURR.pos = saved.pos === 'after' ? 'after' : 'before';
      }
    } catch (_) {}
  }
  function saveCurrency() {
    try { localStorage.setItem(CURR_KEY, JSON.stringify(CURR)); } catch (_) {}
  }

  function fmtPrice(p) {
    const num = new Intl.NumberFormat('en-US').format(Number(p) || 0);
    return CURR.pos === 'after' ? `${num} ${CURR.symbol}` : `${CURR.symbol}${num}`;
  }
  function priceInputPrefix() { return CURR.pos === 'after' ? '' : CURR.symbol; }
  function priceInputSuffix() { return CURR.pos === 'after' ? CURR.symbol : ''; }

  function catRenderList() {
    const list = document.getElementById('catalog-list');
    if (!list) return;
    const all = catFilteredSorted();
    const hasMore = all.length > catVisibleCount;
    let items = hasMore ? all.slice(0, catVisibleCount) : all;
    if (CATALOG.selectedId && !items.some(it => it.id === CATALOG.selectedId)) {
      const sel = catGetItem(CATALOG.selectedId);
      if (sel) items = [sel].concat(items);
    }

    const frag = document.createDocumentFragment();
    for (const it of items) {
      const row = document.createElement('div');
      row.className = 'cat-row';
      if (it._isAdded) row.classList.add('added');
      else if (it._isModified) row.classList.add('modified');
      if (!it._visible) row.classList.add('hidden-item');
      if (it.id === CATALOG.selectedId) row.classList.add('selected');
      row.dataset.id = it.id;

      const baseItem = CATALOG.base.items.find(b => b.id === it.id);
      const priceMod = baseItem && Number(baseItem.price) !== Number(it.price);

      row.innerHTML = `
        <div class="cat-row-img">
          ${it.image
            ? `<img loading="lazy" src="../${escapeHtml(it.image)}" onerror="this.replaceWith(Object.assign(document.createElement('i'),{className:'fas fa-image'}))">`
            : `<i class="fas fa-image"></i>`}
        </div>
        <div class="cat-row-main">
          <div class="cat-row-name">${escapeHtml(it.name || t('mgr_unnamed'))}</div>
          <div class="cat-row-id">${escapeHtml(it.id)}</div>
        </div>
        <div class="cat-row-cat">
          <div class="cat-row-cat-main">${escapeHtml(it.category || '—')}</div>
          <div>${escapeHtml(it.subcategory || '')}</div>
        </div>
        <div class="cat-row-price ${priceMod ? 'modified' : ''}">${escapeHtml(fmtPrice(it.price))}</div>
        <div class="cat-row-vis">
          <span class="vis-pill ${it._visible ? 'on' : 'off'}" data-req="delist.edit" data-toggle-vis="${escapeHtml(it.id)}">
            <i class="fas fa-${it._visible ? 'eye' : 'eye-slash'}"></i>
            ${escapeHtml(it._visible ? t('mgr_visible') : t('mgr_delisted'))}
          </span>
        </div>
        <div class="cat-row-act"><span class="row-mod-dot"></span></div>
      `;

      row.addEventListener('click', (e) => {
        if (e.target.closest('[data-toggle-vis]')) return;
        catSelect(it.id);
      });
      frag.appendChild(row);
    }

    list.innerHTML = '';
    list.appendChild(frag);

    if (hasMore) {
      const remaining = all.length - catVisibleCount;
      const more = document.createElement('button');
      more.className = 'cat-load-more';
      more.innerHTML = `<i class="fas fa-chevron-down"></i> ${escapeHtml(t('mgr_cat_load_more', remaining))}`;
      more.addEventListener('click', () => {
        catVisibleCount += BATCH_SIZE;
        catRenderList();
      });
      list.appendChild(more);
    }

    list.querySelectorAll('[data-toggle-vis]').forEach(pill => {
      pill.addEventListener('click', (e) => {
        e.stopPropagation();
        catToggleVis(pill.dataset.toggleVis);
      });
    });
    catRefreshCounts();
  }

  function catSelect(id) {
    CATALOG.selectedId = id;
    document.querySelectorAll('.cat-row').forEach(r => r.classList.toggle('selected', r.dataset.id === id));
    catRenderEdit();
  }

  function catRenderEdit() {
    const wrap = document.getElementById('catalog-edit');
    if (!wrap) return;
    if (!CATALOG.selectedId) {
      wrap.innerHTML = `
        <div class="cat-edit-empty">
          <i class="fas fa-file-pen"></i>
          <span>${escapeHtml(t('mgr_cat_select_product'))}<br>${escapeHtml(t('mgr_cat_click_row'))}</span>
        </div>`;
      return;
    }
    const item = catGetItem(CATALOG.selectedId);
    if (!item) { CATALOG.selectedId = null; catRenderEdit(); return; }

    const baseItem = CATALOG.base.items.find(b => b.id === item.id);
    const isAdded = item._isAdded;
    const isMod   = item._isModified;
    const isHid   = !item._visible;

    // Per-item markup (replaces the category markup for this item). Inherits the
    // category (or global) value until an item-specific value is set.
    const _mk = window.YT_MARKUP || { global: 0, categories: {}, items: {} };
    const _allowNeg = !!window.YT_ALLOW_NEGATIVE;
    const _capPct = (window.YT_MARKUP_MAX && window.YT_MARKUP_MAX > 0) ? window.YT_MARKUP_MAX : 10000;
    const itemHasMarkup = Object.prototype.hasOwnProperty.call(_mk.items || {}, item.id);
    const catMarkup = (_mk.categories && _mk.categories[item.category] != null)
      ? _mk.categories[item.category] : (_mk.global || 0);
    const effMarkup = itemHasMarkup ? _mk.items[item.id] : catMarkup;

    const fieldChanged = (k) => !isAdded && baseItem && (baseItem[k] || '') !== (item[k] || '');

    const allCats = Array.from(new Set([
      ...CATALOG.base.items.map(b => b.category).filter(Boolean),
      ...CATALOG.additions.map(a => a.category).filter(Boolean),
    ])).sort();
    const allSubs = Array.from(new Set([
      ...CATALOG.base.items.filter(b => b.category === item.category).map(b => b.subcategory).filter(Boolean),
      ...CATALOG.additions.filter(a => a.category === item.category).map(a => a.subcategory).filter(Boolean),
    ])).sort();

    wrap.innerHTML = `
      <div class="cat-edit-head">
        <div class="cat-edit-thumb">
          ${item.image
            ? `<img src="../${escapeHtml(item.image)}" onerror="this.replaceWith(Object.assign(document.createElement('i'),{className:'fas fa-image'}))">`
            : `<i class="fas fa-image"></i>`}
        </div>
        <div class="cat-edit-head-info">
          <div class="cat-edit-head-name">${escapeHtml(item.name || t('mgr_unnamed'))}</div>
          <div class="cat-edit-head-id">${escapeHtml(item.id)}</div>
          <div class="cat-edit-head-tags">
            ${isAdded ? '<span class="cat-tag added">' + escapeHtml(t('mgr_added')) + '</span>' : ''}
            ${isMod   ? '<span class="cat-tag modified">' + escapeHtml(t('mgr_modified')) + '</span>' : ''}
            ${isHid   ? '<span class="cat-tag hidden">' + escapeHtml(t('mgr_delisted')) + '</span>' : ''}
          </div>
        </div>
      </div>

      <div class="cat-form-row ${fieldChanged('name') ? 'modified' : ''}">
        <span class="cat-form-label">${escapeHtml(t('mgr_cat_name'))}</span>
        <input type="text" data-field="name" value="${escapeHtml(item.name || '')}">
      </div>

      <div class="cat-form-row">
        <span class="cat-form-label">${escapeHtml(t('mgr_cat_model_key'))}</span>
        <input type="text" data-field="model" value="${escapeHtml(item.model || '')}" ${isAdded ? '' : 'readonly title="' + escapeHtml(t('mgr_cat_model_fixed')) + '"'}>
      </div>

      <div class="cat-form-row ${fieldChanged('category') ? 'modified' : ''}">
        <span class="cat-form-label">${escapeHtml(t('mgr_cat_category'))}</span>
        <select data-field="category">
          <option value="">${escapeHtml(t('mgr_cat_none'))}</option>
          ${allCats.map(c => `<option value="${escapeHtml(c)}" ${item.category === c ? 'selected' : ''}>${escapeHtml(c)}</option>`).join('')}
        </select>
      </div>

      <div class="cat-form-row ${fieldChanged('subcategory') ? 'modified' : ''}">
        <span class="cat-form-label">${escapeHtml(t('mgr_cat_subcategory'))}</span>
        <input type="text" data-field="subcategory" value="${escapeHtml(item.subcategory || '')}" list="cat-subcat-list">
        <datalist id="cat-subcat-list">
          ${allSubs.map(s => `<option value="${escapeHtml(s)}">`).join('')}
        </datalist>
      </div>

      ${isAdded ? `
      <div class="cat-form-row ${fieldChanged('price') ? 'modified' : ''}">
        <span class="cat-form-label">${escapeHtml(t('ui_price'))}</span>
        <div class="price-prefix">
          ${priceInputPrefix() ? `<span>${escapeHtml(priceInputPrefix())}</span>` : ''}
          <input type="number" data-field="price" min="0" step="1" value="${Number(item.price) || 0}">
          ${priceInputSuffix() ? `<span class="suffix">${escapeHtml(priceInputSuffix())}</span>` : ''}
        </div>
      </div>` : `
      <div class="cat-form-row">
        <span class="cat-form-label">${escapeHtml(t('mgr_cat_item_markup'))}</span>
        <div class="price-prefix" data-req="markup.edit">
          <input type="number" data-item-markup min="${_allowNeg ? -100 : 0}" max="${_capPct}" step="1" value="${Number(effMarkup) || 0}">
          <span class="suffix">%</span>
        </div>
        <div class="cat-markup-hint">${tHtml('mgr_cat_markup_hint', '<b>' + escapeHtml(item.category || '—') + '</b>', catMarkup, '<b>' + escapeHtml(t('mgr_cat_markup_replaces')) + '</b>')}${itemHasMarkup ? '' : ' <em>' + escapeHtml(t('mgr_cat_markup_inheriting')) + '</em>'} ${escapeHtml(t('mgr_cat_markup_base_fixed'))}</div>
      </div>`}

      <div class="cat-form-row ${fieldChanged('image') ? 'modified' : ''}">
        <span class="cat-form-label">${escapeHtml(t('mgr_cat_image_path'))}</span>
        <input type="text" data-field="image" value="${escapeHtml(item.image || '')}" placeholder="images/your_image.webp">
      </div>

      <div class="cat-form-row row-inline">
        <span class="cat-form-label">${escapeHtml(t('mgr_cat_visible_customers'))}</span>
        <div class="cat-switch ${item._visible ? 'on' : ''}" data-vis-toggle></div>
      </div>

      <div class="cat-form-actions">
        <button class="btn-place-display" data-action="place"><i class="fas fa-map-pin"></i> ${escapeHtml(t('mgr_cat_place_display'))}</button>
        ${(isMod || isHid) && !isAdded
          ? '<button class="btn-ghost" data-action="reset"><i class="fas fa-arrow-rotate-left"></i> ' + escapeHtml(t('ui_reset')) + '</button>'
          : ''}
        ${isAdded
          ? '<button class="btn-danger" data-action="delete"><i class="fas fa-trash"></i> ' + escapeHtml(t('ui_delete')) + '</button>'
          : ''}
      </div>
    `;

    wrap.querySelectorAll('[data-field]').forEach(input => {
      input.addEventListener('change', () => {
        const field = input.dataset.field;
        const v = input.type === 'number' ? Number(input.value) : input.value.trim();
        catSetField(item.id, field, v);
      });
    });
    const swt = wrap.querySelector('[data-vis-toggle]');
    if (swt) swt.addEventListener('click', () => catToggleVis(item.id));
    const mkInput = wrap.querySelector('[data-item-markup]');
    if (mkInput) mkInput.addEventListener('input', () => {
      debounceMarkup('item:' + item.id, () => {
        const store = window.YT_STORE || {};
        fetch('https://prompt_youtool_store_system/setMarkup', {
          method: 'POST',
          body: JSON.stringify({ storeId: store.id, kind: 'item', key: item.id, percent: parseInt(mkInput.value, 10) || 0 })
        }).catch(() => {});
      });
    });
    wrap.querySelectorAll('[data-action]').forEach(btn => {
      btn.addEventListener('click', () => {
        if (btn.dataset.action === 'place')  catPlaceDisplay(item.id);
        if (btn.dataset.action === 'reset')  catResetItem(item.id);
        if (btn.dataset.action === 'delete') catDeleteAdded(item.id);
      });
    });
  }

  function catSetField(id, field, val) {
    CATALOG.recentEdits = [id, ...CATALOG.recentEdits.filter(x => x !== id)].slice(0, 200);
    const addIdx = CATALOG.additions.findIndex(a => a.id === id);
    if (addIdx !== -1) {
      CATALOG.additions[addIdx][field] = val;
    } else {
      const baseItem = CATALOG.base.items.find(b => b.id === id);
      if (!baseItem) return;
      if (!CATALOG.overrides[id]) CATALOG.overrides[id] = {};
      const sameAsBase = (baseItem[field] || '') === val || baseItem[field] === val;
      if (sameAsBase) {
        delete CATALOG.overrides[id][field];
        if (Object.keys(CATALOG.overrides[id]).length === 0) delete CATALOG.overrides[id];
      } else {
        CATALOG.overrides[id][field] = val;
      }
    }
    catSave();

    if (field === 'price') {
      const it = catGetItem(id);
      if (it && it.model) {
        nuiPost('mgrSetPrice', { model: it.model, price: Number(val) });
      }
    }
    if (field === 'name') {
      const it = catGetItem(id);
      if (it && it.model) {
        nuiPost('mgrSetName', { model: it.model, name: String(val) });
      }
    }

    catRenderList();
    catRenderEdit();
    catToast(t('mgr_toast_saved'));
  }

  function catPlaceDisplay(id) {
    const item = catGetItem(id);
    if (!item) return;
    nuiPost('mgrStartPlacement', { catalogItemId: item.id });
  }

  function catToggleVis(id) {
    const it = catGetItem(id);
    if (!it) return;
    // Server-authoritative PER-STORE delist. Visible now -> hide it (and vice versa).
    // The delistChanged broadcast re-tags the catalog and ytCatalogRefresh re-renders.
    const store = window.YT_STORE || {};
    nuiPost('setDelist', { storeId: store.id, model: id, hidden: it._visible });
  }

  function catResetItem(id) {
    const it = catGetItem(id);
    if (it && it.model) {
      nuiPost('mgrClearPrice', { model: it.model });
      nuiPost('mgrClearName', { model: it.model });
    }
    // Visibility is per store and lives on the server: re-list it there. The
    // delistChanged broadcast updates the list; a local delete only looked visible.
    if (it && !it._visible) catToggleVis(id);
    delete CATALOG.overrides[id];
    catSave();
    catRenderList();
    catRenderEdit();
    catToast(t('mgr_toast_reset'));
  }

  function catDeleteAdded(id) {
    CATALOG.additions = CATALOG.additions.filter(a => a.id !== id);
    delete CATALOG.hidden[id];
    if (CATALOG.selectedId === id) CATALOG.selectedId = null;
    catSave();
    catRenderList();
    catRenderEdit();
    catToast(t('mgr_toast_deleted'));
  }

  // Two clicks instead of window.confirm (unreliable in CEF): the first arms, a second within 3.5 s resets.
  let resetArmedAt = 0;
  function catResetAll() {
    if (Date.now() - resetArmedAt > 3500) { resetArmedAt = Date.now(); catToast(t('mgr_cat_discard_all')); return; }
    resetArmedAt = 0;
    CATALOG.overrides = {};
    CATALOG.additions = [];
    CATALOG.hidden = {};
    CATALOG.selectedId = null;
    catSave();
    catRenderList();
    catRenderEdit();
    catToast(t('mgr_toast_all_cleared'));
  }

  function catRefreshCounts() {
    const total = CATALOG.base.items.length + CATALOG.additions.length;
    const delistedCount = CATALOG.base.items.filter(it => it.delisted).length;
    document.getElementById('cat-count-total').textContent = total;
    document.getElementById('cat-count-mod').textContent = Object.keys(CATALOG.overrides).length;
    document.getElementById('cat-count-add').textContent = CATALOG.additions.length;
    document.getElementById('cat-count-hidden').textContent = delistedCount;
  }

  // Highlight the stat card matching the current filter combo (or none).
  function catUpdateActiveCard() {
    let kind = null;
    if (CATALOG.filterVis === 'hidden') kind = 'delisted';
    else if (CATALOG.filterMod === 'modified') kind = 'modified';
    else if (CATALOG.filterMod === 'added') kind = 'added';
    else if (CATALOG.filterVis === 'all' && CATALOG.filterMod === 'all') kind = 'total';
    document.querySelectorAll('.cat-stat[data-cat-filter]').forEach(c =>
      c.classList.toggle('active', c.dataset.catFilter === kind));
  }

  function catExport() {
    const payload = {
      version: 1,
      exportedAt: new Date().toISOString(),
      overrides: CATALOG.overrides,
      additions: CATALOG.additions,
      hidden: CATALOG.hidden,
    };
    const blob = new Blob([JSON.stringify(payload, null, 2)], { type: 'application/json' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `catalog_overrides_${new Date().toISOString().slice(0,10)}.json`;
    document.body.appendChild(a);
    a.click();
    document.body.removeChild(a);
    URL.revokeObjectURL(url);
    catToast(t('mgr_toast_downloaded'));
  }

  let catToastTimer = null;
  function catToast(msg) {
    let t = document.querySelector('.cat-toast');
    if (!t) {
      t = document.createElement('div');
      t.className = 'cat-toast';
      document.body.appendChild(t);
    }
    t.textContent = msg;
    t.classList.add('show');
    if (catToastTimer) clearTimeout(catToastTimer);
    catToastTimer = setTimeout(() => t.classList.remove('show'), 1400);
  }

  function catOpenAddModal(prefill) {
    prefill = prefill || {};
    const allCats = Array.from(new Set(CATALOG.base.items.map(b => b.category).filter(Boolean))).sort();
    document.getElementById('cat-add-form-body').innerHTML = `
      <div class="cat-form-row">
        <span class="cat-form-label">${escapeHtml(t('mgr_cat_id'))} *</span>
        <input type="text" id="add-id" placeholder="prop_my_custom_thing" value="${escapeHtml(prefill.id || '')}">
      </div>
      <div class="cat-form-row">
        <span class="cat-form-label">${escapeHtml(t('mgr_cat_name'))} *</span>
        <input type="text" id="add-name" placeholder="${escapeHtml(t('mgr_add_name_ph'))}" value="${escapeHtml(prefill.name || '')}">
      </div>
      <div class="cat-form-row">
        <span class="cat-form-label">${escapeHtml(t('mgr_cat_model'))}</span>
        <input type="text" id="add-model" placeholder="${escapeHtml(t('mgr_add_model_ph'))}" value="${escapeHtml(prefill.model || '')}">
      </div>
      <div class="cat-form-row">
        <span class="cat-form-label">${escapeHtml(t('mgr_cat_category'))}</span>
        <select id="add-category">
          <option value="">${escapeHtml(t('mgr_cat_none'))}</option>
          ${allCats.map(c => `<option value="${escapeHtml(c)}">${escapeHtml(c)}</option>`).join('')}
        </select>
      </div>
      <div class="cat-form-row">
        <span class="cat-form-label">${escapeHtml(t('mgr_cat_subcategory'))}</span>
        <input type="text" id="add-subcategory">
      </div>
      <div class="cat-form-row">
        <span class="cat-form-label">${escapeHtml(t('ui_price'))}</span>
        <div class="price-prefix">
          ${priceInputPrefix() ? `<span>${escapeHtml(priceInputPrefix())}</span>` : ''}
          <input type="number" id="add-price" min="0" step="1" value="100">
          ${priceInputSuffix() ? `<span class="suffix">${escapeHtml(priceInputSuffix())}</span>` : ''}
        </div>
      </div>
      <div class="cat-form-row">
        <span class="cat-form-label">${escapeHtml(t('mgr_cat_image_path'))}</span>
        <input type="text" id="add-image" placeholder="images/my_image.webp">
      </div>
    `;
    document.getElementById('cat-add-modal').classList.remove('hidden');
    const focusEl = (prefill && prefill.id) ? 'add-name' : 'add-id';
    setTimeout(() => document.getElementById(focusEl).focus(), 50);
  }

  function catCloseAddModal() {
    document.getElementById('cat-add-modal').classList.add('hidden');
  }

  function catCreateProduct() {
    const id  = document.getElementById('add-id').value.trim();
    const name = document.getElementById('add-name').value.trim();
    if (!id || !name) { catToast(t('mgr_add_required')); return; }
    const dup = CATALOG.base.items.some(b => b.id === id) || CATALOG.additions.some(a => a.id === id);
    if (dup) { catToast(t('mgr_add_duplicate')); return; }
    CATALOG.additions.push({
      id,
      name,
      model: document.getElementById('add-model').value.trim() || id,
      category:    document.getElementById('add-category').value,
      subcategory: document.getElementById('add-subcategory').value.trim(),
      price: Number(document.getElementById('add-price').value) || 0,
      image: document.getElementById('add-image').value.trim(),
    });
    CATALOG.recentEdits = [id, ...CATALOG.recentEdits].slice(0, 200);
    catSave();
    catCloseAddModal();
    CATALOG.selectedId = id;
    catRenderList();
    catRenderEdit();
    catToast(t('mgr_toast_product_added'));
  }

  // ----- Currency picker bindings -----
  function applyCurrencyToUI() {
    const sym = document.getElementById('curr-symbol');
    if (sym) sym.textContent = CURR.symbol;
    // mark active preset
    document.querySelectorAll('.curr-preset').forEach(b => {
      b.classList.toggle('active',
        b.dataset.symbol === CURR.symbol && b.dataset.pos === CURR.pos);
    });
    // re-render catalog if it's been initialized
    if (CATALOG.initialized) {
      catRenderList();
      catRenderEdit();
    }
  }

  function setCurrency(symbol, pos) {
    if (!symbol) return;
    CURR.symbol = String(symbol).slice(0, 6);
    CURR.pos = pos === 'after' ? 'after' : 'before';
    saveCurrency();
    applyCurrencyToUI();
  }

  function bindCurrencyPicker() {
    const toggle = document.getElementById('curr-toggle');
    const menu   = document.getElementById('curr-menu');
    if (!toggle || !menu) return;

    toggle.addEventListener('click', (e) => {
      e.stopPropagation();
      menu.classList.toggle('hidden');
    });

    document.addEventListener('click', (e) => {
      if (menu.classList.contains('hidden')) return;
      if (menu.contains(e.target) || toggle.contains(e.target)) return;
      menu.classList.add('hidden');
    });

    document.querySelectorAll('.curr-preset').forEach(btn => {
      btn.addEventListener('click', () => {
        setCurrency(btn.dataset.symbol, btn.dataset.pos);
        menu.classList.add('hidden');
      });
    });

    document.getElementById('curr-custom-apply').addEventListener('click', () => {
      const inp = document.getElementById('curr-custom-input');
      const pos = document.getElementById('curr-custom-pos').value;
      const sym = (inp.value || '').trim();
      if (!sym) { inp.focus(); return; }
      setCurrency(sym, pos);
      inp.value = '';
      menu.classList.add('hidden');
    });

    // Enter in custom input commits
    document.getElementById('curr-custom-input').addEventListener('keydown', (e) => {
      if (e.key === 'Enter') {
        e.preventDefault();
        document.getElementById('curr-custom-apply').click();
      }
    });
  }

  let catSearchTimer = null;
  function catInit() {
    if (CATALOG.initialized) return;
    CATALOG.initialized = true;
    // Catalog may have been pushed by the tablet AFTER manager.js loaded — always
    // take the freshest baked catalog (scale/markup/override already applied).
    if (window.CATALOG_DATA) {
      CATALOG.base = window.CATALOG_DATA;
    }
    catLoad();

    const catSelect = document.getElementById('cat-filter-cat');
    Array.from(new Set(CATALOG.base.items.map(b => b.category).filter(Boolean))).sort()
      .forEach(c => {
        const opt = document.createElement('option');
        opt.value = c; opt.textContent = c;
        catSelect.appendChild(opt);
      });

    const search = document.getElementById('cat-search');
    const searchClear = document.getElementById('cat-search-clear');
    search.addEventListener('input', () => {
      searchClear.classList.toggle('hidden', !search.value);
      if (catSearchTimer) clearTimeout(catSearchTimer);
      catSearchTimer = setTimeout(() => {
        CATALOG.searchTerm = search.value;
        catVisibleCount = BATCH_SIZE;
        catRenderList();
      }, 180);
    });
    searchClear.addEventListener('click', () => {
      search.value = ''; CATALOG.searchTerm = '';
      searchClear.classList.add('hidden');
      catVisibleCount = BATCH_SIZE;
      catRenderList();
    });

    catSelect.addEventListener('change', e => { CATALOG.filterCat = e.target.value; catVisibleCount = BATCH_SIZE; catRenderList(); });
    document.getElementById('cat-filter-vis').addEventListener('change', e => { CATALOG.filterVis = e.target.value; catUpdateActiveCard(); catVisibleCount = BATCH_SIZE; catRenderList(); });
    document.getElementById('cat-filter-mod').addEventListener('change', e => { CATALOG.filterMod = e.target.value; catUpdateActiveCard(); catVisibleCount = BATCH_SIZE; catRenderList(); });
    document.getElementById('cat-sort').addEventListener('change', e => { CATALOG.sortBy = e.target.value; catVisibleCount = BATCH_SIZE; catRenderList(); });

    // Top info cards double as quick filters.
    document.querySelectorAll('.cat-stat[data-cat-filter]').forEach(card => {
      card.addEventListener('click', () => {
        const kind = card.dataset.catFilter;
        CATALOG.filterVis = (kind === 'delisted') ? 'hidden' : 'all';
        CATALOG.filterMod = (kind === 'modified') ? 'modified' : (kind === 'added') ? 'added' : 'all';
        const visSel = document.getElementById('cat-filter-vis');
        const modSel = document.getElementById('cat-filter-mod');
        if (visSel) visSel.value = CATALOG.filterVis;
        if (modSel) modSel.value = CATALOG.filterMod;
        catUpdateActiveCard();
        catVisibleCount = BATCH_SIZE;
        catRenderList();
      });
    });

    document.getElementById('cat-btn-export').addEventListener('click', catExport);
    document.getElementById('cat-btn-reset-all').addEventListener('click', catResetAll);
    const addBtn = document.getElementById('cat-btn-add');
    if (addBtn) addBtn.addEventListener('click', catOpenAddModal);
    document.getElementById('cat-add-close').addEventListener('click', catCloseAddModal);
    document.getElementById('cat-add-cancel').addEventListener('click', catCloseAddModal);
    document.getElementById('cat-add-create').addEventListener('click', catCreateProduct);
    document.getElementById('cat-add-modal').addEventListener('click', e => {
      if (e.target.id === 'cat-add-modal') catCloseAddModal();
    });

    catRenderList();
    catRenderEdit();
  }

  // ============================================================
  // SETS PANEL
  // ============================================================

  const SETS = {
    definitions: {},
    instancesBySet: {},
    editingId: null,
    editItems: [],
    catalogQuery: '',
    catalogCategory: 'all',
    catalogSort: 0,
  };

  var SETS_SORT_OPTIONS = [
    { label: 'mgr_sets_sort_name_az',    fn: function(a, b) { return (a.name || '').localeCompare(b.name || ''); } },
    { label: 'mgr_sets_sort_name_za',    fn: function(a, b) { return (b.name || '').localeCompare(a.name || ''); } },
    { label: 'mgr_sets_sort_price_asc',  fn: function(a, b) { return (a.price || 0) - (b.price || 0); } },
    { label: 'mgr_sets_sort_price_desc', fn: function(a, b) { return (b.price || 0) - (a.price || 0); } },
  ];

  function setsInit() {
    const createBtn = document.getElementById('sets-create-btn');
    if (!createBtn) return;

    createBtn.addEventListener('click', () => setsOpenEditor(null));
    document.getElementById('sets-editor-cancel').addEventListener('click', setsCloseEditor);
    document.getElementById('sets-editor-save').addEventListener('click', setsSave);

    const discountInput = document.getElementById('sets-discount');
    discountInput.addEventListener('input', () => {
      const v = parseInt(discountInput.value) || 0;
      document.getElementById('sets-discount-label').textContent = '-' + v + '%';
      setsUpdateTotals();
    });

    const searchInput = document.getElementById('sets-catalog-input');
    const clearBtn = document.getElementById('sets-catalog-clear');
    searchInput.addEventListener('input', () => {
      SETS.catalogQuery = searchInput.value;
      clearBtn.classList.toggle('hidden', !searchInput.value);
      setsRenderCatalog();
    });
    clearBtn.addEventListener('click', () => {
      searchInput.value = '';
      SETS.catalogQuery = '';
      clearBtn.classList.add('hidden');
      searchInput.focus();
      setsRenderCatalog();
    });

    document.getElementById('sets-catalog-sort-btn').addEventListener('click', function() {
      SETS.catalogSort = (SETS.catalogSort + 1) % SETS_SORT_OPTIONS.length;
      document.getElementById('sets-catalog-sort-label').textContent = t(SETS_SORT_OPTIONS[SETS.catalogSort].label);
      setsRenderCatalog();
    });

    setsRefresh();
  }

  function setsRefresh() {
    fetch(`https://${RESOURCE}/getSetDefinitions`, {
      method: 'POST',
      body: '{}',
    }).then(r => r.json()).then(res => {
      if (res.ok && res.definitions) {
        SETS.definitions = res.definitions;
      }
      return fetch(`https://${RESOURCE}/getSetInstances`, { method: 'POST', body: '{}' });
    }).then(r => r.json()).then(res => {
      SETS.instancesBySet = {};
      if (res && res.ok && Array.isArray(res.instances)) {
        res.instances.forEach(function(inst) {
          if (!inst.setId) return;
          (SETS.instancesBySet[inst.setId] = SETS.instancesBySet[inst.setId] || []).push(inst);
        });
      }
      setsRenderList();
    }).catch(() => { setsRenderList(); });
  }

  function setsGetCatalogItem(catalogItemId) {
    var catalog = window.CATALOG_DATA;
    if (!catalog || !catalog.items) return null;
    return catalog.items.find(function(i) { return i.id === catalogItemId; }) || null;
  }

  function setsRenderList() {
    var grid = document.getElementById('sets-grid');
    if (!grid) return;

    var defs = Object.values(SETS.definitions);
    var countEl = document.getElementById('meta-sets-count');
    if (countEl) countEl.textContent = String(defs.length);

    var subEl = document.getElementById('sets-panel-sub');
    if (subEl) {
      subEl.textContent = defs.length > 0
        ? (defs.length !== 1 ? t('mgr_sets_sub_many', defs.length) : t('mgr_sets_sub_one', defs.length))
        : t('mgr_sets_sub_empty');
    }

    if (defs.length === 0) {
      grid.innerHTML =
        '<div class="sets-empty-hero">' +
          '<div class="sets-empty-hero-icon"><i class="fas fa-layer-group"></i></div>' +
          '<h2>' + escapeHtml(t('mgr_sets_empty_title')) + '</h2>' +
          '<p>' + escapeHtml(t('mgr_sets_empty_text')) + '</p>' +
          '<button class="sets-empty-cta" id="sets-empty-create" data-req="sets.edit"><i class="fas fa-plus"></i> ' + escapeHtml(t('mgr_sets_empty_cta')) + '</button>' +
        '</div>';
      document.getElementById('sets-empty-create').addEventListener('click', function() { setsOpenEditor(null); });
      return;
    }

    var html = '';
    defs.forEach(function(def) {
      var items = def.items || [];
      var itemCount = items.reduce(function(s, i) { return s + (i.quantity || 1); }, 0);

      var total = 0, corpBase = 0;
      items.forEach(function(entry) {
        var cat = setsGetCatalogItem(entry.catalogItemId);
        if (cat) {
          total += (cat.price || 0) * (entry.quantity || 1);
          corpBase += (cat.corpBase || 0) * (entry.quantity || 1);
        }
      });
      // same as checkout: never below the corporate cost
      var discounted = Math.max(Math.min(corpBase, total), Math.floor(total * (1 - (def.discount || 0) / 100)));
      var savings = total - discounted;

      var imageSlots = '';
      for (var si = 0; si < 4; si++) {
        var entry = items[si];
        var cat = entry ? setsGetCatalogItem(entry.catalogItemId) : null;
        var img = cat && cat.image ? '../' + cat.image : '';
        if (img) {
          imageSlots += '<img src="' + escapeHtml(img) + '" alt="" onerror="this.outerHTML=\'<div class=&quot;sets-card-img-placeholder&quot;><i class=&quot;fas fa-cube&quot;></i></div>\'">';
        } else {
          imageSlots += '<div class="sets-card-img-placeholder"><i class="fas fa-cube"></i></div>';
        }
      }

      var insts = SETS.instancesBySet[def.setId] || [];
      var footer;
      if (insts.length > 0) {
        var rows = '';
        insts.forEach(function(inst, i) {
          var status = inst.partial
            ? t('mgr_sets_partial', inst.placedCount, itemCount)
            : (inst.placedCount !== 1 ? t('mgr_sets_props_many', inst.placedCount) : t('mgr_sets_props_one', inst.placedCount));
          rows +=
            '<div class="sets-placement-item">' +
              '<div class="sets-placement-loc">' +
                '<span class="sets-placement-loc-name"><i class="fas fa-location-dot"></i> ' + escapeHtml(t('mgr_sets_placement_n', i + 1)) + '</span>' +
                '<span class="sets-placement-meta' + (inst.partial ? ' is-partial' : '') + '">' + escapeHtml(status) + '</span>' +
              '</div>' +
              '<div class="sets-placement-actions">' +
                (inst.partial
                  ? '<button class="sets-placement-complete" title="' + escapeHtml(t('mgr_sets_complete_tip')) + '" data-action="complete-instance" data-instance-id="' + escapeHtml(inst.instanceId) + '"><i class="fas fa-map-marker-alt"></i> ' + escapeHtml(t('mgr_sets_complete')) + '</button>'
                  : '') +
                '<button class="sets-placement-btn remove" title="' + escapeHtml(t('mgr_sets_remove_tip')) + '" data-action="remove-instance" data-instance-id="' + escapeHtml(inst.instanceId) + '"><i class="fas fa-xmark"></i></button>' +
              '</div>' +
            '</div>';
        });
        footer =
          '<div class="sets-card-placements">' +
            '<div class="sets-placements-toggle has-placements" data-action="toggle-placements">' +
              '<i class="fas fa-location-dot pin"></i>' +
              '<span>' + escapeHtml(t('mgr_sets_placed_in_store', insts.length)) + '</span>' +
              '<i class="fas fa-chevron-down chevron"></i>' +
            '</div>' +
            '<div class="sets-placements-list">' + rows + '</div>' +
          '</div>';
      } else {
        footer =
          '<div class="sets-card-placements">' +
            '<div class="sets-placements-toggle no-placements">' +
              '<i class="fas fa-location-dot pin"></i>' +
              '<span>' + escapeHtml(t('mgr_sets_not_placed')) + '</span>' +
            '</div>' +
          '</div>';
      }

      html +=
        '<div class="sets-card" data-set-id="' + escapeHtml(def.setId) + '">' +
          '<div class="sets-card-images">' +
            imageSlots +
            (def.discount > 0 ? '<span class="sets-card-badge">-' + def.discount + '%</span>' : '') +
          '</div>' +
          '<div class="sets-card-body">' +
            '<div class="sets-card-name">' + escapeHtml(def.name) + '</div>' +
            '<div class="sets-card-meta">' +
              '<span><i class="fas fa-cube"></i> ' + escapeHtml(itemCount !== 1 ? t('mgr_items_many', itemCount) : t('mgr_items_one', itemCount)) + '</span>' +
            '</div>' +
            '<div class="sets-card-pricing">' +
              '<span class="sets-card-price-now">' + escapeHtml(fmtPrice(discounted)) + '</span>' +
              (def.discount > 0 ? '<span class="sets-card-price-was">' + escapeHtml(fmtPrice(total)) + '</span>' : '') +
              (savings > 0 ? '<span class="sets-card-savings">' + escapeHtml(t('mgr_sets_save_amount', fmtPrice(savings))) + '</span>' : '') +
            '</div>' +
            '<div class="sets-card-actions">' +
              '<button class="sets-card-action" data-action="edit" data-set-id="' + escapeHtml(def.setId) + '"><i class="fas fa-pen"></i> ' + escapeHtml(t('ui_edit')) + '</button>' +
              '<button class="sets-card-action sets-card-action-place" data-action="place" data-set-id="' + escapeHtml(def.setId) + '"><i class="fas fa-map-marker-alt"></i> ' + escapeHtml(t('mgr_sets_place')) + '</button>' +
              '<button class="sets-card-action sets-card-action-danger" data-action="delete" data-set-id="' + escapeHtml(def.setId) + '"><i class="fas fa-trash"></i></button>' +
            '</div>' +
          '</div>' +
          footer +
        '</div>';
    });
    grid.innerHTML = html;

    grid.querySelectorAll('.sets-card').forEach(function(card) {
      card.addEventListener('click', function(e) {
        if (e.target.closest('[data-action]') || e.target.closest('.sets-card-placements')) return;
        setsOpenEditor(card.dataset.setId);
      });
    });
    grid.querySelectorAll('[data-action="edit"]').forEach(function(btn) {
      btn.addEventListener('click', function(e) {
        e.stopPropagation();
        setsOpenEditor(btn.dataset.setId);
      });
    });
    grid.querySelectorAll('[data-action="place"]').forEach(function(btn) {
      btn.addEventListener('click', function(e) {
        e.stopPropagation();
        setsPlace(btn.dataset.setId);
      });
    });
    grid.querySelectorAll('[data-action="delete"]').forEach(function(btn) {
      btn.addEventListener('click', function(e) {
        e.stopPropagation();
        setsDelete(btn.dataset.setId);
      });
    });
    grid.querySelectorAll('[data-action="toggle-placements"]').forEach(function(toggle) {
      toggle.addEventListener('click', function(e) {
        e.stopPropagation();
        var list = toggle.parentElement.querySelector('.sets-placements-list');
        toggle.classList.toggle('open');
        if (list) list.classList.toggle('open');
      });
    });
    grid.querySelectorAll('[data-action="remove-instance"]').forEach(function(btn) {
      btn.addEventListener('click', function(e) {
        e.stopPropagation();
        setsRemoveInstance(btn);
      });
    });
    grid.querySelectorAll('[data-action="complete-instance"]').forEach(function(btn) {
      btn.addEventListener('click', function(e) {
        e.stopPropagation();
        nuiPost('mgrCompleteSetInstance', { instanceId: btn.dataset.instanceId });
      });
    });
  }

  function setsPlace(setId) {
    // Hand off to the client-side sequential placement flow (client/sets.lua).
    // The tablet hides, the manager positions each piece, then the instance is
    // committed server-side and the panel refreshes.
    nuiPost('mgrPlaceSetInstance', { setId: setId });
  }

  function setsRemoveInstance(btn) {
    var actions = btn.closest('.sets-placement-actions');
    var instanceId = btn.dataset.instanceId;
    actions.innerHTML =
      '<div class="sets-placement-confirm">' +
        '<span>' + escapeHtml(t('mgr_sets_remove_q')) + '</span>' +
        '<button class="yes" data-action="confirm-remove-instance" data-instance-id="' + escapeHtml(instanceId) + '">' + escapeHtml(t('ui_yes')) + '</button>' +
        '<button class="no" data-action="cancel-remove-instance">' + escapeHtml(t('ui_no')) + '</button>' +
      '</div>';
    actions.querySelector('[data-action="confirm-remove-instance"]').addEventListener('click', function(e) {
      e.stopPropagation();
      nuiPost('mgrDeleteSetInstance', { instanceId: instanceId });
      setTimeout(setsRefresh, 400);
    });
    actions.querySelector('[data-action="cancel-remove-instance"]').addEventListener('click', function(e) {
      e.stopPropagation();
      setsRenderList();
    });
  }

  function setsOpenEditor(setId) {
    var nameInput = document.getElementById('sets-name');
    var discountInput = document.getElementById('sets-discount');
    var discountLabel = document.getElementById('sets-discount-label');

    SETS.editingId = setId;
    SETS.catalogQuery = '';

    if (setId && SETS.definitions[setId]) {
      var def = SETS.definitions[setId];
      nameInput.value = def.name;
      discountInput.value = def.discount || 0;
      SETS.editItems = (def.items || []).map(function(i) { return Object.assign({}, i); });
    } else {
      nameInput.value = '';
      discountInput.value = '0';
      SETS.editItems = [];
    }

    discountLabel.textContent = '-' + (discountInput.value || '0') + '%';

    document.getElementById('sets-catalog-input').value = '';
    document.getElementById('sets-catalog-clear').classList.add('hidden');
    document.getElementById('sets-error').classList.add('hidden');
    SETS.catalogCategory = 'all';
    SETS.catalogSort = 0;
    document.getElementById('sets-catalog-sort-label').textContent = t(SETS_SORT_OPTIONS[0].label);

    document.getElementById('sets-list-view').classList.add('hidden');
    document.getElementById('sets-bar-right').classList.add('hidden');
    document.getElementById('sets-editor').classList.remove('hidden');

    setsRenderSetItems();
    setsRenderCatalog();
    setsUpdateTotals();
  }

  function setsCloseEditor() {
    document.getElementById('sets-editor').classList.add('hidden');
    document.getElementById('sets-list-view').classList.remove('hidden');
    document.getElementById('sets-bar-right').classList.remove('hidden');

    SETS.editingId = null;
    SETS.editItems = [];
    SETS.catalogQuery = '';
  }

  function setsRenderSetItems() {
    var container = document.getElementById('sets-editor-items');
    if (!container) return;

    var countEl = document.getElementById('sets-item-count');
    var totalQty = SETS.editItems.reduce(function(s, i) { return s + (i.quantity || 1); }, 0);
    if (countEl) countEl.textContent = totalQty !== 1 ? t('mgr_items_many', totalQty) : t('mgr_items_one', totalQty);

    if (SETS.editItems.length === 0) {
      container.innerHTML =
        '<div class="sets-items-empty">' +
          '<i class="fas fa-inbox"></i>' +
          '<p>' + escapeHtml(t('mgr_sets_items_empty')) + '</p>' +
        '</div>';
      return;
    }

    var html = '';
    SETS.editItems.forEach(function(entry, idx) {
      var cat = setsGetCatalogItem(entry.catalogItemId);
      var name = cat ? cat.name : entry.catalogItemId;
      var model = cat ? (cat.model || entry.catalogItemId) : entry.catalogItemId;
      var price = cat ? fmtPrice(cat.price) : '';
      var img = cat && cat.image ? '../' + cat.image : '';

      html +=
        '<div class="sets-set-item">' +
          '<div class="sets-set-item-img">' +
            (img
              ? '<img src="' + escapeHtml(img) + '" alt="" onerror="this.outerHTML=\'<i class=&quot;fas fa-cube&quot;></i>\'">'
              : '<i class="fas fa-cube"></i>') +
          '</div>' +
          '<div class="sets-set-item-info">' +
            '<span class="sets-set-item-name" title="' + escapeHtml(name) + '">' + escapeHtml(name) + '</span>' +
            '<span class="sets-set-item-model">' + escapeHtml(model) + '</span>' +
            '<span class="sets-set-item-price">' + escapeHtml(price) + '</span>' +
          '</div>' +
          '<div class="sets-set-item-qty">' +
            '<button class="sets-qty-btn" data-idx="' + idx + '" data-dir="-1">−</button>' +
            '<span class="sets-qty-val">' + (entry.quantity || 1) + '</span>' +
            '<button class="sets-qty-btn" data-idx="' + idx + '" data-dir="1">+</button>' +
          '</div>' +
          '<button class="sets-set-item-remove" data-idx="' + idx + '"><i class="fas fa-xmark"></i></button>' +
        '</div>';
    });
    container.innerHTML = html;

    container.querySelectorAll('.sets-qty-btn').forEach(function(btn) {
      btn.addEventListener('click', function() {
        var idx = parseInt(btn.dataset.idx);
        var dir = parseInt(btn.dataset.dir);
        if (!SETS.editItems[idx]) return;
        var newVal = (SETS.editItems[idx].quantity || 1) + dir;
        if (newVal < 1) {
          SETS.editItems.splice(idx, 1);
        } else if (newVal <= 99) {
          SETS.editItems[idx].quantity = newVal;
        }
        setsRenderSetItems();
        setsRenderCatalog();
        setsUpdateTotals();
      });
    });

    container.querySelectorAll('.sets-set-item-remove').forEach(function(btn) {
      btn.addEventListener('click', function() {
        SETS.editItems.splice(parseInt(btn.dataset.idx), 1);
        setsRenderSetItems();
        setsRenderCatalog();
        setsUpdateTotals();
      });
    });
  }

  function setsRenderCatalog() {
    var grid = document.getElementById('sets-catalog-grid');
    if (!grid) return;

    var catalog = window.CATALOG_DATA;
    if (!catalog || !catalog.items) {
      grid.innerHTML = '<div class="sets-catalog-empty"><i class="fas fa-box-open"></i><p>' + escapeHtml(t('mgr_sets_catalog_not_loaded')) + '</p></div>';
      return;
    }

    // Build category pills
    var catSet = {};
    catalog.items.forEach(function(i) { if (i.category) catSet[i.category] = true; });
    var cats = Object.keys(catSet).sort();
    var pillsEl = document.getElementById('sets-catalog-categories');
    if (pillsEl) {
      var ph = '<span class="sets-cat-pill' + (SETS.catalogCategory === 'all' ? ' active' : '') + '" data-cat="all">' + escapeHtml(t('mgr_sets_cat_all')) + '</span>';
      cats.forEach(function(c) {
        ph += '<span class="sets-cat-pill' + (SETS.catalogCategory === c ? ' active' : '') + '" data-cat="' + escapeHtml(c) + '">' + escapeHtml(c) + '</span>';
      });
      pillsEl.innerHTML = ph;
      pillsEl.querySelectorAll('.sets-cat-pill').forEach(function(pill) {
        pill.addEventListener('click', function() {
          SETS.catalogCategory = pill.dataset.cat;
          setsRenderCatalog();
        });
      });
    }

    // Filter by search query
    var q = (SETS.catalogQuery || '').toLowerCase().trim();
    var matches = catalog.items;
    if (q.length > 0) {
      matches = matches.filter(function(i) {
        return (i.name && i.name.toLowerCase().includes(q)) ||
          (i.id && i.id.toLowerCase().includes(q)) ||
          (i.model && i.model.toLowerCase().includes(q)) ||
          (i.category && i.category.toLowerCase().includes(q));
      });
    }

    // Filter by category
    if (SETS.catalogCategory !== 'all') {
      matches = matches.filter(function(i) { return i.category === SETS.catalogCategory; });
    }

    // Sort
    var sortOpt = SETS_SORT_OPTIONS[SETS.catalogSort];
    if (sortOpt) {
      matches = matches.slice().sort(sortOpt.fn);
    }

    var countEl = document.getElementById('sets-catalog-count');
    if (countEl) countEl.textContent = matches.length !== 1 ? t('mgr_items_many', matches.length) : t('mgr_items_one', matches.length);

    if (matches.length === 0) {
      grid.innerHTML = '<div class="sets-catalog-empty"><i class="fas fa-search"></i><p>' + escapeHtml(t('mgr_sets_no_matches')) + '</p></div>';
      return;
    }

    var inSetIds = {};
    SETS.editItems.forEach(function(e) { inSetIds[e.catalogItemId] = true; });

    var html = '';
    matches.forEach(function(item) {
      var inSet = inSetIds[item.id];
      var img = item.image ? '../' + item.image : '';

      html +=
        '<div class="sets-catalog-item' + (inSet ? ' in-set' : '') + '" data-item-id="' + escapeHtml(item.id) + '">' +
          '<div class="sets-catalog-item-img">' +
            (img
              ? '<img src="' + escapeHtml(img) + '" alt="" onerror="this.outerHTML=\'<i class=&quot;fas fa-cube&quot;></i>\'">'
              : '<i class="fas fa-cube"></i>') +
          '</div>' +
          '<div class="sets-catalog-item-info">' +
            '<span class="sets-catalog-item-name" title="' + escapeHtml(item.name || item.id) + '">' + escapeHtml(item.name || item.id) + '</span>' +
            '<span class="sets-catalog-item-price">' + escapeHtml(fmtPrice(item.price)) + '</span>' +
          '</div>' +
        '</div>';
    });
    grid.innerHTML = html;

    grid.querySelectorAll('.sets-catalog-item').forEach(function(el) {
      el.addEventListener('click', function() {
        var itemId = el.dataset.itemId;
        var existing = SETS.editItems.find(function(e) { return e.catalogItemId === itemId; });
        if (existing) {
          existing.quantity = (existing.quantity || 1) + 1;
        } else {
          SETS.editItems.push({ catalogItemId: itemId, quantity: 1 });
        }
        setsRenderSetItems();
        setsRenderCatalog();
        setsUpdateTotals();
      });
    });
  }

  function setsUpdateTotals() {
    var discount = parseInt(document.getElementById('sets-discount').value) || 0;

    var total = 0, corpBase = 0;
    SETS.editItems.forEach(function(entry) {
      var cat = setsGetCatalogItem(entry.catalogItemId);
      if (cat) {
        total += (cat.price || 0) * (entry.quantity || 1);
        corpBase += (cat.corpBase || 0) * (entry.quantity || 1);
      }
    });

    // same as checkout: never below the corporate cost
    var discounted = Math.max(Math.min(corpBase, total), Math.floor(total * (1 - discount / 100)));
    var savings = total - discounted;

    var wasEl = document.getElementById('sets-total-was');
    var nowEl = document.getElementById('sets-total-now');
    var saveEl = document.getElementById('sets-total-savings');

    nowEl.textContent = fmtPrice(discounted);

    if (discount > 0 && total > 0) {
      wasEl.textContent = fmtPrice(total);
      wasEl.style.display = '';
      saveEl.textContent = t('mgr_sets_save_amount', fmtPrice(savings));
      saveEl.classList.remove('hidden');
    } else {
      wasEl.textContent = '';
      wasEl.style.display = 'none';
      saveEl.classList.add('hidden');
    }
  }

  function setsSave() {
    var name = (document.getElementById('sets-name').value || '').trim();
    var discount = parseInt(document.getElementById('sets-discount').value) || 0;
    var errEl = document.getElementById('sets-error');

    function showErr(msg) {
      if (errEl) { errEl.textContent = msg; errEl.classList.remove('hidden'); }
    }

    if (errEl) errEl.classList.add('hidden');

    if (!name || name.length > 40) {
      showErr(t('mgr_sets_err_name'));
      return;
    }
    if (SETS.editItems.length < 2) {
      showErr(t('mgr_sets_err_min_items'));
      return;
    }

    var payload = { name: name, discount: discount, items: SETS.editItems };

    if (SETS.editingId) {
      payload.setId = SETS.editingId;
      nuiPost('mgrUpdateSet', payload);
    } else {
      nuiPost('mgrCreateSet', payload);
    }

    setsCloseEditor();
    setTimeout(setsRefresh, 500);
  }

  function setsDelete(setId) {
    var def = SETS.definitions[setId];
    var name = def ? def.name : setId;

    var grid = document.getElementById('sets-grid');
    var card = grid.querySelector('[data-set-id="' + setId + '"]');
    if (!card) return;

    var actions = card.querySelector('.sets-card-actions');
    if (!actions) return;

    actions.innerHTML =
      '<span class="sets-confirm-label">' + escapeHtml(t('mgr_sets_delete_q', name)) + '</span>' +
      '<button class="sets-card-action sets-card-action-danger" data-action="confirm-delete">' + escapeHtml(t('ui_yes')) + '</button>' +
      '<button class="sets-card-action" data-action="cancel-delete">' + escapeHtml(t('ui_cancel')) + '</button>';

    actions.querySelector('[data-action="confirm-delete"]').addEventListener('click', function(e) {
      e.stopPropagation();
      nuiPost('mgrDeleteSet', { setId: setId });
      setTimeout(setsRefresh, 500);
    });
    actions.querySelector('[data-action="cancel-delete"]').addEventListener('click', function(e) {
      e.stopPropagation();
      setsRenderList();
    });
  }

  // ============================================================
  // INIT
  // ============================================================

  function init() {
    buildOverlay();
    bindLayers();
    bindZoomControls();
    el.btnAllOn .addEventListener('click', () => setAll(true));
    el.btnAllOff.addEventListener('click', () => setAll(false));
    el.tools.forEach(t => t.addEventListener('click', () => switchTool(t.dataset.tool)));

    el.themeToggle.addEventListener('click', () => {
      const cur = loadTheme();
      const next = cur === 'dark' ? 'light' : 'dark';
      applyTheme(next);
      saveTheme(next);
    });

    // Re-apply theme now that #manager-shell exists in DOM
    applyTheme(loadTheme());

    loadCurrency();
    bindCurrencyPicker();
    applyCurrencyToUI();

    if (el.image.complete) fitToStage();
    el.image.addEventListener('load', fitToStage);
    window.addEventListener('resize', () => {
      // refit so map doesn't shrink off-screen on resize; preserves zoom intent
      fitToStage();
    });

    // Tablet swaps from customer to manager mode (display:none → grid).
    // Refit on next frame so getBoundingClientRect reads non-zero.
    // Also fetch persisted entity set state from server so the map reflects reality.
    window.addEventListener('youtool-manager-open', () => {
      fetch(`https://${RESOURCE}/mgrGetEntitySets`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: '{}',
      }).then(r => r.json()).then(res => {
        if (!res || !res.ok || !res.sets) return;
        for (const zone of data.zones) {
          if (res.sets[zone.id] === false) {
            state.onZones.delete(zone.id);
          } else {
            state.onZones.add(zone.id);
          }
        }
        data.zones.forEach(z => refreshZone(z.id));
        refreshCounters();
        if (state.selectedZoneId) renderInspector(getZone(state.selectedZoneId));
      }).catch(() => {});
      requestAnimationFrame(() => requestAnimationFrame(fitToStage));
    });

    // Set placement flow finished (tablet was hidden during placement) — reload sets.
    window.addEventListener('youtool-sets-refresh', () => {
      setsRefresh();
    });

    // Opened via ox_target "Edit in Manager" — switch to catalog and select item.
    window.addEventListener('youtool-manager-open-item', (e) => {
      refreshPerms();
      const itemId = e.detail;
      if (!itemId) return;
      setTimeout(() => {
        switchTool('catalog');
        CATALOG.selectedId = itemId;
        CATALOG.searchTerm = '';
        catRenderList();
        catRenderEdit();
      }, 100);
    });

    setsInit();
    refreshCounters();
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', init);
  } else {
    init();
  }
})();
