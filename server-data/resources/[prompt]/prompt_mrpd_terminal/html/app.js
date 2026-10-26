// ============================================================================
// MRPD Terminal — DUI front-end
// ============================================================================
// Zero external dependencies. Renders idle / login / main views.
// RP-safe by default; dev-only UI gates behind state.debug.
// ============================================================================

(function () {
  'use strict';

  const RESOURCE = 'prompt_mrpd_terminal';

  // Read `?mode=` from URL — each DUI handle loads with its own mode param.
  // 'terminal' (default) = full MDT. 'fleet' = garage kiosk (single Fleet view).
  const MODE = (new URLSearchParams(window.location.search).get('mode') || 'terminal').toLowerCase();

  const state = {
    debug:       false,
    officer:     null,
    adapter:     null,
    view:        'idle',
    nav:         'dashboard',
    data:        {},        // per-view fetched data cache
    clipboard:   '',        // internal copy/paste buffer (DUI-only)
    mode:        MODE,
    garageIndex: null,      // set when fleet kiosk opens
    bookmarks:   [],        // per-officer saved records (loaded at boot)
    recents:     [],        // {type,id,label,sub} recently-opened (session only)
  };

  // ----- DOM helpers --------------------------------------------------------
  const $  = (sel, root) => (root || document).querySelector(sel);
  const $$ = (sel, root) => Array.from((root || document).querySelectorAll(sel));
  const el = (tag, attrs, ...children) => {
    const n = document.createElement(tag);
    if (attrs) for (const k in attrs) {
      const v = attrs[k]; if (v == null) continue;
      if (k === 'class') n.className = v;
      else if (k === 'style') n.setAttribute('style', v);
      else if (k.startsWith('on')) n.addEventListener(k.slice(2), v);
      else n.setAttribute(k, v);
    }
    for (const c of children.flat()) {
      if (c == null || c === false) continue;
      n.append(c.nodeType ? c : document.createTextNode(String(c)));
    }
    return n;
  };

  // ----- Bridge -------------------------------------------------------------
  async function callLua(action, payload) {
    try {
      const r = await fetch('https://' + RESOURCE + '/' + action, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload || {}),
      });
      const data = await r.json();
      // Off duty is a STATE, not an error: replace the page with the clock-in
      // screen instead of letting every renderer show a cryptic failure.
      // Deferred a tick so it paints AFTER the caller's own (failed) render.
      if (data && data.ok === false && data.reason === 'off_duty') {
        // sync the pill — duty may have changed outside the terminal
        if (state.officer && state.officer.onDuty) { state.officer.onDuty = false; renderShell(); }
        setTimeout(showOffDuty, 60);
      }
      return data;
    } catch (e) { console.error('[MRPD] callLua', action, e); return null; }
  }

  function showOffDuty() {
    const slot = document.getElementById('content-slot');
    if (!slot) return;
    slot.innerHTML = '';
    slot.appendChild(el('div', { class: 'card', style: 'padding:48px; text-align:center; margin-top:24px;' },
      el('div', { style: 'font-size:34px; margin-bottom:10px;' }, '🕐'),
      el('div', { style: 'font-size:16px; font-weight:600; margin-bottom:6px;' }, 'You are off duty'),
      el('div', { style: 'font-size:12px; color:#8a92a4; margin-bottom:18px;' },
        'Records access requires you to be on duty. Clock in to continue.'),
      el('div', { class: 'btn btn-primary', style: 'display:inline-flex;', onclick: async () => {
        // explicit direction — never trust the (possibly stale) pill state here
        const d = await callLua('toggle-duty', { onDuty: true });
        if (!d || !d.ok) { toast((d && d.reason) || 'duty change failed', 'error'); return; }
        state.officer = state.officer || {};
        state.officer.onDuty = true;
        toast('You are now on duty', 'success');
        renderShell();
        navigateTo(state.nav);
      } }, 'Go on duty'),
    ));
  }

  window.addEventListener('message', (e) => {
    const msg = e.data || {};
    switch (msg.type) {
      case 'idle':              return showView('idle');
      case 'login':             return runLoginAnimation(msg.payload);
      case 'open':              return openMain(msg.payload);
      case 'fleet-open':        return openFleet(msg.payload);
      case 'close':             return showView('idle');
      case 'live':              return handleLive(msg.payload);
      case 'mirror-input':      return applyMirrorInput(msg.value);
      case 'mirror-input-close':return finishMirrorInput(msg);
      case 'scroll':            return scrollActive(msg.dy);   // wheel forwarded from Lua control loop
      case 'navigate':          return navigateTo(msg.view);   // test/automation hook (client: /termtest_nav)
      case 'open-detail':       return openEntity(msg.entityType, msg.id);  // test/automation hook (client: /termtest_detail)
      case 'test-write':        return callWrite(msg.action, msg.payload || {}, msg.success || 'OK')  // test/automation hook (client: /termtest_write)
                                  .then(err => { if (err) toast(err, 'error'); else refreshAfterWrite(); });
      case 'test-eval':         if (state.debug) { try { eval(msg.code); } catch (err) { console.error('[MRPD test-eval]', err); } } return;  // test/automation hook (client: /termtest_eval, Config.debug only)
    }
  });

  // Live mirror of NUI input -> the DUI input the user last focused.
  // kb.active is populated by focusin below and cleared on input close.
  function applyMirrorInput(value) {
    if (!kb.active) return;
    kb.active.value = value || '';
    kb.active.dispatchEvent(new Event('input', { bubbles: true }));
  }

  function finishMirrorInput(msg) {
    if (kb.active) {
      try { kb.active.blur(); } catch (_) {}
    }
    kb.active = null;
  }

  // Scroll the active scrollable region by dy px. The DUI wheel native is
  // unreliable on this build, so Lua forwards wheel ticks as {type:'scroll'}
  // and we scroll here directly. Priority: open detail overlay → open modal →
  // the current page's content, then any list that actually overflows.
  function scrollActive(dy) {
    dy = Number(dy) || 0;
    const overlay = (detailOpen && document.getElementById('detail-body'))
                 || (modalOpen  && document.getElementById('modal-body'));
    if (overlay && overlay.scrollHeight > overlay.clientHeight) { overlay.scrollTop += dy; return; }
    const slot = document.getElementById('content-slot');
    if (slot && slot.scrollHeight > slot.clientHeight) { slot.scrollTop += dy; return; }
    for (const s of $$('.scroll-list, .scroll-list-sm, .detail-body, .modal-body')) {
      if (s.scrollHeight > s.clientHeight) { s.scrollTop += dy; return; }
    }
  }

  function showView(name) {
    state.view = name;
    $$('.view').forEach(v => v.classList.remove('active'));
    document.getElementById('view-' + name) && document.getElementById('view-' + name).classList.add('active');
    document.getElementById('cursor').style.display = (name === 'main') ? 'block' : 'none';
  }

  // OS cursor doesn't render on a DUI texture — draw our own that tracks
  // the synthetic mouse events from Lua's SendDuiMouseMove.
  document.addEventListener('mousemove', (e) => {
    const c = document.getElementById('cursor');
    // Divide by the DUI zoom: clientX/Y arrive in device px but `left` on this
    // fixed element is read in zoomed space, so without this the cursor moves
    // `zoom`× too fast and drifts off-screen.
    if (c) {
      const z = window.__duiZoom || 1;
      c.style.left = (e.clientX / z) + 'px';
      c.style.top  = (e.clientY / z) + 'px';
    }
  });

  // ----- Login animation ----------------------------------------------------
  function runLoginAnimation(payload) {
    showView('login');
    const officer = (payload && payload.officer) || {};
    const adapter = (payload && payload.adapter) || { label: '—', id: '—' };
    state.officer = officer;
    state.adapter = adapter;
    state.debug   = !!(payload && payload.debug);

    const initials = ((officer.firstName || '?')[0] + (officer.lastName || '?')[0]).toUpperCase();
    $('#login-avatar').textContent = initials;
    $('#login-name').textContent   = ((officer.firstName || '') + ' ' + (officer.lastName || '')).trim() || '—';
    $('#login-meta').textContent   = (officer.gradeLabel || 'Officer') + ' · Callsign ' + (officer.callsign || '—');

    // Adapter label — RP version says department info, debug shows tech detail
    $('#login-adapter-label').textContent = state.debug
      ? (adapter.id || adapter.label || '—')
      : 'LSPD secured network';

    $('#login-ring').style.strokeDashoffset = '578';
    requestAnimationFrame(() => { $('#login-ring').style.strokeDashoffset = '0'; });

    setTimeout(() => { $('#login-status').textContent = 'Identifying officer...'; }, 300);
    setTimeout(() => { $('#login-status').textContent = 'Loading clearance...'; }, 900);
    setTimeout(() => { $('#login-status').textContent = 'Welcome'; }, 1500);
    setTimeout(() => { $('#login-identity').style.opacity = '1'; }, 1500);
    setTimeout(() => openMain({ officer: officer, adapter: adapter, debug: state.debug }), 2500);
  }

  // ----- Main view ----------------------------------------------------------
  function openMain(payload) {
    if (payload) {
      if (payload.officer) state.officer = payload.officer;
      if (payload.adapter) state.adapter = payload.adapter;
      if (payload.debug != null) state.debug = !!payload.debug;
    }
    showView('main');
    renderShell();
    navigateTo(state.nav);
    fetchBookmarks();   // populate per-officer quick-access store
  }

  // Sidebar. Each feature page carries the capability it needs; a page is hidden
  // when the active adapter EXPLICITLY declares that capability false (capOff),
  // so the nav reflects what THIS adapter can actually back. Dashboard/Citizens/
  // Vehicles/Officers are core MDT and always shown.
  // `capOn` pages invert that: shown ONLY when the adapter explicitly declares
  // the capability true (enforcement pages — legacy adapters never declared
  // these keys, so omission must mean hidden, not shown).
  const NAV_ITEMS = [
    { group: 'Field Operations' },
    { id: 'dashboard', label: 'Dashboard' },
    { id: 'dispatch',  label: 'Dispatch', cap: 'dispatch' },
    { id: 'anpr',      label: 'ANPR',     capOn: 'anpr' },
    { group: 'Registries' },
    { id: 'citizens',   label: 'Citizens'   },
    { id: 'vehicles',   label: 'Vehicles'   },
    { id: 'weapons',    label: 'Weapons',    cap: 'weapons'    },
    { id: 'properties', label: 'Properties', cap: 'properties' },
    { group: 'Records & Reports' },
    { id: 'warrants',  label: 'Warrants',  cap: 'warrants'  },
    { id: 'bolos',     label: 'BOLOs',     cap: 'bolos'     },
    { id: 'incidents', label: 'Incidents', cap: 'incidents' },
    { id: 'evidence',  label: 'Evidence',  cap: 'evidence'  },
    { id: 'charges',   label: 'Charges',   cap: 'charges'   },
    { group: 'Enforcement' },
    { id: 'jail',    label: 'Jail',    capOn: 'jail'    },
    { id: 'anklets', label: 'Anklets', capOn: 'anklet'  },
    { id: 'impound', label: 'Impound', capOn: 'impound' },
    { group: 'Other' },
    { id: 'officers',      label: 'Officers'      },
    { id: 'announcements', label: 'Announcements', cap: 'announcements' },
    { id: 'cameras',       label: 'Cameras', cap: 'cameras' },
  ];

  function renderShell() {
    const sb = $('#sidebar');
    sb.innerHTML = '';
    sb.append(el('div', { style: 'display:flex; align-items:center; gap:8px; padding:0 8px 12px; margin-bottom:8px;' },
      el('div', { class: 'crest' }, '🛡'),
      el('div', { class: 'crest' }, '★'),
      el('div', { style: 'margin-left:auto; font-size:11px; font-weight:600; color:rgba(255,255,255,.8); letter-spacing:.05em;' }, 'MRPD'),
    ));

    // Keep only pages this adapter can back (capOff = explicitly false;
    // capOn = explicitly true), then drop any group header that ends up with
    // no visible items under it.
    const visible = NAV_ITEMS.filter(item =>
      !(item.cap && capOff(item.cap)) && !(item.capOn && !cap(item.capOn)));
    visible.forEach((item, i) => {
      if (item.group) {
        // only render the header if a real page follows before the next group
        const nextGroupIdx = visible.slice(i + 1).findIndex(n => n.group);
        const slice = nextGroupIdx === -1 ? visible.slice(i + 1) : visible.slice(i + 1, i + 1 + nextGroupIdx);
        if (!slice.some(n => !n.group)) return;   // empty group → skip header
        sb.appendChild(el('div', { class: 'nav-label' }, item.group));
      } else {
        sb.appendChild(el('div', {
          class: 'nav-item' + (state.nav === item.id ? ' active' : ''),
          onclick: () => navigateTo(item.id),
        }, item.label));
      }
    });

    // Debug-only adapter footer (hidden in RP mode)
    if (state.debug) {
      sb.append(el('div', { style: 'margin-top:auto; padding-top:12px;' },
        el('div', { class: 'nav-label' }, 'DEBUG · Adapter'),
        el('div', { class: 'mono', style: 'padding:8px 12px; font-size:10.5px; color:#8a92a4;' },
          (state.adapter && state.adapter.label) || '—'),
      ));
    } else {
      sb.append(el('div', { style: 'margin-top:auto;' }));  // push to bottom
    }

    const tb = $('#topbar');
    tb.innerHTML = '';
    const date = new Date();
    const timestr = date.toLocaleDateString() + ' · ' + date.toLocaleTimeString().slice(0, 5);
    tb.append(
      el('div', { class: 'flex items-center gap-3' },
        el('div', { style: 'font-size:11px; color:#5a6378; letter-spacing:.18em; text-transform:uppercase; white-space:nowrap;' }, 'Mission Row Police Dept · LSPD'),
        // Adapter badge ONLY in debug — it's meta info
        state.debug && el('span', { class: 'adapter-badge' }, 'ADAPTER · ' + ((state.adapter && state.adapter.id) || '—')),
        // BETA badge is NOT debug-gated: on an unverified adapter an empty page
        // may be our integration rather than their data, and an officer has no
        // other way to tell the difference.
        state.adapter && state.adapter.beta && el('span', {
          class: 'adapter-badge',
          style: 'color:#f0b429; border-color:rgba(240,180,41,.45); background:rgba(240,180,41,.08);',
          title: 'This backend integration is unverified. Some pages may be empty and some actions are hidden.',
        }, 'BETA · UNVERIFIED'),
      ),
      // Global cross-record search — only if the adapter backs it (lb doesn't)
      capOff('globalSearch') ? el('div', { style: 'flex:1;' }) : globalSearchBox(),
      el('div', { class: 'flex items-center gap-3' },
        el('span', { style: 'font-size:11px; color:#8a92a4; font-family:Consolas,monospace;' }, timestr),
        dutyToggle(),
        el('div', { class: 'avatar', style: 'background:linear-gradient(135deg,#3a4458,#1a2030);' },
          (((state.officer && state.officer.firstName) || '?')[0] + ((state.officer && state.officer.lastName) || '?')[0]).toUpperCase()),
        closeButton(),
      ),
    );
  }

  // Shared close-X button — exits the terminal session
  function closeButton() {
    return el('div', {
      class: 'topbar-close',
      title: 'Exit terminal (or press ESC)',
      onclick: () => callLua('exit', {}),
    }, '×');
  }

  // On/off-duty pill (reflects wasabi's duty registry) + click-to-toggle
  function dutyToggle() {
    const on = !!(state.officer && state.officer.onDuty);
    return el('div', {
      class: 'duty-toggle ' + (on ? 'duty-on' : 'duty-off'),
      title: 'Click to go ' + (on ? 'off' : 'on') + ' duty',
      onclick: () => toggleDuty(),
    },
      el('span', { class: 'duty-dot' }),
      on ? 'ON DUTY' : 'OFF DUTY',
    );
  }

  async function toggleDuty() {
    const want = !(state.officer && state.officer.onDuty);
    const data = await callLua('toggle-duty', { onDuty: want });
    if (!data || !data.ok) { toast(data && data.reason || 'duty change failed', 'error'); return; }
    state.officer = state.officer || {};
    state.officer.onDuty = !!data.onDuty;
    toast(data.onDuty ? 'You are now on duty' : 'You are now off duty', 'success');
    renderShell();
    navigateTo(state.nav);   // duty changes what loads — refresh the page (incl. leaving the off-duty screen)
  }

  function openSetCallsignModal() {
    const cur = (state.officer && state.officer.callsign && state.officer.callsign !== '—')
      ? state.officer.callsign : '';
    showModal({
      title: 'Set callsign', submitLabel: 'Save',
      fields: [{ id: 'callsign', label: 'Callsign', value: cur, placeholder: 'e.g., 1-A-12', mono: true }],
      submit: async (v) => {
        if (!v.callsign) return 'Callsign required';
        const res = await callWrite('set-callsign', { callsign: v.callsign }, 'Callsign set to ' + v.callsign);
        if (!res) { state.officer = state.officer || {}; state.officer.callsign = v.callsign; renderShell(); }
        return res;
      },
    });
  }

  // ----- Page header per nav -----------------------------------------------
  const TITLES = {
    dashboard:     ['Control Panel', null],   // subtitle built dynamically below
    dispatch:      ['Dispatch', 'Active calls & units'],
    citizens:      ['Citizens', 'Search records by name, CID, or phone number'],
    vehicles:      ['Vehicles', 'DMV records · flagged plates · impound roster'],
    weapons:       ['Weapons', 'View and manage registered weapons'],
    properties:    ['Properties', 'View and manage property registrations'],
    warrants:      ['Warrants', 'View and manage active warrants'],
    bolos:         ['BOLOs', 'Be On the Look Out alerts'],
    incidents:     ['Incidents', 'View and manage incident reports'],
    evidence:      ['Evidence', 'Manage case evidence and chain of custody'],
    charges:       ['Charges', 'Penal code — charge definitions, fines & sentences. Apply to people via Incidents & Warrants.'],
    officers:      ['Officers', 'LSPD roster grouped by grade'],
    announcements: ['Announcements', 'Department announcements'],
    cameras:       ['Cameras', 'CCTV camera system'],
    jail:          ['Jail', 'Inmate roster · sentences · remote release'],
    anklets:       ['Anklets', 'Tracking bands · live wearer locations'],
    impound:       ['Impound', 'Impounded vehicles · officer-gated release'],
    anpr:          ['ANPR', 'Speed cameras · automatic plate reads'],
  };

  function renderPageHead() {
    const ph = $('#page-head');
    ph.innerHTML = '';
    const t = TITLES[state.nav] || [state.nav, ''];
    let subtitle = t[1];
    if (state.nav === 'dashboard' && state.officer) {
      subtitle = (state.officer.gradeLabel || 'Officer') + ' ' +
                 (state.officer.firstName || '') + ' ' + (state.officer.lastName || '') +
                 ' · Callsign ' + (state.officer.callsign || '—');
    }
    ph.append(
      el('div', { class: 'topo' }),
      el('div', { class: 'relative' },
        el('h1', null, t[0]),
        el('p', null, subtitle || ''),
      ),
    );
  }

  async function navigateTo(navId) {
    if (typeof kbHide === 'function') kbHide();  // dismiss keyboard on nav
    // A sidebar nav is a context switch — close any open record/detail overlay
    // and form modal so we never leave a floating modal over a different page.
    if (typeof hideDetail === 'function' && detailOpen) hideDetail();
    if (typeof hideModal === 'function' && modalOpen) hideModal();
    state.nav = navId;
    $$('#sidebar .nav-item').forEach(n => n.classList.toggle('active', n.textContent === navId.charAt(0).toUpperCase() + navId.slice(1)));
    renderShell();  // refresh active state
    renderPageHead();

    const slot = $('#content-slot');
    slot.innerHTML = '<div style="text-align:center; color:#5a6378; font-size:12px; padding:48px;">Loading...</div>';

    if (VIEW_RENDERERS[navId]) {
      try { await VIEW_RENDERERS[navId](slot); }
      catch (e) { console.error('[MRPD] view render failed', navId, e); }
    } else {
      slot.innerHTML = '';
      slot.appendChild(el('div', { class: 'card', style: 'padding:48px; text-align:center;' },
        el('div', { style: 'font-size:18px; font-weight:600; margin-bottom:8px;' }, navId.charAt(0).toUpperCase() + navId.slice(1)),
        el('div', { style: 'font-size:12px; color:#8a92a4;' }, 'Section content coming soon.'),
      ));
    }
  }

  // ===========================================================================
  // FLEET KIOSK — single-view mode, no login, no nav
  // ===========================================================================

  async function openFleet(payload) {
    payload = payload || {};
    state.officer     = payload.officer || state.officer;
    state.debug       = !!payload.debug;
    state.garageIndex = payload.garageIndex || 1;
    showView('main');

    // Strip the normal nav/topbar — kiosks are public single-purpose
    const sb = $('#sidebar');
    sb.innerHTML = '';
    sb.append(el('div', { style: 'display:flex; align-items:center; gap:8px; padding:0 8px 12px;' },
      el('div', { class: 'crest' }, '🚓'),
      el('div', { style: 'margin-left:auto; font-size:11px; font-weight:600; color:rgba(255,255,255,.8); letter-spacing:.05em;' }, 'LSPD FLEET'),
    ));
    sb.append(el('div', { class: 'nav-label' }, 'Garage'),
      el('div', { class: 'mono', style: 'padding:8px 12px; font-size:10.5px; color:#8a92a4;' },
        'Spawn point #' + state.garageIndex));

    const tb = $('#topbar');
    tb.innerHTML = '';
    tb.append(
      el('div', { class: 'flex items-center gap-3' },
        el('div', { style: 'font-size:11px; color:#5a6378; letter-spacing:.18em; text-transform:uppercase;' },
          'LSPD Fleet Kiosk · Garage Spawn #' + state.garageIndex),
      ),
      el('div', { class: 'flex items-center gap-3' },
        state.officer ? el('span', { class: 'pill pill-blue mono' },
          (state.officer.callsign || '') + ' · ' + (state.officer.firstName || '?') + ' ' + (state.officer.lastName || '?')) : null,
        closeButton(),
      ),
    );

    const ph = $('#page-head');
    ph.innerHTML = '';
    ph.append(
      el('div', { class: 'topo' }),
      el('div', { class: 'relative' },
        el('h1', null, 'Vehicle Fleet'),
        el('p',  null, 'Pick a vehicle to deploy from this garage spawn point'),
      ),
    );

    const slot = $('#content-slot');
    slot.innerHTML = '<div style="text-align:center; color:#5a6378; font-size:12px; padding:48px;">Loading fleet...</div>';

    const data = await callLua('fleet-data', {});
    if (!data || !data.ok) {
      // "not supported by this adapter" is expected behaviour, not an error —
      // render it as a calm muted empty-state, not a red failure.
      slot.innerHTML = '<div class="card" style="padding:48px; text-align:center; color:#8a93a5;">'
        + (data && data.reason || 'Fleet data unavailable.') + '</div>';
      return;
    }
    state.data.fleet = data;
    renderFleet(slot, data);
  }

  function renderFleet(slot, data) {
    slot.innerHTML = '';
    const fleet = data.fleet || [];
    const grade = data.officerGrade;

    // Stats strip
    slot.appendChild(el('div', { class: 'grid grid-cols-3 gap-3 reveal' },
      statCard('Authorized', String(fleet.length), 'for grade ' + grade),
      statCard('Spawn point', '#' + state.garageIndex, 'this kiosk'),
      statCard('Grade', String(grade), 'your clearance'),
    ));

    // Vehicle grid
    if (fleet.length === 0) {
      slot.appendChild(el('div', { class: 'card mt-4', style: 'padding:48px; text-align:center; color:#5a6378;' },
        'No authorized vehicles for your grade'));
    } else {
      const grid = el('div', { class: 'grid grid-cols-3 gap-4 mt-4' });
      fleet.forEach(v => {
        // Backends that track PHYSICAL units (CDE) send availability counts and
        // a reason when a row cannot be deployed. Everyone else sends neither,
        // and renders exactly as before.
        const tracked  = v.total != null;
        const blocked  = !!v.unavailable || !v.model;
        const eyebrow  = v.rankReq ? (v.rankReq + '+')
                       : tracked   ? ((v.department || 'Fleet') + (v.station ? ' · ' + v.station : ''))
                       : ('Grade ' + v.gradeReq + '+');

        grid.appendChild(el('div', {
          class: 'card reveal',
          style: 'padding:18px;' + (blocked ? ' opacity:.45;' : ''),
        },
          el('div', { style: 'font-size:11px; letter-spacing:.14em; text-transform:uppercase; color:#5a6378; margin-bottom:6px;' },
            eyebrow),
          el('div', { style: 'font-size:17px; font-weight:600; margin-bottom:4px;' }, v.label),
          el('div', { class: 'mono', style: 'font-size:11px; color:#8a92a4; margin-bottom:6px;' },
            v.model || 'no spawn code'),
          tracked
            ? el('div', { style: 'font-size:11px; color:' + (v.available > 0 ? '#6ee7a8' : '#8a92a4') + '; margin-bottom:10px;' },
                v.available + ' of ' + v.total + ' available'
                + (v.odometerKm != null ? ' · ' + v.odometerKm + ' km' : ''))
            : el('div', { style: 'margin-bottom:8px;' }),
          blocked
            ? el('div', { style: 'font-size:11px; color:#8a92a4; text-align:center; padding:8px 0;' },
                v.unavailable || 'Unavailable')
            : el('div', { class: 'btn btn-primary',
                style: 'width:100%; justify-content:center;',
                onclick: () => fleetSpawn(v.model, v.label, v.vehicleId),
              }, 'Deploy'),
        ));
      });
      slot.appendChild(grid);
    }

    // Return current vehicle (always present, just disabled if not in one)
    slot.appendChild(el('div', { class: 'card reveal mt-4', style: 'padding:18px; display:flex; align-items:center; gap:14px;' },
      el('div', { style: 'flex:1;' },
        el('div', { style: 'font-size:14px; font-weight:600;' }, 'Return active vehicle'),
        el('div', { style: 'font-size:11px; color:#8a92a4; margin-top:2px;' },
          'Despawn your current police-issued vehicle (only works on POL-prefix plates)'),
      ),
      el('div', { class: 'btn btn-danger', onclick: () => fleetReturn() }, 'Return'),
    ));
  }

  async function fleetSpawn(model, label, vehicleId) {
    const data = await callLua('fleet-spawn', {
      model: model,
      garageIndex: state.garageIndex,
      vehicleId: vehicleId || null,   // set = check this unit out of the CAD first
    });
    if (!data || !data.ok) {
      toast(data && data.reason || 'spawn failed', 'error');
      return;
    }
    toast('Deployed ' + label + (data.plate ? ' (' + data.plate + ')' : ''), 'success');
    // fleet-spawn closed the terminal already (cop is warped into the car)
  }

  async function fleetReturn() {
    const data = await callLua('fleet-return', {});
    if (!data || !data.ok) {
      toast(data && data.reason || 'return failed', 'error');
      return;
    }
    const dist = data.distance != null ? (' · ' + data.distance + 'm') : '';
    const what = (data.model || 'vehicle') + (data.plate ? ' (' + data.plate + ')' : '');
    toast('Returned ' + what + dist + (data.note || ''), 'success');
  }

  // ===========================================================================
  // VIEW RENDERERS
  // ===========================================================================

  const VIEW_RENDERERS = {
    dashboard:     renderDashboard,
    dispatch:      renderDispatch,
    citizens:      renderCitizens,
    vehicles:      renderVehicles,
    weapons:       renderWeapons,
    properties:    renderProperties,
    warrants:      renderWarrants,
    bolos:         renderBolos,
    incidents:     renderIncidents,
    evidence:      renderEvidence,
    charges:       renderCharges,
    officers:      renderOfficers,
    announcements: renderAnnouncements,
    cameras:       renderCameras,
    jail:          renderJail,
    anklets:       renderAnklets,
    impound:       renderImpound,
    anpr:          renderAnpr,
  };

  // ----- Helper builders ---------------------------------------------------
  function statCard(label, value, hint, accent) {
    return el('div', { class: 'stat-card' },
      el('div', { class: 'lbl' }, label),
      el('div', { class: 'val', style: accent ? 'color:' + accent : null }, value != null ? String(value) : '—'),
      hint ? el('div', { class: 'sub' }, hint) : null,
    );
  }

  function dataSrc(text) {
    if (!state.debug) return null;
    return el('div', { class: 'data-src', style: 'margin-left:24px;' }, text);
  }

  function cardHead(title, badgeText, badgeClass, src) {
    return el('div', { class: 'card-head' },
      el('div', null,
        el('div', { class: 'title' }, title,
          badgeText ? el('span', { class: 'pill ' + (badgeClass || 'pill-ghost'), style: 'margin-left:6px; font-size:10px;' }, badgeText) : null,
        ),
        dataSrc(src),
      ),
    );
  }

  function emptyMsg(text) {
    return el('div', { style: 'padding:24px; text-align:center; font-size:12px; color:#5a6378;' }, text);
  }

  // ----- Dashboard ---------------------------------------------------------
  async function renderDashboard(slot) {
    const data = await callLua('dashboard', {});
    if (!data || !data.ok) {
      slot.innerHTML = '<div class="card" style="padding:48px; text-align:center; color:#ef4146;">Failed to load dashboard data.</div>';
      return;
    }
    state.data.dashboard = data;
    // Active calls come from the wasabi dispatch feed (qb 911 stream is gone).
    const dispRes = await callLua('dispatches', {});
    const calls = (dispRes && dispRes.ok && dispRes.results) || [];
    slot.innerHTML = '';

    // ----- Quick actions — only the ones this adapter can actually perform -----
    const quickActions = [
      capWrite('broadcast_911') ? qaCard('911 broadcast', 'Notify on-duty units', () => openBroadcastModal()) : null,
      capWrite('flag_plate')    ? qaCard('Flag plate',    'Flag a plate for attention', () => openFlagPlateModal()) : null,
      capWrite('set_callsign')  ? qaCard('Set callsign',  'Update your callsign',  () => openSetCallsignModal()) : null,
      capWrite('toggle_duty')   ? qaCard('Toggle duty',   'Go on / off duty',      () => toggleDuty()) : null,
    ].filter(Boolean);
    slot.appendChild(el('div', { class: 'grid grid-cols-4 gap-3 reveal' }, quickActions));

    // ----- 3-col grid (wasabi-only: jailed/radars/impound were qb-era, removed) -----
    slot.appendChild(el('div', { class: 'grid grid-cols-12 gap-4 mt-4' },
      // LEFT
      el('div', { class: 'col-span-4 space-y-4' },
        el('div', { class: 'grid grid-cols-2 gap-4 reveal' },
          statCard('On duty', data.onDutyCount, data.rosterCount + ' total roster', '#27d97d'),
          statCard('Active calls', String(calls.length), 'open dispatches', calls.length ? '#ef4146' : null),
        ),
        serviceOfficersCard(data.serviceOfficers),
        cap('cameras') ? camerasCard(data.cameras) : null,
      ),
      // MIDDLE
      el('div', { class: 'col-span-4 space-y-4' },
        flaggedCard(data.flagged),
      ),
      // RIGHT
      el('div', { class: 'col-span-4 space-y-4' },
        activeCallsCard(calls),
      ),
    ));
  }

  function qaCard(label, sub, onclick) {
    return el('div', {
      class: 'qa-card' + (onclick ? '' : ' btn-disabled'),
      onclick: onclick || null,
    },
      el('div', null,
        el('div', { class: 'label' }, label),
        el('div', { class: 'sub' }, sub),
      ),
      el('div', { class: 'qa-plus' }, '+'),
    );
  }

  function serviceOfficersCard(svc) {
    svc = svc || { atStation: [], patrolling: [] };
    const total = (svc.atStation.length || 0) + (svc.patrolling.length || 0);
    const card = el('div', { class: 'card reveal' },
      cardHead('Service officers', String(total), 'pill-ghost', 'on-duty roster'),
    );
    if (total === 0) { card.appendChild(emptyMsg('No officers currently on duty')); return card; }
    if (svc.atStation.length) {
      card.appendChild(el('div', { style: 'padding:12px 16px 4px; font-size:10px; letter-spacing:.14em; text-transform:uppercase; color:#5a6378;' }, 'At the station'));
      card.appendChild(officerRows(svc.atStation));
    }
    if (svc.patrolling.length) {
      card.appendChild(el('div', { style: 'padding:12px 16px 4px; font-size:10px; letter-spacing:.14em; text-transform:uppercase; color:#5a6378;' }, 'Patrolling'));
      card.appendChild(officerRows(svc.patrolling, true));
    }
    return card;
  }

  function officerRows(officers, showCallsign) {
    const wrap = el('div', { class: 'scroll-list-sm', style: 'padding:4px 0;' });
    officers.forEach(o => {
      const init = (((o.firstName || '?')[0]) + ((o.lastName || '?')[0])).toUpperCase();
      wrap.appendChild(el('div', {
        class: 'row',
        onclick: () => gotoCitizen(o.cid),
      },
        el('div', { class: 'avatar', style: 'background:#1e2a2e; color:#9ad7e3;' }, init,
          el('span', { class: 'dot' })),
        el('div', { style: 'flex:1;' },
          el('div', { style: 'font-size:13px; font-weight:500;' },
            (o.gradeLabel || '') + ' ' + (o.firstName || '') + ' ' + (o.lastName || '')),
          el('div', { class: 'mono', style: 'font-size:10.5px; color:#5a6378;' },
            'CID ',
            el('span', { class: 'copyable', 'data-copy': o.cid || '' }, o.cid || '—'),
            ' · ' + (o.callsign || 'no callsign')),
        ),
        showCallsign && o.callsign ? el('span', { class: 'pill pill-blue mono' }, o.callsign) : null,
      ));
    });
    return wrap;
  }

  function camerasCard(cams) {
    if (cams === null || cams === undefined || (Array.isArray(cams) && !cams.length)) {
      return el('div', { class: 'card reveal' },
        cardHead('Security cameras', '—', 'pill-ghost', 'camera list'),
        el('div', { style: 'padding:20px; text-align:center; font-size:12px; color:#5a6378;' },
          el('div', { style: 'font-weight:500; color:#8a92a4; margin-bottom:4px;' }, 'No cameras configured'),
          el('div', { style: 'font-size:10.5px;' }, 'Add cameras in your MDT and they appear here'),
        ),
      );
    }
    const card = el('div', { class: 'card reveal' },
      cardHead('Security cameras', String(cams.length), 'pill-ghost', 'camera list'),
    );
    const wrap = el('div', { class: 'scroll-list-sm', style: 'padding:4px 0;' });
    cams.forEach(c => {
      wrap.appendChild(el('div', {
        class: 'row',
        title: 'Click to view',
        onclick: () => viewCamera(c),
      },
        el('div', { style: 'width:30px; height:30px; border-radius:50%; background:#0f1620; display:flex; align-items:center; justify-content:center; font-size:14px;' }, '📹'),
        el('div', { style: 'flex:1; min-width:0;' },
          el('div', { style: 'font-size:13px; font-weight:500;' }, c.label || ('CAM ' + c.id)),
          el('div', { style: 'font-size:10.5px; color:#5a6378; overflow:hidden; text-overflow:ellipsis; white-space:nowrap;' }, c.location || ''),
        ),
        el('span', { class: 'pill pill-green' }, 'VIEW'),
      ));
    });
    card.appendChild(wrap);
    return card;
  }

  // ----- Cameras page (wasabi CCTV: list + live view) ----------------------
  const CAMERA_MODELS = [
    { value: 'prop_cctv_cam_01a', label: 'Standard CCTV' },
    { value: 'prop_cctv_cam_02a', label: 'Wall-mounted' },
    { value: 'prop_cctv_cam_03a', label: 'Dome' },
    { value: 'prop_cctv_cam_04a', label: 'Modern' },
    { value: 'prop_cctv_cam_06a', label: 'Outdoor' },
  ];

  // View a camera feed. Adapters that declare cameraClientSpectate hand off to
  // the police resource's own client spectator (it owns the feed/controls);
  // otherwise we replicate a scripted cam from coords/rotation (wasabi path).
  function viewCamera(c) {
    callLua('view-camera', { camera: c, pjSpectate: cap('cameraClientSpectate') });
  }

  async function renderCameras(slot) {
    const data = await callLua('cameras', {});
    slot.innerHTML = '';
    const cams = (data && data.ok && Array.isArray(data.results)) ? data.results : [];

    // Toolbar: count + add. Camera CRUD is wasabi-native — adapters with a
    // writes map opt in per action (p_mdt cameras are placed in-world).
    slot.appendChild(el('div', { style: 'display:flex; align-items:center; gap:12px;' },
      el('div', { class: 'stat-card', style: 'flex:none; min-width:170px;' },
        el('div', { class: 'lbl' }, 'Cameras'),
        el('div', { class: 'val' }, String(cams.length)),
        el('div', { class: 'sub' }, 'CCTV')),
      el('div', { style: 'flex:1;' }),
      capWrite('create_camera') ? el('div', { class: 'btn btn-primary', onclick: openCameraAddModal }, '+ Add camera') : null,
    ));

    const card = el('div', { class: 'card reveal mt-4' },
      cardHead('CCTV cameras', String(cams.length), cams.length ? 'pill-green' : 'pill-ghost', 'camera list'));
    if (!cams.length) {
      card.appendChild(emptyMsg(capWrite('create_camera')
        ? 'No cameras yet — “Add camera” to place one inside MRPD'
        : 'No cameras yet — CCTV units are placed in-world by your police resource'));
    } else {
      const wrap = el('div', { class: 'scroll-list', style: 'padding:4px 0;' });
      cams.forEach(c => wrap.appendChild(el('div', { class: 'row' },
        el('div', { style: 'width:34px; height:34px; border-radius:8px; background:#0f1620; display:flex; align-items:center; justify-content:center; font-size:16px; flex:none;' }, '📹'),
        el('div', { style: 'flex:1; min-width:0;' },
          el('div', { style: 'font-size:13px; font-weight:500;' }, c.label || ('CAM ' + c.id)),
          el('div', { style: 'font-size:10.5px; color:#5a6378; overflow:hidden; text-overflow:ellipsis; white-space:nowrap;' },
            (c.location || '—') + (Array.isArray(c.departments) && c.departments.length ? ' · ' + c.departments.join(', ') : '')),
        ),
        el('div', { class: 'btn btn-sm btn-primary', onclick: () => viewCamera(c) }, 'View'),
        capWrite('update_camera') ? el('div', { class: 'btn btn-sm btn-ghost', onclick: () => cameraMove(c) }, 'Move') : null,
        capWrite('update_camera') ? el('div', { class: 'btn btn-sm btn-ghost', onclick: () => openCameraEditModal(c) }, 'Edit') : null,
        capWrite('delete_camera') ? el('div', { class: 'btn btn-sm btn-danger', onclick: () => cameraDelete(c) }, 'Delete') : null,
      )));
      card.appendChild(wrap);
    }
    slot.appendChild(card);
  }

  function openCameraAddModal() {
    showModal({
      title: 'Add camera', submitLabel: 'Place in world',
      fields: [
        { id: 'name',     label: 'Camera name', placeholder: 'e.g. Cell Block' },
        { id: 'location', label: 'Location label', placeholder: 'e.g. MRPD — Holding' },
        { id: 'model',    label: 'Model', type: 'select', options: CAMERA_MODELS },
      ],
      submit: async (v) => {
        if (!v.name) return 'Camera name required';
        toast('Position the camera, then press Enter (W move · R rotate · LAlt snap)', 'info');
        const r = await callLua('camera-place', {
          name: v.name, location: v.location || 'Mission Row',
          model: v.model || 'prop_cctv_cam_01a', departments: ['police'],
        });
        if (r && r.ok) { toast('Camera placed', 'success'); navigateTo('cameras'); return null; }
        return (r && r.reason) || 'Placement failed';
      },
    });
  }

  function openCameraEditModal(c) {
    showModal({
      title: 'Edit camera', submitLabel: 'Save',
      fields: [
        { id: 'name',     label: 'Camera name', value: c.label || '' },
        { id: 'location', label: 'Location label', value: c.location || '' },
      ],
      submit: async (v) => {
        if (!v.name) return 'Camera name required';
        const res = await callWrite('camera-edit', { id: c.id, data: { name: v.name, location: v.location } }, 'Camera updated');
        if (!res) navigateTo('cameras');
        return res;
      },
    });
  }

  async function cameraMove(c) {
    toast('Reposition the camera, then press Enter', 'info');
    const r = await callLua('camera-move', { id: c.id, model: c.model, coords: c.coords });
    if (r && r.ok) { toast('Camera moved', 'success'); navigateTo('cameras'); }
    else toast((r && r.reason) || 'Move failed', 'error');
  }

  function cameraDelete(c) {
    showModal({
      title: 'Delete camera', submitLabel: 'Delete', danger: true,
      fields: [ { id: 'confirm', label: 'Type DELETE to confirm', placeholder: 'DELETE' } ],
      submit: async (v) => {
        if ((v.confirm || '').toUpperCase() !== 'DELETE') return 'Type DELETE to confirm';
        const res = await callWrite('camera-delete', { id: c.id }, 'Camera deleted');
        if (!res) navigateTo('cameras');
        return res;
      },
    });
  }

  // ===========================================================================
  // ENFORCEMENT PAGES — Jail / Anklets / Impound / ANPR
  // ===========================================================================
  // Backed by p_policejob-style adapters. Nav entries are capOn-gated (page
  // appears only when the adapter explicitly claims the capability); action
  // buttons additionally gate on capabilities.writes (capWrite).
  // ===========================================================================

  async function renderJail(slot) {
    const data = await callLua('jailed', {});
    slot.innerHTML = '';
    const rows = (data && data.ok && Array.isArray(data.results)) ? data.results : [];
    const lifers = rows.filter(r => r.isLife).length;

    slot.appendChild(el('div', { class: 'grid grid-cols-3 gap-3 reveal' },
      statCard('Inmates', String(rows.length), 'currently jailed'),
      statCard('Timed sentences', String(rows.length - lifers), 'auto-release'),
      statCard('Life sentences', String(lifers), lifers ? 'no release timer' : '—', lifers ? '#ef4146' : null),
    ));

    const card = el('div', { class: 'card reveal mt-4' },
      cardHead('Jail roster', String(rows.length), rows.length ? 'pill-red' : 'pill-green', 'jail roster'));
    if (!rows.length) {
      card.appendChild(emptyMsg('No one is in jail'));
    } else {
      const wrap = el('div', { class: 'scroll-list', style: 'padding:4px 0;' });
      rows.forEach(r => {
        const name = ((r.firstName || '') + ' ' + (r.lastName || '')).trim() || r.cid || '?';
        wrap.appendChild(el('div', { class: 'row', onclick: () => gotoCitizen(r.cid) },
          el('div', { class: 'rap-ic', style: 'background:#2e1e1f;' }, '🔒'),
          el('div', { style: 'flex:1; min-width:0;' },
            el('div', { style: 'font-size:13px; font-weight:500;' }, name),
            el('div', { style: 'font-size:10.5px; color:#5a6378; overflow:hidden; text-overflow:ellipsis; white-space:nowrap;' },
              (r.reason || 'no reason recorded')
              + (r.jailedBy ? ' · by ' + r.jailedBy : '')
              + (r.cellId != null ? ' · cell ' + r.cellId : '')
              + (fmtAgo(r.jailedAt) ? ' · ' + fmtAgo(r.jailedAt) : '')),
          ),
          r.isLife ? el('span', { class: 'pill pill-red' }, 'LIFE')
                   : el('span', { class: 'pill pill-amber' }, (r.minutesLeft || 0) + 'm left'),
          capWrite('unjail_citizen') ? el('div', { class: 'btn btn-sm btn-primary',
            onclick: async (ev) => {
              ev.stopPropagation();
              const res = await callWrite('unjail', { cid: r.cid }, 'Released from jail');
              if (!res) navigateTo('jail'); else toast(res, 'error');
            } }, 'Release') : null,
        ));
      });
      card.appendChild(wrap);
    }
    slot.appendChild(card);
  }

  function openJailModal(cid) {
    showModal({
      title: 'Jail citizen', submitLabel: 'Jail', danger: true,
      fields: [
        { id: 'minutes', label: 'Sentence (minutes)', placeholder: 'e.g. 15', mono: true },
        { id: 'reason',  label: 'Reason', placeholder: 'Charges / reason' },
      ],
      submit: async (v) => {
        const mins = parseInt(v.minutes, 10);
        if (!mins || mins < 1) return 'Sentence must be at least 1 minute';
        if (!v.reason) return 'Reason required';
        const res = await callWrite('jail', { cid: cid, minutes: mins, reason: v.reason },
          'Citizen jailed for ' + mins + 'm');
        if (!res) refreshAfterWrite();
        return res;
      },
    });
  }

  async function renderAnklets(slot) {
    const data = await callLua('band-wearers', {});
    slot.innerHTML = '';
    const rows = (data && data.ok && Array.isArray(data.results)) ? data.results : [];
    const online = rows.filter(w => w.online).length;

    slot.appendChild(el('div', { style: 'display:flex; align-items:center; gap:12px;' },
      el('div', { class: 'stat-card', style: 'flex:none; min-width:170px;' },
        el('div', { class: 'lbl' }, 'Active bands'),
        el('div', { class: 'val' }, String(rows.length)),
        el('div', { class: 'sub' }, online + ' wearer' + (online === 1 ? '' : 's') + ' online')),
      el('div', { style: 'flex:1;' }),
      capWrite('band_add')
        ? el('div', { class: 'btn btn-primary', onclick: () => openAttachBandModal() }, '+ Attach band') : null,
    ));

    const card = el('div', { class: 'card reveal mt-4' },
      cardHead('Tracking bands', String(rows.length), rows.length ? 'pill-amber' : 'pill-ghost', 'band wearers'));
    if (!rows.length) {
      card.appendChild(emptyMsg('No active tracking bands'));
    } else {
      const wrap = el('div', { class: 'scroll-list', style: 'padding:4px 0;' });
      rows.forEach(w => {
        const c = w.coords || {};
        wrap.appendChild(el('div', { class: 'row', onclick: () => gotoCitizen(w.cid) },
          el('div', { class: 'rap-ic', style: 'background:#2a2416;' }, '📡'),
          el('div', { style: 'flex:1; min-width:0;' },
            el('div', { style: 'font-size:13px; font-weight:500;' }, w.name || w.cid || '?'),
            el('div', { class: 'mono', style: 'font-size:10.5px; color:#5a6378;' },
              (w.cid || '?') + (c.x != null ? (' · ' + Math.round(c.x) + ', ' + Math.round(c.y)) : ' · no signal')),
          ),
          w.online ? el('span', { class: 'pill pill-green' }, 'ONLINE')
                   : el('span', { class: 'pill pill-ghost' }, 'OFFLINE'),
          (c.x != null) ? el('div', { class: 'btn btn-sm btn-primary',
            onclick: (ev) => {
              ev.stopPropagation();
              callLua('set-waypoint', { x: c.x, y: c.y });
              toast('GPS set to ' + (w.name || w.cid), 'success');
            } }, 'Track') : null,
          capWrite('band_remove') ? el('div', { class: 'btn btn-sm btn-danger',
            onclick: async (ev) => {
              ev.stopPropagation();
              const res = await callWrite('band-remove', { cid: w.cid }, 'Tracking band removed');
              if (!res) navigateTo('anklets'); else toast(res, 'error');
            } }, 'Remove') : null,
        ));
      });
      card.appendChild(wrap);
    }
    slot.appendChild(card);
  }

  function openAttachBandModal(cid) {
    showModal({
      title: 'Attach tracking band', submitLabel: 'Attach',
      fields: [{ id: 'cid', label: 'Citizen ID', value: (typeof cid === 'string' ? cid : ''),
                 placeholder: 'e.g. ABC12345', mono: true }],
      submit: async (v) => {
        if (!v.cid) return 'Citizen ID required';
        const res = await callWrite('band-add', { cid: v.cid.trim() }, 'Tracking band attached');
        if (!res && state.nav === 'anklets') navigateTo('anklets');
        return res;
      },
    });
  }

  async function renderImpound(slot) {
    const data = await callLua('impound', {});
    slot.innerHTML = '';
    const rows = (data && data.ok && Array.isArray(data.results)) ? data.results : [];
    const fees = rows.reduce((s, r) => s + (Number(r.price) || 0), 0);

    slot.appendChild(el('div', { class: 'grid grid-cols-2 gap-3 reveal' },
      statCard('Impounded', String(rows.length), 'vehicles in the lot'),
      statCard('Release fees', '$' + fees, 'combined outstanding'),
    ));

    const card = el('div', { class: 'card reveal mt-4' },
      cardHead('Impound lot', String(rows.length), rows.length ? 'pill-amber' : 'pill-green', 'impound roster'));
    if (!rows.length) {
      card.appendChild(emptyMsg('The impound lot is empty'));
    } else {
      const wrap = el('div', { class: 'scroll-list', style: 'padding:4px 0;' });
      rows.forEach(r => {
        wrap.appendChild(el('div', { class: 'row', onclick: () => gotoVehicle(r.plate) },
          el('div', { class: 'plate-badge copyable', 'data-copy': r.plate || '' }, r.plate || '???'),
          el('div', { style: 'flex:1; min-width:0;' },
            el('div', { style: 'font-size:13px; font-weight:500;' },
              (r.model || '?') + (r.reason ? ' · ' + r.reason : '')),
            el('div', { style: 'font-size:10.5px; color:#5a6378; overflow:hidden; text-overflow:ellipsis; white-space:nowrap;' },
              (r.location || '—') + (r.officer ? ' · by ' + r.officer : '')
              + (fmtAgo(r.at) ? ' · ' + fmtAgo(r.at) : '')),
          ),
          (r.price != null) ? el('span', { class: 'pill pill-amber' }, '$' + r.price) : null,
          capWrite('release_impound') ? el('div', { class: 'btn btn-sm btn-primary',
            onclick: async (ev) => {
              ev.stopPropagation();
              const res = await callWrite('release-impound', { plate: r.plate }, 'Vehicle released');
              if (!res) navigateTo('impound'); else toast(res, 'error');
            } }, 'Release') : null,
        ));
      });
      card.appendChild(wrap);
    }
    slot.appendChild(card);
  }

  async function renderAnpr(slot) {
    const data = await callLua('anpr', {});
    slot.innerHTML = '';
    const radars = (data && data.ok && Array.isArray(data.radars)) ? data.radars : [];
    const hits   = (data && data.ok && Array.isArray(data.hits))   ? data.hits   : [];

    slot.appendChild(el('div', { class: 'grid grid-cols-2 gap-3 reveal' },
      statCard('Speed cameras', String(radars.length), 'deployed in-world'),
      statCard('Plate reads', String(hits.length), 'on record'),
    ));

    const card = el('div', { class: 'card reveal mt-4' },
      cardHead('Radar hits', String(hits.length), hits.length ? 'pill-blue' : 'pill-ghost', 'speed-cam log'));
    if (!hits.length) {
      card.appendChild(emptyMsg(radars.length
        ? 'No radar hits yet — they appear here live as vehicles pass a camera'
        : 'No speed cameras deployed — they are placed in-world by your police resource'));
    } else {
      const wrap = el('div', { class: 'scroll-list', style: 'padding:4px 0;' });
      hits.forEach(h => {
        // field names are defensive — radar-hit rows vary by backing resource
        const speed = (h.speed != null) ? Math.round(Number(h.speed)) : null;
        const limit = (h.limit != null) ? h.limit : h.speedLimit;
        const when  = h.time || h.timeUnix || h.timestamp;
        const camLabel = h.camLabel || ((h.camId != null) ? ('Cam ' + h.camId) : 'Cam ?');
        const driver = h.driver || h.driverName;
        wrap.appendChild(el('div', { class: 'row', onclick: () => gotoVehicle(h.plate) },
          el('div', { class: 'plate-badge copyable', 'data-copy': h.plate || '' }, h.plate || '???'),
          el('div', { style: 'flex:1; min-width:0;' },
            el('div', { style: 'font-size:13px; font-weight:500;' },
              camLabel + (driver ? ' · ' + driver : '')),
            el('div', { style: 'font-size:10.5px; color:#5a6378;' },
              (fmtDate(when) || '—') + (h.fine != null ? ' · fine $' + h.fine : '')),
          ),
          (speed != null) ? el('span', { class: 'pill pill-red' },
            speed + (limit != null ? ' / ' + limit : '')) : null,
        ));
      });
      card.appendChild(wrap);
    }
    slot.appendChild(card);
  }

  function flaggedCard(flagged) {
    flagged = flagged || [];
    const card = el('div', { class: 'card reveal' },
      cardHead('Flagged plates', String(flagged.length), 'pill-red', 'flagged plates'),
    );
    if (!flagged.length) { card.appendChild(emptyMsg('No flagged plates')); return card; }
    const wrap = el('div', { class: 'scroll-list-sm', style: 'padding:4px 0;' });
    flagged.forEach(p => {
      wrap.appendChild(el('div', {
        class: 'row',
        onclick: () => gotoVehicle(p.plate),
      },
        el('div', { class: 'plate-badge copyable', 'data-copy': p.plate || '' }, p.plate || '???'),
        el('div', { style: 'flex:1; min-width:0;' },
          el('div', { style: 'font-size:13px; font-weight:500;' }, (p.model || '?') + (p.ownerName ? ' · ' + p.ownerName : '')),
          el('div', { style: 'font-size:10.5px; color:#ef4146; font-weight:500;' }, p.reason || ''),
        ),
        el('div', { class: 'btn btn-sm btn-danger',
          onclick: (ev) => { ev.stopPropagation(); quickUnflag(p.plate); },
        }, 'Unflag'),
      ));
    });
    card.appendChild(wrap);
    return card;
  }

  // Active calls = wasabi dispatch feed (replaces the old qb 911 live stream).
  function activeCallsCard(calls) {
    calls = calls || [];
    const card = el('div', { class: 'card reveal' },
      cardHead('Active calls', String(calls.length), calls.length ? 'pill-red' : 'pill-ghost', 'dispatch feed'),
    );
    if (!calls.length) { card.appendChild(emptyMsg('No active calls')); return card; }
    const wrap = el('div', { class: 'scroll-list-sm', style: 'padding:4px 0;' });
    calls.slice(0, 10).forEach(d => {
      wrap.appendChild(el('div', { class: 'row', onclick: () => openDispatchDetail(d) },
        el('div', { style: 'width:30px; height:30px; border-radius:50%; background:#2e1e1f; display:flex; align-items:center; justify-content:center; font-size:14px;' }, '🚨'),
        el('div', { style: 'flex:1; min-width:0;' },
          el('div', { style: 'font-size:13px; font-weight:500; overflow:hidden; text-overflow:ellipsis; white-space:nowrap;' }, d.title || d.type || 'Call'),
          el('div', { style: 'font-size:10.5px; color:#5a6378;' }, (d.location || '') + (d.created_at ? ' · ' + fmtAgo(d.created_at) : '')),
        ),
        el('span', { class: 'pill pill-red' }, d.status ? prettyStatus(d.status) : 'ACTIVE'),
      ));
    });
    card.appendChild(wrap);
    return card;
  }

  // ===========================================================================
  // CITIZENS — search records + detail panel
  // ===========================================================================

  let citSearchTimer = null;

  async function renderCitizens(slot) {
    slot.innerHTML = '';
    state.data.citizen = null;

    // Toolbar: prominent search + register button (records open as modals now,
    // so the whole width is usable instead of a half-empty detail pane).
    slot.appendChild(el('div', { style: 'display:flex; gap:12px; align-items:center;' },
      el('input', {
        type: 'text',
        id: 'cit-search',
        placeholder: 'Search people by name, CID, or phone…',
        autocomplete: 'off',
        'data-kb-label': 'Search records',
        style: 'flex:1; font-size:14px; padding:12px 14px;',
      }),
      capWrite('create_citizen') ? el('div', { class: 'btn btn-primary', style: 'white-space:nowrap;',
        onclick: openCreateCitizen }, '+ Register citizen') : null,
    ));

    // Quick-access (bookmarks + recents) shown when idle; results when searching.
    slot.appendChild(el('div', { id: 'cit-quick', style: 'margin-top:16px;' }));
    slot.appendChild(el('div', { id: 'cit-results', style: 'margin-top:16px;' }));

    renderCitQuick();

    const input = document.getElementById('cit-search');
    input.addEventListener('input', () => {
      if (citSearchTimer) clearTimeout(citSearchTimer);
      const q = input.value.trim();
      citSearchTimer = setTimeout(() => citDoSearch(q), 220);
    });
  }

  // Quick-access panel: bookmarks + recently-viewed (any record type).
  function renderCitQuick() {
    const quick = document.getElementById('cit-quick');
    if (!quick) return;
    quick.style.display = '';
    quick.innerHTML = '';
    quick.appendChild(el('div', { class: 'grid grid-cols-2 gap-4' },
      quickCard('Bookmarks', state.bookmarks, 'No bookmarks yet — open any record and tap ☆ to pin it here'),
      quickCard('Recently viewed', state.recents, 'Records you open will show up here'),
    ));
  }

  function quickCard(title, items, emptyText) {
    items = items || [];
    const card = el('div', { class: 'card' },
      el('div', { class: 'card-head' },
        el('div', { class: 'title' }, title,
          el('span', { class: 'pill pill-ghost', style: 'margin-left:6px; font-size:10px;' }, String(items.length)))));
    if (!items.length) {
      card.appendChild(el('div', { style: 'padding:28px 16px; text-align:center; color:#5a6378; font-size:12px;' }, emptyText));
      return card;
    }
    const wrap = el('div', { class: 'scroll-list', style: 'padding:4px 0;' });
    items.forEach(b => wrap.appendChild(el('div', { class: 'row', onclick: () => openEntity(b.type, b.id) },
      el('span', { style: 'width:30px; height:30px; border-radius:8px; background:#1a1f2c; display:flex; align-items:center; justify-content:center; font-size:15px; flex:none;' }, bmIcon(b.type)),
      el('div', { style: 'flex:1; min-width:0;' },
        el('div', { style: 'font-size:13px; font-weight:500; overflow:hidden; text-overflow:ellipsis; white-space:nowrap;' }, b.label || (b.type + ' ' + b.id)),
        b.sub ? el('div', { class: 'mono', style: 'font-size:10.5px; color:#5a6378;' }, b.sub) : null),
      el('span', { class: 'pill pill-ghost', style: 'font-size:9px; flex:none;' }, (b.type || '').toUpperCase()),
    )));
    card.appendChild(wrap);
    return card;
  }

  async function citDoSearch(query) {
    const wrap  = document.getElementById('cit-results');
    const quick = document.getElementById('cit-quick');
    if (!wrap) return;
    if (!query || query.length < 2) {
      wrap.innerHTML = '';
      if (quick) quick.style.display = '';          // back to quick-access
      return;
    }
    if (quick) quick.style.display = 'none';         // hide quick-access while searching
    wrap.innerHTML = '<div class="card" style="padding:24px; text-align:center; color:#5a6378; font-size:12px;">Searching…</div>';
    const data = await callLua('search-citizen', { query: query });
    if (!data || !data.ok) {
      wrap.innerHTML = '<div class="card" style="padding:24px; text-align:center; color:#ef4146; font-size:12px;">Search failed</div>';
      return;
    }
    citRenderResults(data.results || []);
  }

  function citRenderResults(results) {
    const wrap = document.getElementById('cit-results');
    wrap.innerHTML = '';
    if (results.length === 0) {
      wrap.appendChild(el('div', { class: 'card', style: 'padding:24px; text-align:center; color:#5a6378; font-size:12px;' },
        'No matches'));
      return;
    }
    const card = el('div', { class: 'card scroll-list' });
    results.forEach(r => {
      const init = (((r.firstName || '?')[0]) + ((r.lastName || '?')[0])).toUpperCase();
      card.appendChild(el('div', {
        class: 'row',
        onclick: () => citLoadDetail(r.cid),
      },
        el('div', { class: 'avatar', style: 'background:#1f2840; color:#9bb0d0;' }, init,
          r.online ? el('span', { class: 'dot' }) : null),
        el('div', { style: 'flex:1; min-width:0;' },
          el('div', { style: 'font-size:13px; font-weight:500;' },
            ((r.firstName || '') + ' ' + (r.lastName || '')).trim() || '—'),
          el('div', { class: 'mono', style: 'font-size:10.5px; color:#5a6378;' },
            'CID ',
            el('span', { class: 'copyable', 'data-copy': r.cid || '' }, r.cid || '—'),
            r.phone ? ' · ' + r.phone : ''),
        ),
        r.online ? el('span', { class: 'pill pill-green' }, 'ONLINE') : null,
      ));
    });
    wrap.appendChild(card);
  }

  // Open a citizen as a stacked detail modal (cross-link target AND page click).
  async function openCitizenDetail(arg) {
    // Always fetch the FULL record by cid — list/search objects are partial
    // (no owned vehicles / warrants / properties), which would render empty.
    const cid = (arg && typeof arg === 'object') ? (arg.cid || arg.identifier) : arg;
    if (!cid) { toast('Record not found', 'error'); return; }
    const data = await callLua('citizen', { cid: cid });
    if (!data || !data.ok || !data.citizen) { toast('Record not found', 'error'); return; }
    const c = data.citizen;
    state.data.citizen = c;
    const fullName0 = ((c.firstName || '') + ' ' + (c.lastName || '')).trim() || 'Citizen';
    const bm = { type: 'citizen', id: c.cid, label: fullName0, sub: 'CID ' + (c.cid || '—') };
    pushRecent(bm);
    showDetail({ title: fullName0, bookmark: bm, sections: buildCitizenSections(c) });
  }
  const citLoadDetail = openCitizenDetail;   // page rows + refresh reuse the modal

  // Build the citizen record as an array of cards (hosted in the detail modal).
  function buildCitizenSections(c) {
    const out = [];
    const init     = (((c.firstName || '?')[0]) + ((c.lastName || '?')[0])).toUpperCase();
    const fullName = ((c.firstName || '') + ' ' + (c.lastName || '')).trim() || '—';

    // ----- Identity header -----
    out.push(el('div', { class: 'card reveal', style: 'padding:22px;' },
      el('div', { style: 'display:flex; align-items:center; gap:18px;' },
        avatarBox(c.avatar, c.photos, init, 72),
        el('div', { style: 'flex:1; min-width:0;' },
          el('div', { style: 'font-size:24px; font-weight:600; letter-spacing:-.01em;' }, fullName),
          el('div', { class: 'mono', style: 'font-size:12px; color:#5a6378; margin-top:4px;' },
            'CID ',
            el('span', { class: 'copyable', 'data-copy': c.cid || '' }, c.cid || '—'),
            ' · ' + (c.gender || '—') +
            ' · DOB ' + (c.dob || '—') + (c.age != null ? ' (' + c.age + ' yo)' : '')),
          el('div', { style: 'margin-top:10px; display:flex; gap:6px; flex-wrap:wrap;' },
            c.online ? el('span', { class: 'pill pill-green' }, 'ONLINE')
                     : el('span', { class: 'pill pill-ghost' }, 'OFFLINE'),
            c.jobIsLEO    ? el('span', { class: 'pill pill-blue' }, 'LSPD')              : null,
            c.jailMinutes > 0 ? el('span', { class: 'pill pill-red' },
                              'INCARCERATED · ' + c.jailMinutes + 'm left')              : null,
            c.hasRecord   ? el('span', { class: 'pill pill-red' }, 'PRIOR RECORD')       : null,
            c.tracker     ? el('span', { class: 'pill pill-amber' }, 'ANKLET ACTIVE')    : null,
            c.hasFingerprint ? el('span', { class: 'pill pill-ghost' }, 'PRINTS ON FILE'): null,
            c.ishandcuffed ? el('span', { class: 'pill pill-amber' }, 'CUFFED')          : null,
            c.isdead      ? el('span', { class: 'pill pill-red' }, 'DECEASED')           : null,
          ),
          // ----- Action bar (only adapter-supported actions — wasabi hides these) -----
          // Enforcement actions double-gate: cap (adapter backs the system) AND
          // capWrite (adapter backs the action) — legacy adapters without a
          // writes map never see them because their caps are false/absent.
          (cap('fines') || cap('licenses') || cap('jail') || cap('anklet') || cap('cuffAdmin')) ? el('div', { class: 'action-bar' },
            cap('fines') ? el('div', { class: 'btn btn-sm btn-ghost',
              onclick: () => openIssueFineModal(c.cid) }, 'Issue fine') : null,
            cap('licenses') ? el('div', { class: 'btn btn-sm btn-ghost',
              onclick: () => openLicenseModal(c.cid, c.licenses || {}) }, 'Manage licenses') : null,
            (cap('jail') && capWrite('jail_citizen') && c.online && !(c.jailMinutes > 0)) ? el('div', { class: 'btn btn-sm btn-danger',
              onclick: () => openJailModal(c.cid) }, 'Jail') : null,
            (cap('jail') && capWrite('unjail_citizen') && c.jailMinutes > 0) ? el('div', { class: 'btn btn-sm btn-primary',
              onclick: async () => {
                const res = await callWrite('unjail', { cid: c.cid }, 'Released from jail');
                if (!res) refreshAfterWrite(); else toast(res, 'error');
              } }, 'Release from jail') : null,
            (cap('anklet') && capWrite('band_add') && c.online && !c.tracker) ? el('div', { class: 'btn btn-sm btn-ghost',
              onclick: async () => {
                const res = await callWrite('band-add', { cid: c.cid }, 'Tracking band attached');
                if (!res) refreshAfterWrite(); else toast(res, 'error');
              } }, 'Attach band') : null,
            (cap('anklet') && capWrite('band_remove') && c.tracker) ? el('div', { class: 'btn btn-sm btn-ghost',
              onclick: async () => {
                const res = await callWrite('band-remove', { cid: c.cid }, 'Tracking band removed');
                if (!res) refreshAfterWrite(); else toast(res, 'error');
              } }, 'Remove band') : null,
            (cap('cuffAdmin') && capWrite('clear_cuffs') && c.ishandcuffed) ? el('div', { class: 'btn btn-sm btn-ghost',
              onclick: async () => {
                const res = await callWrite('clear-cuffs', { cid: c.cid }, 'Cuff state cleared');
                if (!res) refreshAfterWrite(); else toast(res, 'error');
              } }, 'Clear cuffs') : null,
          ) : null,
        ),
      ),
    ));

    // ----- Contact + Employment (two-col) -----
    out.push(el('div', { class: 'grid grid-cols-2 gap-4 mt-4' },
      el('div', { class: 'card reveal' },
        el('div', { class: 'card-head' }, el('div', { class: 'title' }, 'Contact')),
        el('div', { style: 'padding:14px 16px;' },
          citInfoRow('Phone',       c.phone || '—'),
          citInfoRow('Nationality', c.nationality || '—'),
          citInfoRow('Last area',   c.lastArea || '—'),
        ),
      ),
      el('div', { class: 'card reveal' },
        el('div', { class: 'card-head' }, el('div', { class: 'title' }, 'Employment')),
        el('div', { style: 'padding:14px 16px;' },
          citInfoRow('Job',     c.jobLabel || c.jobName || '—'),
          citInfoRow('Grade',   c.jobGradeLabel || (c.jobGrade != null ? ('Grade ' + c.jobGrade) : '—')),
          citInfoRow('On duty', c.jobOnDuty ? 'Yes' : 'No'),
        ),
      ),
    ));

    // ----- Registered vehicles -----
    // ----- Owned assets (vehicles / properties / weapons by owner_id) -----
    const vehicles = Array.isArray(c.vehicles) ? c.vehicles : Object.values(c.vehicles || {});
    const vCard = el('div', { class: 'card reveal mt-4' },
      el('div', { class: 'card-head' },
        el('div', { class: 'title' }, 'Owned vehicles',
          el('span', { class: 'pill pill-ghost', style: 'margin-left:6px; font-size:10px;' }, String(vehicles.length)))));
    if (!vehicles.length) {
      vCard.appendChild(el('div', { style: 'padding:20px; text-align:center; color:#5a6378; font-size:12px;' }, 'No registered vehicles'));
    } else {
      const wrap = el('div', { class: 'scroll-list-sm', style: 'padding:4px 0;' });
      vehicles.forEach(v => wrap.appendChild(el('div', { class: 'row', onclick: () => openEntity('vehicle', v.plate) },
        el('div', { class: 'plate-badge copyable', 'data-copy': v.plate || '' }, v.plate || '???'),
        el('div', { style: 'flex:1; min-width:0;' },
          el('div', { style: 'font-size:13px; font-weight:500;' }, v.vehicle || '?')))));
      vCard.appendChild(wrap);
    }
    out.push(vCard);

    // Owned properties — when the adapter has a property registry OR the
    // profile itself carries housing rows (p_mdt: {name, location, id}).
    // Row click opens the detail only when the adapter backs one.
    if (cap('properties') || (Array.isArray(c.properties) && c.properties.length)) {
      out.push(ownedAssetCard('Owned properties', c.properties,
        p => ({ label: p.address || p.name || 'Property', sub: p.type || p.location || '',
                onclick: capOff('propertyDetail') ? null : () => openEntity('property', p.id) }),
        'No properties registered'));
    }
    if (cap('weapons')) {
      out.push(ownedAssetCard('Owned weapons', c.ownedWeapons,
        w => ({ label: w.type || 'Weapon', sub: 'SN ' + (w.serial || '—'), onclick: () => openWeaponDetail(w.id) }),
        'No weapons registered'));
    }

    // ----- Police record (warrants + incidents — already fetched, now shown) -----
    out.push(citRapSheet(c.warrants || [], c.incidents || []));

    // ----- Notes -----
    out.push(el('div', { class: 'card reveal mt-4', style: 'padding:16px;' },
      notesSection('citizen', c.cid)));

    // ----- Licenses (only when the adapter actually tracks them) -----
    if (cap('licenses')) {
      const lic = c.licenses || {};
      out.push(el('div', { class: 'card reveal mt-4' },
        el('div', { class: 'card-head' }, el('div', { class: 'title' }, 'Licenses')),
        el('div', { style: 'padding:16px; display:flex; gap:10px; flex-wrap:wrap;' },
          citLicChip('Driver',   lic.driver),
          citLicChip('Weapon',   lic.weapon),
          citLicChip('Business', lic.business),
        ),
      ));
    }
    return out;
  }

  // Rap sheet card: clickable warrants + incidents (each opens its detail overlay)
  function citRapSheet(warrants, incidents) {
    warrants  = Array.isArray(warrants)  ? warrants  : Object.values(warrants  || {});
    incidents = Array.isArray(incidents) ? incidents : Object.values(incidents || {});
    const dirty = warrants.length || incidents.length;
    const card = el('div', { class: 'card reveal mt-4' },
      el('div', { class: 'card-head' },
        el('div', { class: 'title' }, 'Police record',
          el('span', { class: 'pill ' + (dirty ? 'pill-red' : 'pill-green'), style: 'margin-left:6px; font-size:10px;' },
            warrants.length + ' warrant' + (warrants.length === 1 ? '' : 's') + ' · '
            + incidents.length + ' incident' + (incidents.length === 1 ? '' : 's'))),
      ),
    );
    const body = el('div', { style: 'padding:4px 0;' });
    if (!dirty) {
      body.appendChild(el('div', { style: 'padding:20px; text-align:center; color:#27d97d; font-size:12px;' },
        'Clean record — no warrants or incidents'));
    } else {
      warrants.forEach(w => {
        const sb = statusBadgeObj(w.status);
        body.appendChild(el('div', { class: 'row', onclick: () => openWarrantDetail(w) },
          el('div', { class: 'rap-ic', style: 'background:#2e1e1f;' }, '📛'),
          el('div', { style: 'flex:1; min-width:0;' },
            el('div', { style: 'font-size:13px; font-weight:500;' }, w.title || 'Warrant'),
            el('div', { style: 'font-size:10.5px; color:#5a6378;' },
              'Warrant · ' + prettyStatus(w.status) + (fmtAgo(w.created_at) ? (' · ' + fmtAgo(w.created_at)) : ''))),
          sb ? el('span', { class: 'pill ' + sb.cls }, sb.text) : null));
      });
      // Incident/case rows: clickable only if the adapter can open an incident
      // detail (lb surfaces cases here but has no incident detail — info only).
      const incClickable = cap('incidents');
      incidents.forEach(i => {
        const sb = statusBadgeObj(i.status);
        body.appendChild(el('div', { class: incClickable ? 'row' : 'row row-static',
            onclick: incClickable ? (() => openIncidentDetail(i)) : null },
          el('div', { class: 'rap-ic', style: 'background:#1e2433;' }, '📋'),
          el('div', { style: 'flex:1; min-width:0;' },
            el('div', { style: 'font-size:13px; font-weight:500;' },
              (i.incident_number ? ('#' + i.incident_number + ' · ') : '') + (i.title || 'Incident')),
            el('div', { style: 'font-size:10.5px; color:#5a6378;' },
              'Incident · ' + prettyStatus(i.status) + (fmtAgo(i.created_at) ? (' · ' + fmtAgo(i.created_at)) : ''))),
          sb ? el('span', { class: 'pill ' + sb.cls }, sb.text) : null));
      });
    }
    card.appendChild(body);
    return card;
  }

  function citInfoRow(label, value) {
    return el('div', { class: 'info-row' },
      el('span', { class: 'lbl' }, label),
      el('span', { class: 'val' }, value),
    );
  }

  function citLicChip(label, granted) {
    return el('span', {
      class: 'pill ' + (granted ? 'pill-green' : 'pill-ghost'),
      style: 'padding:6px 14px; font-size:11.5px;',
    }, label + ' · ' + (granted ? 'GRANTED' : 'NONE'));
  }

  // Compact owned-asset card (properties / weapons on the citizen profile)
  function ownedAssetCard(title, items, mapRow, emptyText) {
    items = Array.isArray(items) ? items : Object.values(items || {});
    const card = el('div', { class: 'card reveal mt-4' },
      el('div', { class: 'card-head' },
        el('div', { class: 'title' }, title,
          el('span', { class: 'pill pill-ghost', style: 'margin-left:6px; font-size:10px;' }, String(items.length)))));
    if (!items.length) {
      card.appendChild(el('div', { style: 'padding:20px; text-align:center; color:#5a6378; font-size:12px;' }, emptyText));
      return card;
    }
    const wrap = el('div', { class: 'scroll-list-sm', style: 'padding:4px 0;' });
    items.forEach(it => {
      const r = mapRow(it);
      wrap.appendChild(el('div', { class: 'row', onclick: r.onclick || null },
        el('div', { style: 'flex:1; min-width:0;' },
          el('div', { style: 'font-size:13px; font-weight:500;' }, r.label),
          r.sub ? el('div', { class: 'mono', style: 'font-size:10.5px; color:#5a6378;' }, r.sub) : null)));
    });
    card.appendChild(wrap);
    return card;
  }

  // ===========================================================================
  // VEHICLES — plate lookup + flagged/impound lists
  // ===========================================================================

  let vehPlateTimer = null;

  async function renderVehicles(slot) {
    const data = await callLua('vehicles', {});
    if (!data || !data.ok) {
      slot.innerHTML = '<div class="card" style="padding:48px; text-align:center; color:#ef4146;">Failed to load vehicle data</div>';
      return;
    }
    state.data.vehicles = data;
    slot.innerHTML = '';

    // ----- Stats row -----
    slot.appendChild(el('div', { class: 'grid grid-cols-3 gap-3 reveal' },
      statCard('Registered',   data.registered,   'DMV records'),
      statCard('Flagged',      data.flaggedCount, 'BOLO list',
        data.flaggedCount > 0 ? '#ef4146' : null),
      statCard('Police fleet', data.policeFleet,  'LSPD vehicles'),
    ));

    // ----- Body grid -----
    slot.appendChild(el('div', { class: 'grid grid-cols-12 gap-4 mt-4' },
      // LEFT: plate input + detail
      el('div', { class: 'col-span-5 space-y-3' },
        el('div', { class: 'card' },
          el('div', { class: 'card-head' },
            el('div', { class: 'title' }, 'Plate lookup'),
          ),
          el('div', { style: 'padding:14px 16px;' },
            el('input', {
              type: 'text',
              id: 'veh-plate-input',
              placeholder: 'License plate (e.g. TST 1234)',
              maxlength: 8,
              autocomplete: 'off',
              'data-kb-label': 'License plate',
              style: 'width:100%; text-transform:uppercase; font-family:Consolas,monospace; letter-spacing:.1em; font-weight:600; font-size:14px;',
            }),
            capWrite('create_vehicle') ? el('div', { class: 'btn btn-sm btn-primary', style: 'width:100%; justify-content:center; margin-top:10px;',
              onclick: openCreateVehicle }, '+ Register vehicle') : null,
          ),
        ),
        el('div', { id: 'veh-detail' },
          el('div', { class: 'card', style: 'padding:48px 32px; text-align:center; color:#5a6378; font-size:13px;' },
            el('div', { style: 'font-size:36px; margin-bottom:12px; opacity:.3;' }, '⌕'),
            el('div', null, 'Enter a plate to look it up'),
          ),
        ),
      ),
      // RIGHT: flagged plates (BOLO list)
      el('div', { class: 'col-span-7 space-y-4' },
        vehFlaggedCard(data.flagged),
      ),
    ));

    // Debounced plate lookup as user types
    const input = document.getElementById('veh-plate-input');
    input.addEventListener('input', () => {
      if (vehPlateTimer) clearTimeout(vehPlateTimer);
      const plate = input.value.trim();
      vehPlateTimer = setTimeout(() => vehDoLookup(plate), 350);
    });
  }

  async function vehDoLookup(plate) {
    const detail = document.getElementById('veh-detail');
    if (!detail) return;
    if (!plate || plate.length < 2) {
      detail.innerHTML = '';
      detail.appendChild(el('div', { class: 'card', style: 'padding:48px 32px; text-align:center; color:#5a6378; font-size:13px;' },
        el('div', { style: 'font-size:36px; margin-bottom:12px; opacity:.3;' }, '⌕'),
        el('div', null, 'Enter a plate to look it up'),
      ));
      return;
    }
    plate = plate.toUpperCase();
    detail.innerHTML = '<div class="card" style="padding:24px; text-align:center; color:#5a6378; font-size:12px;">Querying DMV...</div>';
    const data = await callLua('plate', { plate: plate });
    if (!data || !data.ok || !data.vehicle) {
      detail.innerHTML = '';
      detail.appendChild(el('div', { class: 'card', style: 'padding:32px; text-align:center; color:#5a6378; font-size:13px;' },
        el('div', { style: 'margin-bottom:10px;' }, 'No record for plate'),
        el('div', { class: 'plate-badge', style: 'padding:6px 12px; font-size:14px;' }, plate),
      ));
      return;
    }
    vehRenderDetail(data.vehicle);
  }

  // Build the vehicle record as an array of cards (hosted in the modal AND the
  // vehicles-page inline lookup pane).
  function buildVehicleSections(v) {
    const out = [];
    out.push(el('div', { class: 'card reveal' },
      // Header
      el('div', { style: 'padding:18px; border-bottom:1px solid var(--border);' },
        el('div', { style: 'display:flex; align-items:center; gap:14px;' },
          el('div', { class: 'plate-badge copyable', 'data-copy': v.plate || '', style: 'padding:7px 14px; font-size:16px;' }, v.plate || '???'),
          el('div', { style: 'flex:1; min-width:0;' },
            el('div', { style: 'font-size:18px; font-weight:600;' }, v.displayName || v.modelName || v.model || '?'),
            (v.vehicleTypeLabel || v.vehicleType) ? el('div', { class: 'mono', style: 'font-size:11px; color:#5a6378; margin-top:2px;' },
              v.vehicleTypeLabel || v.vehicleType) : null,
          ),
          v.isFlagged       ? el('span', { class: 'pill pill-red' },    'FLAGGED')    : null,
          v.hasWarrants     ? el('span', { class: 'pill pill-red', title: 'Owner/vehicle has active warrants' }, 'WARRANTS') : null,
          Number(v.state) === 2 ? el('span', { class: 'pill pill-orange' }, 'IMPOUNDED') : null,
        ),
        // Action bar — only if this adapter backs plate flagging
        (capWrite('flag_plate') || capWrite('unflag_plate')) ? el('div', { class: 'action-bar' },
          v.isFlagged
            ? (capWrite('unflag_plate') ? el('div', { class: 'btn btn-sm btn-danger',
                onclick: () => openUnflagModal(v.plate) }, 'Unflag plate') : null)
            : (capWrite('flag_plate') ? el('div', { class: 'btn btn-sm btn-ghost',
                onclick: () => openFlagPlateModal(v.plate) }, 'Flag plate') : null),
        ) : null,
      ),
      // Body — only render fields wasabi actually stores (no empty telemetry rows)
      el('div', { style: 'padding:14px 16px;' },
        vehInfoRow('Owner',     v.ownerName || '—', v.ownerCid ? () => openEntity('citizen', v.ownerCid) : null),
        vehInfoRow('Owner CID', v.ownerCid  || '—', v.ownerCid ? () => openEntity('citizen', v.ownerCid) : null),
        v.registeredAt ? vehInfoRow('Registered', fmtDate(v.registeredAt)) : null,
        v.garage != null ? vehInfoRow('Garage', v.garage) : null,
        v.body   != null ? vehInfoRow('Body',   v.body + '%') : null,
        v.engine != null ? vehInfoRow('Engine', v.engine + '%') : null,
        v.fuel   != null ? vehInfoRow('Fuel',   v.fuel + '%') : null,
        v.depotPrice ? vehInfoRow('Depot price', '$' + Number(v.depotPrice).toLocaleString()) : null,
        v.flagReason ? vehInfoRow('Flag reason', v.flagReason) : null,
      ),
    ));

    // Officer-uploaded photos (scene/damage shots), if any
    const photos = photoSection('Photos', v.photos, v.avatar);
    if (photos) out.push(el('div', { class: 'card reveal mt-4', style: 'padding:16px;' }, photos));

    // Notes
    if (v.id != null) out.push(el('div', { class: 'card reveal mt-4', style: 'padding:16px;' },
      notesSection('vehicle', v.id)));
    return out;
  }

  // Inline host: vehicles-page plate-lookup pane.
  function vehRenderDetail(v) {
    const detail = document.getElementById('veh-detail');
    if (!detail) return;
    detail.innerHTML = '';
    buildVehicleSections(v).forEach(n => detail.appendChild(n));
  }

  // Open a vehicle as a stacked detail modal (cross-link target).
  async function openVehicleDetail(arg) {
    // Always fetch the FULL DMV record by plate — list objects are partial.
    const plate = (arg && typeof arg === 'object') ? arg.plate : arg;
    if (!plate) { toast('No plate provided', 'error'); return; }
    const data = await callLua('plate', { plate: String(plate).toUpperCase() });
    if (!data || !data.ok || !data.vehicle) { toast('No DMV record for ' + plate, 'error'); return; }
    const v = data.vehicle;
    const label = v.displayName || v.modelName || v.model || 'Vehicle';
    const bm = { type: 'vehicle', id: v.plate, label: label, sub: 'Plate ' + (v.plate || '—') };
    pushRecent(bm);
    showDetail({ title: v.plate || 'Vehicle', bookmark: bm, sections: buildVehicleSections(v) });
  }

  function vehInfoRow(label, value, onclick) {
    if (value == null) return null;
    const props = { class: 'info-row' };
    if (onclick) { props.onclick = onclick; props.style = 'cursor:pointer;'; }
    return el('div', props,
      el('span', { class: 'lbl' }, label),
      el('span', { class: 'val' + (onclick ? ' val-link' : '') }, String(value)),
    );
  }

  function vehFlaggedCard(flagged) {
    flagged = flagged || [];
    const card = el('div', { class: 'card reveal' },
      cardHead('Flagged plates', String(flagged.length),
        flagged.length ? 'pill-red' : 'pill-ghost', 'flagged plates'),
    );
    if (!flagged.length) { card.appendChild(emptyMsg('No flagged plates')); return card; }
    const wrap = el('div', { class: 'scroll-list', style: 'padding:4px 0;' });
    flagged.forEach(p => {
      wrap.appendChild(el('div', {
        class: 'row',
        onclick: () => gotoVehicle(p.plate),
      },
        el('div', { class: 'plate-badge copyable', 'data-copy': p.plate || '' }, p.plate || '???'),
        el('div', { style: 'flex:1; min-width:0;' },
          el('div', { style: 'font-size:13px; font-weight:500;' },
            (p.model || '?') + (p.ownerName ? ' · ' + p.ownerName : '')),
          el('div', { style: 'font-size:11px; color:#ef4146; font-weight:500;' }, p.reason || ''),
        ),
        el('div', { class: 'btn btn-sm btn-danger',
          onclick: (ev) => { ev.stopPropagation(); quickUnflag(p.plate); },
        }, 'Unflag'),
      ));
    });
    card.appendChild(wrap);
    return card;
  }

  // ===========================================================================
  // OFFICERS — roster grouped by grade, click → jump to citizen detail
  // ===========================================================================

  async function renderOfficers(slot) {
    const data = await callLua('officers', {});
    if (!data || !data.ok) {
      slot.innerHTML = '<div class="card" style="padding:48px; text-align:center; color:#ef4146;">Failed to load roster</div>';
      return;
    }
    state.data.officers = data;
    slot.innerHTML = '';

    // ----- Stats row -----
    slot.appendChild(el('div', { class: 'grid grid-cols-4 gap-3 reveal' },
      statCard('Total roster', data.total,      'all ranks'),
      statCard('On duty',      data.onDuty,     'currently active',
        data.onDuty > 0 ? '#27d97d' : null),
      statCard('Patrolling',   data.patrolling, 'out of station'),
      statCard('Off duty',     data.offDuty,    'rest period'),
    ));

    // ----- Groups -----
    if (!data.groups || data.groups.length === 0) {
      slot.appendChild(el('div', { class: 'card mt-4', style: 'padding:48px; text-align:center; color:#5a6378; font-size:13px;' },
        'No officers on the roster'));
      return;
    }

    const wrap = el('div', { class: 'space-y-4 mt-4' });
    data.groups.forEach(g => wrap.appendChild(ofcGradeCard(g)));
    slot.appendChild(wrap);
  }

  function ofcGradeCard(g) {
    const card = el('div', { class: 'card reveal' },
      el('div', { class: 'card-head' },
        el('div', null,
          el('div', { class: 'title' }, g.name || ('Grade ' + g.grade),
            el('span', { class: 'pill pill-ghost', style: 'margin-left:8px; font-size:10px;' },
              String(g.members.length) + ' total'),
            g.onDuty > 0 ? el('span', { class: 'pill pill-green', style: 'margin-left:4px; font-size:10px;' },
              String(g.onDuty) + ' on duty') : null,
          ),
        ),
        el('div', { class: 'mono', style: 'font-size:11px; color:#5a6378;' }, 'Grade ' + g.grade),
      ),
    );
    const list = el('div', { class: 'scroll-list', style: 'padding:4px 0;' });
    g.members.forEach(o => {
      const init = (((o.firstName || '?')[0]) + ((o.lastName || '?')[0])).toUpperCase();
      list.appendChild(el('div', {
        class: 'row',
        onclick: async () => {
          await navigateTo('citizens');
          if (o.cid) citLoadDetail(o.cid);
        },
      },
        el('div', { class: 'avatar',
          style: o.onDuty
            ? 'background:#1e2a2e; color:#9ad7e3;'
            : 'background:#1a1f2c; color:#8a92a4;' },
          init,
          o.onDuty ? el('span', { class: 'dot' }) : null),
        el('div', { style: 'flex:1; min-width:0;' },
          el('div', { style: 'font-size:13px; font-weight:500;' },
            ((o.firstName || '') + ' ' + (o.lastName || '')).trim() || '—'),
          el('div', { class: 'mono', style: 'font-size:10.5px; color:#5a6378;' },
            'CID ',
            el('span', { class: 'copyable', 'data-copy': o.cid || '' }, o.cid || '—'),
            o.lastSeen ? ' · ' + o.lastSeen : ''),
          (o.arrests != null || o.citations != null || o.reports != null || o.location) ? el('div', { style: 'font-size:10px; color:#6b7488; margin-top:3px;' },
            'Arrests ' + (o.arrests || 0) + ' · Citations ' + (o.citations || 0) + ' · Reports ' + (o.reports || 0)
            + (o.location ? (' · ' + o.location) : '')) : null,
        ),
        o.callsign && o.callsign !== '—' ? el('span', { class: 'pill pill-blue mono' }, o.callsign) : null,
        o.onDuty ? el('span', { class: 'pill pill-green' }, 'ON DUTY')
                 : el('span', { class: 'pill pill-ghost' }, 'OFF DUTY'),
      ));
    });
    card.appendChild(list);
    return card;
  }

  // ----- Live event channel ------------------------------------------------
  // (911/ANPR pushes were qb-policejob events — removed. flag_update still
  // fires from our own flag/unflag writes.)
  function handleLive(payload) {
    if (!payload) return;
    if (payload.event === 'flag_update') {
      // Someone else flagged/unflagged a plate — refresh Vehicles view if open
      if (state.nav === 'vehicles') navigateTo('vehicles');
    } else if (payload.event === 'dispatch') {
      // A new dispatch/911 hit the feed — surface it, and refresh in place if
      // the officer is looking at the Dispatch or Dashboard view.
      const b = payload.body || {};
      toast('New dispatch' + (b.title ? ': ' + b.title : '') + (b.location ? ' · ' + b.location : ''), 'info');
      if (state.nav === 'dispatch' || state.nav === 'dashboard') navigateTo(state.nav);
    } else if (payload.event === 'duty_update') {
      // Someone clocked on/off in the backing MDT — refresh duty-driven views
      if (state.nav === 'officers' || state.nav === 'dashboard') navigateTo(state.nav);
    } else if (payload.event === 'band_location') {
      // Tracking-band tick (server-throttled) — refresh the live wearer list
      if (state.nav === 'anklets') navigateTo('anklets');
    } else if (payload.event === 'anpr_hit') {
      const b = payload.body || {};
      toast('ANPR: ' + (b.plate || '?') + (b.speed != null ? ' · ' + Math.round(b.speed) : ''), 'info');
      if (state.nav === 'anpr') navigateTo('anpr');
    }
  }

  // ===========================================================================
  // VIRTUAL ON-SCREEN KEYBOARD
  // ===========================================================================
  // Slides up from the bottom half of the screen when any <input> or
  // <textarea> gains focus. Mouse-clickable QWERTY. Shift is single-shot
  // (auto-resets after one keypress). Pressing Escape or "Done" hides it.
  // Uses mousedown+preventDefault so clicking a key doesn't blur the field.
  // ===========================================================================

  const KB_LOWER = [
    ['1','2','3','4','5','6','7','8','9','0'],
    ['q','w','e','r','t','y','u','i','o','p'],
    ['a','s','d','f','g','h','j','k','l'],
    ['shift','z','x','c','v','b','n','m','back'],
    ['done','@','.','-','_','space',',','/'],
  ];
  const KB_UPPER = [
    ['!','@','#','$','%','^','&','*','(',')'],
    ['Q','W','E','R','T','Y','U','I','O','P'],
    ['A','S','D','F','G','H','J','K','L'],
    ['shift','Z','X','C','V','B','N','M','back'],
    ['done','@','.','-','_','space',',','/'],
  ];

  const kb = { active: null, shift: false, visible: false };

  function kbBuild() {
    const wrap = document.getElementById('kb-rows');
    if (!wrap) return;
    wrap.innerHTML = '';
    const rows = kb.shift ? KB_UPPER : KB_LOWER;
    rows.forEach(row => {
      const r = el('div', { class: 'kb-row' });
      row.forEach(key => {
        let cls = 'kb-key';
        let label = key;
        if (key === 'shift')     { cls += ' kb-wide kb-special kb-shift' + (kb.shift ? ' active' : ''); label = 'Shift'; }
        else if (key === 'back') { cls += ' kb-wide kb-special kb-back'; label = '⌫'; }
        else if (key === 'done') { cls += ' kb-wide kb-special'; label = 'Done'; }
        else if (key === 'space'){ cls += ' kb-xwide'; label = '␣'; }
        const k = el('div', {
          class: cls,
          onmousedown: (ev) => { ev.preventDefault(); kbPress(key); },
        }, label);
        r.appendChild(k);
      });
      wrap.appendChild(r);
    });
  }

  function kbPress(key) {
    if (key === 'done')  { kbHide(); return; }
    if (key === 'shift') { kb.shift = !kb.shift; kbBuild(); return; }
    if (!kb.active) return;

    if (key === 'back') {
      kb.active.value = (kb.active.value || '').slice(0, -1);
    } else {
      const ch = key === 'space' ? ' ' : key;
      kb.active.value = (kb.active.value || '') + ch;
      if (kb.shift) { kb.shift = false; kbBuild(); }   // single-shot shift
    }
    kb.active.dispatchEvent(new Event('input', { bubbles: true }));
    kbRefreshPreview();
  }

  function kbRefreshPreview() {
    const p = document.getElementById('kb-preview-value');
    const lbl = document.getElementById('kb-preview-label');
    if (!kb.active) return;
    if (p) p.textContent = kb.active.value || '';
    if (lbl) lbl.textContent = kb.active.getAttribute('data-kb-label')
        || kb.active.placeholder || kb.active.name || 'Input';
  }

  function kbShow(target) {
    kb.active = target;
    kb.visible = true;
    document.getElementById('keyboard').classList.remove('hidden');
    kbRefreshPreview();
    kbBuild();
  }

  function kbHide() {
    kb.visible = false;
    kb.shift = false;
    document.getElementById('keyboard').classList.add('hidden');
    if (kb.active) { try { kb.active.blur(); } catch(_){} }
    kb.active = null;
  }

  // ===========================================================================
  // INTERNAL CLIPBOARD (DUI-only)
  // ===========================================================================
  // Click any element with class "copyable" to stash its text (or data-copy
  // attr) into state.clipboard. Then tap the Paste button on the keyboard
  // head to inject it into the focused input.
  // ===========================================================================

  function clipCopy(text) {
    state.clipboard = String(text || '').trim();
    refreshClipPreview();
    toast('Copied: ' + state.clipboard, 'info');
  }

  function clipPaste() {
    if (!state.clipboard) { toast('Clipboard empty', 'info'); return; }
    if (!kb.active)       { toast('Tap an input field first', 'info'); return; }
    kb.active.value = (kb.active.value || '') + state.clipboard;
    kb.active.dispatchEvent(new Event('input', { bubbles: true }));
    kbRefreshPreview();
  }

  function refreshClipPreview() {
    const c = document.getElementById('kb-clip');
    if (!c) return;
    c.textContent = state.clipboard
      ? (state.clipboard.length > 14 ? state.clipboard.slice(0, 14) + '…' : state.clipboard)
      : '—';
    c.classList.toggle('has-content', !!state.clipboard);
  }

  // ===========================================================================
  // TOAST
  // ===========================================================================

  function toast(msg, kind) {
    const stack = document.getElementById('toast-stack');
    if (!stack) return;
    const t = el('div', { class: 'toast toast-' + (kind || 'info') }, String(msg));
    stack.appendChild(t);
    requestAnimationFrame(() => t.classList.add('show'));
    setTimeout(() => {
      t.classList.remove('show');
      setTimeout(() => t.remove(), 250);
    }, 3500);
  }

  // ===========================================================================
  // MODAL — generic form-driven action dialog
  // ===========================================================================
  // showModal({
  //   title:        'Issue Fine',
  //   submitLabel:  'Charge',         // default 'Submit'
  //   danger:       true,             // red submit button
  //   fields: [
  //     { id, label, placeholder?, type?, value?, options?, uppercase?, mono?, hint? }
  //   ],
  //   submit: async (values) => string|null   // return error msg to show, or null on success
  // })

  let modalOpen = false;
  let detailOpen = false;

  // Custom dropdown — native <select> popups don't render on a DUI texture.
  // Carries its current value on `.value` so showModal reads it like an input.
  function buildDropdown(f) {
    const options = f.options || [];
    const initial = (f.value != null) ? f.value : (options[0] && options[0].value);
    const dd = el('div', { class: 'dropdown', id: 'field-' + f.id });
    dd.value = initial;
    const labelOf = (val) => { const o = options.find(o => o.value === val); return o ? o.label : (val || 'Select…'); };
    const text = el('span', { class: 'dropdown-text' }, labelOf(initial));
    const box = el('div', { class: 'dropdown-box' }, text, el('span', { class: 'dropdown-caret' }, '▾'));
    const panel = el('div', { class: 'dropdown-panel' });
    options.forEach(o => {
      const item = el('div', { class: 'dropdown-item' + (o.value === initial ? ' sel' : '') }, o.label);
      item.addEventListener('mousedown', (ev) => {
        ev.preventDefault(); ev.stopPropagation();
        dd.value = o.value;
        text.textContent = o.label;
        panel.querySelectorAll('.dropdown-item').forEach(x => x.classList.remove('sel'));
        item.classList.add('sel');
        dd.classList.remove('open');
      });
      panel.appendChild(item);
    });
    box.addEventListener('mousedown', (ev) => {
      ev.preventDefault(); ev.stopPropagation();
      $$('.dropdown.open').forEach(d => { if (d !== dd) d.classList.remove('open'); });
      const opening = !dd.classList.contains('open');
      // panel is position:fixed (escapes modal overflow clip) — place it against the viewport
      if (opening) {
        const b = box.getBoundingClientRect();
        const need = Math.min(240, options.length * 38 + 2);
        const below = window.innerHeight - b.bottom;
        panel.style.left = b.left + 'px';
        panel.style.width = b.width + 'px';
        if (below >= need || below >= b.top) {
          // open downward
          panel.style.top = (b.bottom + 2) + 'px';
          panel.style.bottom = 'auto';
          panel.style.maxHeight = Math.max(120, below - 12) + 'px';
        } else {
          // open upward
          panel.style.top = 'auto';
          panel.style.bottom = (window.innerHeight - b.top + 2) + 'px';
          panel.style.maxHeight = Math.max(120, b.top - 12) + 'px';
        }
        // a fixed panel can't follow the modal scrolling — close it if the body scrolls
        const mb = dd.closest('.modal-body');
        if (mb) mb.addEventListener('scroll', () => dd.classList.remove('open'), { once: true, passive: true });
      }
      dd.classList.toggle('open');
    });
    dd.append(box, panel);
    return dd;
  }

  function showModal(opts) {
    const backdrop = document.getElementById('modal-backdrop');
    const body     = document.getElementById('modal-body');
    const submit   = document.getElementById('modal-submit');
    const cancel   = document.getElementById('modal-cancel');
    const close    = document.getElementById('modal-close');

    document.getElementById('modal-title').textContent = opts.title || 'Action';
    body.innerHTML = '';

    const inputs = {};
    (opts.fields || []).forEach((f, i) => {
      const wrap = el('div', { class: 'field' },
        el('label', null, f.label),
      );
      let input;
      if (f.type === 'select') {
        input = buildDropdown(f);   // native <select> popups don't render on a DUI
      } else if (f.type === 'textarea') {
        input = el('textarea', {
          id: 'field-' + f.id,
          placeholder: f.placeholder || '',
          rows: '3',
          'data-kb-label': f.label,
        });
      } else {
        input = el('input', {
          id: 'field-' + f.id,
          type: f.type || 'text',
          placeholder: f.placeholder || '',
          autocomplete: 'off',
          'data-kb-label': f.label,
        });
      }
      if (f.value != null && f.type !== 'select') input.value = String(f.value);
      if (f.uppercase) input.style.textTransform = 'uppercase';
      if (f.mono) { input.style.fontFamily = 'Consolas,monospace'; input.style.letterSpacing = '.06em'; }
      inputs[f.id] = input;
      wrap.appendChild(input);
      if (f.hint) wrap.appendChild(el('div', { class: 'hint' }, f.hint));
      // Attach autocomplete if requested ('citizen' or 'plate')
      if (f.autocomplete === 'citizen') attachAutocomplete(input, suggestCitizens);
      else if (f.autocomplete === 'plate') attachAutocomplete(input, suggestPlates);
      body.appendChild(wrap);
    });
    // Inline error slot
    const err = el('div', { class: 'modal-err', id: 'modal-err-slot' });
    body.appendChild(err);

    submit.className = 'btn ' + (opts.danger ? 'btn-danger' : 'btn-primary');
    submit.textContent = opts.submitLabel || 'Submit';

    function cleanup() {
      backdrop.classList.add('hidden');
      kbHide();
      modalOpen = false;
      submit.onclick = null;
      cancel.onclick = null;
      close.onclick = null;
    }

    cancel.onclick = cleanup;
    close.onclick  = cleanup;
    submit.onclick = async () => {
      const values = {};
      Object.keys(inputs).forEach(k => { values[k] = inputs[k].value || ''; });
      err.textContent = '';
      submit.textContent = 'Working...';
      submit.classList.add('btn-disabled');
      try {
        const result = await opts.submit(values);
        if (result) {
          err.textContent = String(result);
          submit.textContent = opts.submitLabel || 'Submit';
          submit.classList.remove('btn-disabled');
        } else {
          cleanup();
        }
      } catch (e) {
        err.textContent = String(e && e.message || e);
        submit.textContent = opts.submitLabel || 'Submit';
        submit.classList.remove('btn-disabled');
      }
    };

    backdrop.classList.remove('hidden');
    modalOpen = true;

    // Auto-focus first input
    setTimeout(() => {
      const first = body.querySelector('input, textarea, select');
      if (first) first.focus();
    }, 50);
  }

  function hideModal() {
    document.getElementById('modal-backdrop').classList.add('hidden');
    kbHide();
    modalOpen = false;
  }

  // ===========================================================================
  // GLOBAL SEARCH (topbar) — search across all records, openEntity on click
  // ===========================================================================

  const ENTITY_META = {
    citizen:  { icon: '👤', label: 'Citizen'  },
    vehicle:  { icon: '🚗', label: 'Vehicle'  },
    weapon:   { icon: '🔫', label: 'Weapon'   },
    property: { icon: '🏠', label: 'Property' },
    warrant:  { icon: '📛', label: 'Warrant'  },
    bolo:     { icon: '🚨', label: 'BOLO'     },
    incident: { icon: '📋', label: 'Incident' },
    evidence: { icon: '🔬', label: 'Evidence' },
  };

  function globalSearchBox() {
    const dropdown = el('div', { class: 'gsearch-dropdown', id: 'gsearch-dropdown' });
    const input = el('input', {
      class: 'gsearch-input', id: 'gsearch-input', type: 'text',
      placeholder: 'Search across all records…', autocomplete: 'off',
      'data-kb-label': 'Global search',
    });
    let timer = null;
    input.addEventListener('input', () => {
      if (timer) clearTimeout(timer);
      const q = input.value.trim();
      if (q.length < 2) { closeGsearch(); return; }
      timer = setTimeout(() => runGlobalSearch(q, dropdown), 220);
    });
    // NB: no blur-close — on a DUI the virtual keyboard blurs this input on
    // every keypress, which would shut the dropdown. We close via the
    // document-level outside-click handler in Boot instead.
    return el('div', { class: 'gsearch' },
      el('span', { class: 'gsearch-icon' }, '⌕'),
      input, dropdown,
    );
  }

  function closeGsearch() {
    const d = document.getElementById('gsearch-dropdown');
    if (d) { d.classList.remove('open'); d.innerHTML = ''; }
  }

  async function runGlobalSearch(q, dropdown) {
    const data = await callLua('global-search', { query: q });
    dropdown.innerHTML = '';
    const results = (data && data.ok && data.results) || [];
    if (state.debug) console.log('[MRPD] gsearch "' + q + '" →', results.length, 'results', data);
    if (!results.length) {
      dropdown.appendChild(el('div', { class: 'gsearch-empty' }, 'No results'));
      dropdown.classList.add('open');
      return;
    }
    results.slice(0, 14).forEach(r => {
      const meta = ENTITY_META[r.type] || { icon: '•', label: r.type };
      dropdown.appendChild(el('div', {
        class: 'gsearch-item',
        // mousedown (not click) so it fires before the input's blur closes us
        onmousedown: (ev) => {
          ev.preventDefault();
          closeGsearch();
          const inp = document.getElementById('gsearch-input');
          if (inp) inp.value = '';
          openEntity(r.type, r.id);
        },
      },
        el('span', { class: 'gsearch-type' }, meta.icon),
        el('div', { style: 'flex:1; min-width:0;' },
          el('div', { class: 'gsearch-label' }, r.label || '—'),
          el('div', { class: 'gsearch-sub' }, meta.label + (r.sub ? ' · ' + r.sub : '')),
        ),
        r.flag ? el('span', { class: 'pill pill-red', style: 'font-size:9px;' }, 'FLAG') : null,
      ));
    });
    dropdown.classList.add('open');
  }

  // ===========================================================================
  // openEntity(type, id) — the universal cross-link. Routes to the page-based
  // detail flow for citizens/vehicles (his flow), or the detail overlay for the
  // registry types. Report types (warrant/bolo/incident/evidence) land in Phase C.
  // ===========================================================================

  async function openEntity(type, idOrObj) {
    switch (type) {
      // everything opens as a stacked detail modal (back arrow returns)
      case 'citizen':  return openCitizenDetail(idOrObj);
      case 'vehicle':  return openVehicleDetail(idOrObj);
      case 'weapon':   return openWeaponDetail(idOrObj);
      case 'property': return openPropertyDetail(idOrObj);
      case 'warrant':  return openWarrantDetail(idOrObj);
      case 'bolo':     return openBoloDetail(idOrObj);
      case 'incident': return openIncidentDetail(idOrObj);
      case 'evidence': return openEvidenceDetail(idOrObj);
      case 'charge':   return openChargeDetail(idOrObj);
      default:
        console.warn('[MRPD] openEntity: unhandled type', type, idOrObj);
    }
  }

  // Accept either a full record (from a list/link) or an id to fetch.
  async function ensureObj(arg, action, field) {
    if (arg && typeof arg === 'object') return arg;
    const data = await callLua(action, { id: arg });
    return (data && data.ok) ? data[field] : null;
  }

  async function openWeaponDetail(arg) {
    const w = await ensureObj(arg, 'weapon', 'weapon');
    if (!w) { toast('Weapon not found', 'error'); return; }
    const flagReason = w.metadata && (w.metadata.flagReason || w.metadata.reason);
    showDetail({
      title: w.weapon_label || w.weapon_type || 'Weapon',
      badge: w.flagged ? { text: 'FLAGGED', cls: 'pill-red', tip: flagReason || 'Flagged as stolen/wanted' } : null,
      bookmark: { type: 'weapon', id: w.id, label: w.weapon_label || w.weapon_type || 'Weapon', sub: 'SN ' + (w.serial_number || '—') },
      sections: [
        kvSection('Weapon', [
          ['Serial number', w.serial_number],
          ['Type', w.weapon_type],
          ['Label', w.weapon_label],
          w.flagged ? ['Flag reason', flagReason || 'No reason recorded'] : null,
          ['Registered', fmtDate(w.created_at)],
        ]),
        kvSection('Owner', [
          ['Name', w.owner_name || 'No registered owner'],
          ['Citizen ID', w.owner_id, w.owner_id ? () => openEntity('citizen', w.owner_id) : null],
        ]),
        notesSection('weapon', w.id),
      ],
    });
  }

  async function openPropertyDetail(arg) {
    const p = await ensureObj(arg, 'property', 'property');
    if (!p) { toast('Property not found', 'error'); return; }
    const c = p.coords || {};
    const hasCoords = (c.x != null) && !(c.x === 0 && c.y === 0 && c.z === 0);
    showDetail({
      title: p.address || 'Property',
      badge: p.flagged ? { text: 'FLAGGED', cls: 'pill-red' } : null,
      bookmark: { type: 'property', id: p.id, label: p.address || 'Property', sub: p.property_label || p.property_type || '' },
      sections: [
        photoSection('Photos', p.photos, p.avatar),
        kvSection('Property', [
          ['Address', p.address],
          ['Type', p.property_label || p.property_type],
          ['Coordinates', hasCoords ? (c.x.toFixed(1) + ', ' + c.y.toFixed(1) + ', ' + c.z.toFixed(1)) : null],
          ['Registered', fmtDate(p.created_at)],
        ]),
        kvSection('Owner', [
          ['Name', p.owner_name],
          ['Citizen ID', p.owner_id, p.owner_id ? () => openEntity('citizen', p.owner_id) : null],
        ]),
        notesSection('property', p.id),
      ],
      actions: hasCoords ? [{ label: 'Set GPS waypoint', cls: 'btn-ghost', onclick: () => gpsTo(c) }] : [],
    });
  }

  // ----- Detail overlay primitives -----------------------------------------

  function kvRow(label, value, onclick) {
    return el('div', { class: 'kv-row' + (onclick ? ' kv-link' : ''), onclick: onclick || null },
      el('div', { class: 'kv-k' }, label),
      el('div', { class: 'kv-v' }, (value != null && value !== '') ? String(value) : '—'),
    );
  }

  // Skip empty rows (don't render a bare "—" as if something failed); omit the
  // whole section if nothing is left.
  function kvSection(title, rows) {
    const valid = (rows || []).filter(r => r && r[1] != null && r[1] !== '');
    if (!valid.length) return null;
    const sec = el('div', { class: 'detail-section' },
      el('div', { class: 'detail-section-h' }, title));
    valid.forEach(r => sec.appendChild(kvRow(r[0], r[1], r[2])));
    return sec;
  }

  // A row of clickable cross-link chips (e.g. linked citizens/vehicles)
  function chipRow(title, chips) {
    const wrap = el('div', { class: 'chip-row' });
    if (!chips || !chips.length) return kvSection(title, [['', 'None']]);
    chips.forEach(ch => wrap.appendChild(el('div', {
      class: 'chip', onclick: ch.onclick || null,
    },
      ch.icon ? el('span', { class: 'chip-ic' }, ch.icon) : null,
      ch.label,
    )));
    return el('div', { class: 'detail-section' },
      el('div', { class: 'detail-section-h' }, title), wrap);
  }

  // The detail overlay is a NAVIGATION STACK. Opening a cross-link (owner → car
  // → owner …) pushes a new view on top; the back arrow returns to the previous.
  // × / Esc-at-root / backdrop click clears the whole stack.
  let detailStack = [];

  function renderDetailTop() {
    const opts = detailStack[detailStack.length - 1];
    if (!opts) return;
    const body = document.getElementById('detail-body');
    document.getElementById('detail-title').textContent = opts.title || 'Details';

    const badgeEl = document.getElementById('detail-badge');
    badgeEl.innerHTML = '';
    if (opts.badge) {
      badgeEl.appendChild(el('span', {
        class: 'pill ' + (opts.badge.cls || 'pill-ghost'),
        title: opts.badge.tip || null,
      }, opts.badge.text));
    }

    const back = document.getElementById('detail-back');
    if (back) back.classList.toggle('hidden', detailStack.length <= 1);
    syncDetailStar(opts.bookmark || null);

    body.innerHTML = '';
    (opts.sections || []).forEach(s => { if (s) body.appendChild(s); });

    if (opts.actions && opts.actions.length) {
      const bar = el('div', { class: 'detail-actions' });
      opts.actions.forEach(a => { if (a) bar.appendChild(
        el('div', { class: 'btn ' + (a.cls || 'btn-ghost'), onclick: a.onclick }, a.label)); });
      body.appendChild(bar);
    }
    body.scrollTop = 0;
  }

  function showDetail(opts) {
    // Re-opening the SAME entity that's already on top = refresh in place
    // (e.g. after a write); a DIFFERENT entity stacks (owner → car → owner).
    const top = detailStack[detailStack.length - 1];
    const sameAsTop = top && top.bookmark && opts.bookmark
      && bmKey(top.bookmark) === bmKey(opts.bookmark);
    if (sameAsTop) detailStack[detailStack.length - 1] = opts;
    else detailStack.push(opts);
    renderDetailTop();
    document.getElementById('detail-backdrop').classList.remove('hidden');
    detailOpen = true;
  }

  function detailBack() {
    detailStack.pop();
    if (!detailStack.length) { hideDetail(); return; }
    renderDetailTop();
  }

  function hideDetail() {
    detailStack = [];
    document.getElementById('detail-backdrop').classList.add('hidden');
    detailOpen = false;
  }

  // ----- Bookmarks (per-officer, persisted server-side via KVP) -------------
  function bmKey(b) { return b ? (b.type + ':' + String(b.id)) : null; }
  function isBookmarked(b) {
    const k = bmKey(b); if (!k) return false;
    return (state.bookmarks || []).some(x => bmKey(x) === k);
  }
  function syncDetailStar(b) {
    const star = document.getElementById('detail-star');
    if (!star) return;
    if (!b || b.id == null) { star.style.display = 'none'; star.onclick = null; return; }
    star.style.display = '';
    const on = isBookmarked(b);
    star.classList.toggle('on', on);
    star.textContent = on ? '★' : '☆';
    star.title = on ? 'Remove bookmark' : 'Bookmark this record';
    star.onclick = () => toggleBookmark(b);
  }
  async function toggleBookmark(b) {
    const k = bmKey(b); if (!k) return;
    // Keep id's ORIGINAL type (numeric DB ids vs string cid/plate) — JSON
    // round-trips it intact so re-opening passes the type the adapter expects.
    const rec = { type: b.type, id: b.id, label: b.label || '', sub: b.sub || '' };
    if (isBookmarked(b)) {
      state.bookmarks = (state.bookmarks || []).filter(x => bmKey(x) !== k);
      syncDetailStar(b);
      callLua('bookmark-remove', { type: rec.type, id: rec.id });
      toast('Bookmark removed', 'success');
    } else {
      state.bookmarks = [rec].concat(state.bookmarks || []);
      syncDetailStar(b);
      callLua('bookmark-add', rec);
      toast('Bookmarked', 'success');
    }
    if (document.getElementById('cit-quick')) renderCitQuick();
  }

  // Record a recently-opened entity (session only — resets on rejoin).
  function pushRecent(b) {
    if (!b || b.id == null) return;
    const k = bmKey(b);
    state.recents = [{ type: b.type, id: b.id, label: b.label || '', sub: b.sub || '' }]
      .concat((state.recents || []).filter(x => bmKey(x) !== k));
    if (state.recents.length > 12) state.recents.length = 12;
    if (document.getElementById('cit-quick')) renderCitQuick();
  }

  // Load the per-officer bookmark store from the server (fire-and-forget at boot).
  async function fetchBookmarks() {
    const d = await callLua('bookmarks', {});
    if (d && d.ok && Array.isArray(d.results)) {
      state.bookmarks = d.results;
      if (document.getElementById('cit-quick')) renderCitQuick();
    }
  }

  function bmIcon(type) {
    return ({ citizen: '👤', vehicle: '🚗', weapon: '🔫', property: '🏠',
              warrant: '📛', bolo: '🚨', incident: '📋', evidence: '🔬', charge: '⚖' })[type] || '★';
  }

  // ----- Detail enrichment helpers -----------------------------------------

  // Wasabi timestamps are unix SECONDS (os.time()). Accept ms too, just in case.
  // Charge sentence length. wasabi/lb store MINUTES; Night Shifts and Kartik
  // store MONTHS (their own schema comment says "in months"). The adapter
  // declares which via `jail_unit`; absent means minutes (legacy behaviour).
  function jailStr(c) {
    if (c == null || c.jail_time == null) return null;
    return c.jail_time + (c.jail_unit === 'months' ? ' mo' : ' min');
  }

  function fmtDate(unix) {
    const n = Number(unix);
    if (!n || isNaN(n)) return null;
    const d = new Date(n < 1e12 ? n * 1000 : n);
    if (isNaN(d.getTime())) return null;
    return d.toLocaleDateString() + ' ' + d.toLocaleTimeString().slice(0, 5);
  }
  function fmtAgo(unix) {
    const n = Number(unix); if (!n || isNaN(n)) return null;
    const secs = Math.floor(Date.now() / 1000) - (n < 1e12 ? n : Math.floor(n / 1000));
    if (secs < 0) return 'just now';
    if (secs < 60) return 'just now';
    if (secs < 3600) return Math.floor(secs / 60) + 'm ago';
    if (secs < 86400) return Math.floor(secs / 3600) + 'h ago';
    return Math.floor(secs / 86400) + 'd ago';
  }

  // Photos: wasabi stores hosted https URLs (Fivemanage/cloud CDN). <img> renders
  // directly in the DUI; broken/blocked hosts fall away gracefully. null if none.
  function photoSection(title, photos, avatar) {
    const list = [];
    if (avatar && avatar.url) list.push(avatar);
    (photos || []).forEach(p => {
      if (p && p.url && !(avatar && p.id != null && p.id === avatar.id)) list.push(p);
    });
    if (!list.length) return null;
    const grid = el('div', { class: 'photo-grid' });
    list.forEach(p => {
      const img = el('img', {
        class: 'photo-thumb', src: p.url, loading: 'lazy',
        title: [p.description, p.uploaded_by_name].filter(Boolean).join(' · '),
      });
      img.addEventListener('error', () => { if (img.parentNode) img.parentNode.removeChild(img); });
      img.addEventListener('click', () => openLightbox(p.url, p.description));
      grid.appendChild(img);
    });
    return el('div', { class: 'detail-section' },
      el('div', { class: 'detail-section-h' }, title + ' (' + list.length + ')'), grid);
  }

  function openLightbox(url, caption) {
    const lb = el('div', { class: 'lightbox' },
      el('img', { src: url }),
      caption ? el('div', { class: 'lightbox-cap' }, caption) : null);
    lb.addEventListener('mousedown', () => lb.remove());
    document.body.appendChild(lb);
  }

  // Async-loaded Notes section for any entity, with an "Add note" action.
  function notesSection(entityType, entityId) {
    const body = el('div', { class: 'notes-body' });
    function load() {
      body.innerHTML = '<div class="list-loading">Loading notes…</div>';
      callLua('notes', { entityType: entityType, entityId: entityId }).then(data => {
        const notes = (data && data.ok && data.results) || [];
        body.innerHTML = '';
        if (!notes.length) { body.appendChild(el('div', { class: 'notes-empty' }, 'No notes recorded')); return; }
        notes.forEach(n => body.appendChild(el('div', { class: 'note' },
          el('div', { class: 'note-content' }, n.content || ''),
          el('div', { class: 'note-meta' },
            (n.created_by_name || 'Unknown') + (fmtAgo(n.created_at) ? (' · ' + fmtAgo(n.created_at)) : '')),
        )));
      });
    }
    const head = el('div', { class: 'detail-section-h notes-head' }, 'Notes',
      el('span', { class: 'notes-add', onclick: () => openAddNote(entityType, entityId, load) }, '+ Add'));
    const sec = el('div', { class: 'detail-section' }, head, body);
    load();
    return sec;
  }

  function openAddNote(entityType, entityId, onDone) {
    showModal({
      title: 'Add note', submitLabel: 'Save',
      fields: [{ id: 'content', label: 'Note', type: 'textarea', placeholder: 'Enter note content...' }],
      submit: async (v) => {
        if (!v.content) return 'Note content required';
        const res = await callWrite('create-note',
          { content: v.content, entity_type: entityType, entity_id: String(entityId) }, 'Note added');
        if (!res && onDone) onDone();
        return res;
      },
    });
  }

  // Evidence check-out/in with reason + optional new storage location
  function openCustodyModal(action, id, title, okMsg) {
    showModal({
      title: title, submitLabel: 'Confirm',
      fields: [
        { id: 'notes', label: 'Reason / notes', type: 'textarea', placeholder: 'Why is this being moved?' },
        { id: 'newLocation', label: 'New storage location (optional)' },
      ],
      submit: async (v) => {
        const res = await callWrite(action, { id: id, notes: v.notes, newLocation: v.newLocation }, okMsg);
        if (!res) { hideDetail(); navigateTo(state.nav); }
        return res;
      },
    });
  }

  // Attach a charge (penal-code definition) to a warrant or incident
  async function openLinkCharge(parentType, parentId) {
    const data = await callLua('charges', {});
    const charges = (data && data.ok && data.results) || [];
    if (!charges.length) { toast('No charges defined — create one in Charges first', 'error'); return; }
    showModal({
      title: 'Add charge', submitLabel: 'Add',
      fields: [{ id: 'chargeId', label: 'Charge', type: 'select',
        options: charges.map(c => ({ value: String(c.id),
          label: (c.title || 'Charge') + ' · $' + (c.fine || 0) + ' · ' + (jailStr(c) || '0 min') + '' })) }],
      submit: async (v) => {
        const res = await callWrite('link-records',
          { fromType: parentType, fromId: parentId, toType: 'charge', toId: Number(v.chargeId) }, 'Charge added');
        if (!res) { hideDetail(); navigateTo(state.nav); }
        return res;
      },
    });
  }

  // ===========================================================================
  // CREATE MODALS — one per record type (full write coverage)
  // ===========================================================================

  function openCreateCitizen() {
    showModal({
      title: 'Register citizen', submitLabel: 'Register',
      fields: [
        { id: 'firstname', label: 'First name' },
        { id: 'lastname',  label: 'Last name' },
        { id: 'dob',       label: 'Date of birth', placeholder: 'MM/DD/YYYY' },
        { id: 'phone',     label: 'Phone number' },
        { id: 'gender',    label: 'Gender', type: 'select', options: [
          { value: 'male', label: 'Male' }, { value: 'female', label: 'Female' }, { value: 'other', label: 'Other' } ] },
      ],
      submit: async (v) => {
        if (!v.firstname || !v.lastname) return 'First and last name required';
        return await callWrite('create-citizen', v, 'Citizen registered');
      },
    });
  }

  function openCreateVehicle() {
    showModal({
      title: 'Register vehicle', submitLabel: 'Register',
      fields: [
        { id: 'plate', label: 'License plate', uppercase: true, mono: true },
        { id: 'model', label: 'Model' },
        { id: 'vehicle_type', label: 'Type', placeholder: 'car / motorcycle / boat…' },
        { id: 'owner_id', label: 'Owner (optional)', autocomplete: 'citizen', hint: 'Search a citizen to set the owner' },
      ],
      submit: async (v) => {
        if (!v.plate || !v.model) return 'Plate and model required';
        const res = await callWrite('create-vehicle', v, 'Vehicle registered');
        if (!res) navigateTo('vehicles');
        return res;
      },
    });
  }

  function openCreateWeapon() {
    showModal({
      title: 'Register weapon', submitLabel: 'Register',
      fields: [
        { id: 'weapon_type', label: 'Weapon type', placeholder: 'e.g. weapon_pistol' },
        { id: 'serial_number', label: 'Serial number', hint: 'Leave blank to auto-generate' },
        { id: 'owner_id', label: 'Owner (optional)', autocomplete: 'citizen' },
      ],
      submit: async (v) => {
        if (!v.weapon_type) return 'Weapon type required';
        const res = await callWrite('create-weapon', v, 'Weapon registered');
        if (!res) navigateTo('weapons');
        return res;
      },
    });
  }

  function openCreateProperty() {
    showModal({
      title: 'Register property', submitLabel: 'Register',
      fields: [
        { id: 'address', label: 'Address' },
        { id: 'property_type', label: 'Type', placeholder: 'house / apartment / business…' },
        { id: 'owner_id', label: 'Owner (optional)', autocomplete: 'citizen' },
      ],
      submit: async (v) => {
        if (!v.address || !v.property_type) return 'Address and type required';
        const res = await callWrite('create-property', v, 'Property registered');
        if (!res) navigateTo('properties');
        return res;
      },
    });
  }

  function openCreateCharge() {
    showModal({
      title: 'New charge', submitLabel: 'Create',
      fields: [
        { id: 'title', label: 'Charge title' },
        { id: 'description', label: 'Description', type: 'textarea' },
        { id: 'category', label: 'Category', type: 'select', options: [
          { value: 'felony', label: 'Felony' }, { value: 'misdemeanor', label: 'Misdemeanor' }, { value: 'infraction', label: 'Infraction' } ] },
        { id: 'fine', label: 'Fine ($)' },
        { id: 'jail_time', label: 'Jail time (minutes)' },
      ],
      submit: async (v) => {
        if (!v.title || !v.description) return 'Title and description required';
        const res = await callWrite('create-charge', v, 'Charge created');
        if (!res) navigateTo('charges');
        return res;
      },
    });
  }

  function openCreateEvidence() {
    showModal({
      title: 'Add evidence', submitLabel: 'Add',
      fields: [
        { id: 'evidence_type', label: 'Type', type: 'select', options: [
          { value: 'photo_video', label: 'Photo/Video' }, { value: 'document', label: 'Document' },
          { value: 'physical_item', label: 'Physical Item' }, { value: 'biological', label: 'Biological' },
          { value: 'digital', label: 'Digital' }, { value: 'weapon', label: 'Weapon' }, { value: 'drugs', label: 'Drugs' } ] },
        { id: 'description', label: 'Description' },
        { id: 'notes', label: 'Detailed notes', type: 'textarea' },
        { id: 'location_found', label: 'Location found' },
        { id: 'storage_location', label: 'Storage location' },
      ],
      submit: async (v) => {
        if (!v.evidence_type || !v.description) return 'Type and description required';
        const res = await callWrite('create-evidence', v, 'Evidence added');
        if (!res) navigateTo('evidence');
        return res;
      },
    });
  }

  function openCreateAnnouncement() {
    showModal({
      title: 'Post announcement', submitLabel: 'Post',
      fields: [
        { id: 'title', label: 'Title' },
        { id: 'content', label: 'Content', type: 'textarea' },
        { id: 'priority', label: 'Priority', type: 'select', options: [
          { value: 'low', label: 'Low' }, { value: 'medium', label: 'Medium' }, { value: 'high', label: 'High' } ] },
        { id: 'expire_days', label: 'Expire in (days)', placeholder: '7' },
      ],
      submit: async (v) => {
        if (!v.title) return 'Title required';
        const res = await callWrite('create-announcement', v, 'Announcement posted');
        if (!res) navigateTo('announcements');
        return res;
      },
    });
  }

  function openCreateWarrant() {
    showModal({
      title: 'Issue warrant', submitLabel: 'Issue',
      fields: [
        { id: 'title', label: 'Warrant title' },
        { id: 'description', label: 'Description', type: 'textarea' },
        { id: 'citizen_id', label: 'Subject citizen', autocomplete: 'citizen', hint: 'Search the citizen this warrant is for' },
      ],
      submit: async (v) => {
        if (!v.title) return 'Title required';
        if (!v.citizen_id) return 'Subject citizen required';
        const res = await callWrite('create-warrant', v, 'Warrant issued');
        if (!res) navigateTo('warrants');
        return res;
      },
    });
  }

  function openCreateBolo() {
    showModal({
      title: 'Create BOLO', submitLabel: 'Create',
      fields: [
        { id: 'title', label: 'BOLO title' },
        { id: 'description', label: 'Description', type: 'textarea' },
        { id: 'plate', label: 'Vehicle plate (optional)', uppercase: true, mono: true, autocomplete: 'plate' },
      ],
      submit: async (v) => {
        if (!v.title || !v.description) return 'Title and description required';
        const res = await callWrite('create-bolo', v, 'BOLO created');
        if (!res) navigateTo('bolos');
        return res;
      },
    });
  }

  function openCreateIncident() {
    showModal({
      title: 'File incident', submitLabel: 'File',
      fields: [
        { id: 'title', label: 'Incident title' },
        { id: 'description', label: 'Description', type: 'textarea' },
        { id: 'location', label: 'Location' },
        { id: 'primary_citizen', label: 'Primary citizen (optional)', autocomplete: 'citizen' },
      ],
      submit: async (v) => {
        if (!v.title) return 'Title required';
        const res = await callWrite('create-incident', v, 'Incident filed');
        if (!res) navigateTo('incidents');
        return res;
      },
    });
  }

  // Client-side GPS waypoint (wasabi has no export — this is a client native)
  async function gpsTo(coords) {
    if (!coords || coords.x == null) { toast('No coordinates on file', 'error'); return; }
    await callLua('set-waypoint', { x: coords.x, y: coords.y });
    toast('GPS waypoint set', 'success');
  }

  // Tooltip text for status values (officers shouldn't have to guess served≠cancelled)
  const STATUS_TIP = {
    active: 'Outstanding / active', open: 'Open — under investigation', pending: 'Pending',
    served: 'Served — subject apprehended', resolved: 'Resolved / closed',
    closed: 'Closed', cancelled: 'Withdrawn — no longer valid', expired: 'Aged out',
    checked_in: 'In evidence storage', checked_out: "In an officer's custody",
    en_route: 'A unit is responding', on_scene: 'A unit is on scene', completed: 'Call completed',
  };

  // True if the active adapter advertises a capability (e.g. fines/licenses).
  // wasabi_mdt sets these false, so dead QB-only buttons get hidden.
  function cap(name) {
    return !!(state.adapter && state.adapter.capabilities && state.adapter.capabilities[name]);
  }

  // Adapter-opt-in surface gating. `capOff` hides a nav page / surface ONLY when
  // the active adapter EXPLICITLY declares the capability false (e.g. lb sets
  // bolos=false). An adapter that simply omits the key is left untouched — so
  // this never regresses wasabi (all true) or qb (omits the wasabi-only keys).
  function capOff(name) {
    return !!(state.adapter && state.adapter.capabilities
      && state.adapter.capabilities[name] === false);
  }

  // Write/action gating. If the adapter declares a `capabilities.writes` map,
  // an action button renders only when its key is true there. Adapters that
  // don't declare `writes` (wasabi/qb) fall back to legacy "always show", so
  // this is purely additive — each adapter opts into precise button gating.
  function capWrite(key) {
    const caps = state.adapter && state.adapter.capabilities;
    const w = caps && caps.writes;
    if (!w) return true;            // adapter didn't declare writes → legacy behavior
    return w[key] === true;
  }

  // A circular avatar: real mugshot <img> when available, CSS initials otherwise.
  function avatarBox(avatar, photos, initials, size) {
    const url = (avatar && avatar.url) || (photos && photos[0] && photos[0].url);
    const box = el('div', { class: 'avatar-box', style: 'width:' + size + 'px; height:' + size + 'px; font-size:' + Math.round(size / 3) + 'px;' });
    if (url) {
      const img = el('img', { class: 'avatar-img', src: url, loading: 'lazy' });
      img.addEventListener('error', () => { box.innerHTML = ''; box.textContent = initials; box.classList.add('avatar-fallback'); });
      img.addEventListener('click', () => openLightbox(url));
      box.appendChild(img);
    } else {
      box.textContent = initials;
      box.classList.add('avatar-fallback');
    }
    return box;
  }

  // ===========================================================================
  // LIST PAGES — his flow: page = searchable list → row → detail + cross-links
  // ===========================================================================

  async function renderList(slot, opts) {
    slot.innerHTML = '';
    const card = el('div', { class: 'card' });

    const toolbar = el('div', { class: 'list-toolbar' });
    let searchInput = null;
    if (opts.searchable) {
      searchInput = el('input', {
        class: 'list-search', type: 'text',
        placeholder: opts.searchPlaceholder || 'Search…',
        autocomplete: 'off', 'data-kb-label': opts.searchPlaceholder || 'Search',
      });
      toolbar.appendChild(el('div', { class: 'list-search-wrap' },
        el('span', { class: 'list-search-ic' }, '⌕'), searchInput));
    } else {
      toolbar.appendChild(el('div', { style: 'flex:1;' }));
    }
    const countEl = el('span', { class: 'list-count' }, '');
    toolbar.appendChild(countEl);
    if (opts.createLabel && opts.onCreate && (!opts.createWrite || capWrite(opts.createWrite))) {
      toolbar.appendChild(el('div', { class: 'btn btn-sm btn-primary', style: 'margin-left:10px; flex:none;', onclick: opts.onCreate }, '+ ' + opts.createLabel));
    }
    card.appendChild(toolbar);

    const body = el('div', { class: 'list-body scroll-list' });
    card.appendChild(body);
    slot.appendChild(card);

    let allItems = [];

    function render(q) {
      // clientFilter pages filter the cached set in-memory; server-search pages
      // already received a filtered set from the server.
      let items = allItems;
      if (opts.clientFilter && q) {
        const ql = q.toLowerCase();
        items = allItems.filter(it => opts.clientFilter(it, ql));
      }
      body.innerHTML = '';
      countEl.textContent = items.length + (items.length === 1 ? ' record' : ' records');
      if (!items.length) { body.appendChild(emptyMsg(opts.empty || 'Nothing found')); return; }
      items.forEach(it => {
        const r = opts.row(it);
        body.appendChild(el('div', { class: 'list-row', onclick: r.onclick || null },
          el('div', { class: 'list-row-main' },
            el('div', { class: 'list-row-title' }, r.title || '—'),
            r.sub ? el('div', { class: 'list-row-sub' }, r.sub) : null,
          ),
          el('div', { class: 'list-row-badges' },
            ...((r.badges || []).map(b => el('span', { class: 'pill ' + (b.cls || 'pill-ghost'), title: b.tip || null }, b.text)))),
        ));
      });
    }

    async function load(q) {
      body.innerHTML = '<div class="list-loading">Loading…</div>';
      const data = await callLua(opts.action, { query: q || '' });
      allItems = (data && data.ok && data.results) || [];
      render(q);
    }

    if (searchInput) {
      let t = null;
      searchInput.addEventListener('input', () => {
        if (t) clearTimeout(t);
        const q = searchInput.value.trim();
        t = setTimeout(() => { if (opts.clientFilter) { render(q); } else { load(q); } }, 220);
      });
    }
    await load('');
  }

  // ----- status/category badge helpers --------------------------------------
  function prettyStatus(s) {
    return s ? String(s).replace(/_/g, ' ').replace(/\b\w/g, c => c.toUpperCase()) : '—';
  }
  function statusBadge(status) {
    if (!status) return [];
    const map = {
      active: 'pill-green', open: 'pill-blue', pending: 'pill-amber',
      served: 'pill-ghost', resolved: 'pill-ghost', closed: 'pill-ghost',
      cancelled: 'pill-red', expired: 'pill-red',
      checked_in: 'pill-green', checked_out: 'pill-amber',
    };
    return [{ text: prettyStatus(status), cls: map[status] || 'pill-ghost', tip: STATUS_TIP[status] || null }];
  }
  function statusBadgeObj(status) { const a = statusBadge(status); return a[0] || null; }
  function catLabel(cat) {
    return ({ felony: 'Felony', misdemeanor: 'Misdemeanor', infraction: 'Infraction' })[cat] || (cat || '—');
  }
  function chargeCatCls(cat) {
    return ({ felony: 'pill-red', misdemeanor: 'pill-amber', infraction: 'pill-ghost' })[cat] || 'pill-ghost';
  }
  function prioCls(p) {
    return ({ high: 'pill-red', medium: 'pill-amber', low: 'pill-ghost' })[p] || 'pill-ghost';
  }
  function citName(c) {
    return c ? ((c.firstname || c.firstName || '?') + ' ' + (c.lastname || c.lastName || '')) : '—';
  }

  // Charge chip label: "Title · $fine · Nmin" (wasabi jail_time is MINUTES — en.lua "Jail Time (minutes)")
  function chargeChip(c) {
    const bits = [c.title || 'Charge'];
    if (c.fine != null && c.fine !== 0) bits.push('$' + c.fine);
    if (c.jail_time != null && c.jail_time !== 0) bits.push(jailStr(c));
    return bits.join(' · ');
  }

  // Notes already inlined on the record (e.g. incident.notes) — render synchronously
  function inlineNotes(title, notes) {
    if (!notes || !notes.length) return null;
    const body = el('div', { class: 'notes-body' });
    notes.forEach(n => body.appendChild(el('div', { class: 'note' },
      el('div', { class: 'note-content' }, n.content || ''),
      el('div', { class: 'note-meta' },
        (n.created_by_name || 'Unknown') + (fmtAgo(n.created_at) ? (' · ' + fmtAgo(n.created_at)) : '')))));
    return el('div', { class: 'detail-section' },
      el('div', { class: 'detail-section-h' }, title || 'Notes'), body);
  }

  // Action button on a detail view → write callback → close + refresh page
  function detailAction(label, cls, action, payload, okMsg) {
    return {
      label: label, cls: cls,
      onclick: async () => {
        const res = await callWrite(action, payload, okMsg);
        if (!res) { hideDetail(); navigateTo(state.nav); }
      },
    };
  }

  // ----- Page renderers ------------------------------------------------------

  async function renderWeapons(slot) {
    return renderList(slot, {
      action: 'weapons', searchable: true,
      searchPlaceholder: 'Search by serial, type, or owner…',
      empty: 'No weapons found',
      createLabel: 'Register weapon', onCreate: openCreateWeapon, createWrite: 'create_weapon',
      row: w => ({
        title: w.weapon_label || w.weapon_type || 'Weapon',
        sub: 'SN ' + (w.serial_number || '—') + ' · ' + (w.owner_name || 'Unknown'),
        badges: w.flagged ? [{ text: 'FLAGGED', cls: 'pill-red' }] : [],
        onclick: () => openWeaponDetail(w),
      }),
    });
  }

  async function renderProperties(slot) {
    return renderList(slot, {
      action: 'properties', searchable: true,
      searchPlaceholder: 'Search by address, type, or owner…',
      empty: 'No properties found',
      createLabel: 'Register property', onCreate: openCreateProperty, createWrite: 'create_property',
      row: p => ({
        title: p.address || 'Property',
        sub: (p.property_label || p.property_type || '—') + ' · ' + (p.owner_name || 'Unknown'),
        badges: p.flagged ? [{ text: 'FLAGGED', cls: 'pill-red' }] : [],
        onclick: () => openPropertyDetail(p),
      }),
    });
  }

  async function renderWarrants(slot) {
    return renderList(slot, {
      action: 'warrants',
      empty: capWrite('create_warrant') ? 'No active warrants'
           : 'No active warrants — warrants are issued from your police MDT and listed here',
      createLabel: 'Issue warrant', onCreate: openCreateWarrant, createWrite: 'create_warrant',
      row: w => ({
        title: w.title || 'Warrant',
        sub: (w.citizen_name || w.citizen_id || '—') + ' · issued by ' + (w.issued_by_name || '—'),
        badges: statusBadge(w.status),
        onclick: () => openWarrantDetail(w),
      }),
    });
  }

  async function renderBolos(slot) {
    return renderList(slot, {
      action: 'bolos',
      empty: capWrite('create_bolo') ? 'No active BOLOs'
           : (capWrite('flag_plate') ? 'No active BOLOs — flag a plate (Vehicles page) to create one'
                                     : 'No active BOLOs'),
      createLabel: 'Create BOLO', onCreate: openCreateBolo, createWrite: 'create_bolo',
      row: b => ({
        title: b.title || 'BOLO',
        sub: b.plate ? ('Plate ' + b.plate) : (b.description || '—'),
        badges: statusBadge(b.status),
        onclick: () => openBoloDetail(b),
      }),
    });
  }

  async function renderIncidents(slot) {
    return renderList(slot, {
      action: 'incidents', empty: 'No incidents',
      createLabel: 'File incident', onCreate: openCreateIncident, createWrite: 'create_incident',
      row: i => ({
        title: (i.incident_number ? ('#' + i.incident_number + ' · ') : '') + (i.title || 'Incident'),
        sub: (i.location || '—') + ' · by ' + (i.created_by_name || '—'),
        badges: statusBadge(i.status),
        onclick: () => openIncidentDetail(i),
      }),
    });
  }

  async function renderEvidence(slot) {
    return renderList(slot, {
      action: 'evidence-list', empty: 'No evidence',
      createLabel: 'Add evidence', onCreate: openCreateEvidence, createWrite: 'create_evidence',
      row: e => ({
        title: (e.evidence_number ? (e.evidence_number + ' · ') : '') + (e.description || e.evidence_type || 'Evidence'),
        sub: (e.evidence_type || '—') + ' · ' + (e.storage_location || 'no location'),
        badges: statusBadge(e.status),
        onclick: () => openEvidenceDetail(e),
      }),
    });
  }

  async function renderCharges(slot) {
    return renderList(slot, {
      action: 'charges',
      searchable: true,
      searchPlaceholder: 'Search penal code by title or category…',
      clientFilter: (c, q) => ((c.title || '') + ' ' + (c.category || '') + ' ' + (c.description || '')).toLowerCase().includes(q),
      empty: 'No charge definitions yet',
      createLabel: 'New charge', onCreate: openCreateCharge, createWrite: 'create_charge',
      row: c => ({
        title: c.title || 'Charge',
        sub: '$' + (c.fine || 0) + ' · ' + (jailStr(c) || '0 min'),
        badges: [
          c.severity ? { text: String(c.severity).toUpperCase(),
            cls: (/felony/i.test(c.severity) ? 'pill-red' : /misdemean/i.test(c.severity) ? 'pill-amber' : 'pill-ghost') } : null,
          c.category ? { text: catLabel(c.category), cls: chargeCatCls(c.category) } : null,
        ].filter(Boolean),
        onclick: () => openChargeDetail(c),
      }),
    });
  }

  async function renderAnnouncements(slot) {
    return renderList(slot, {
      action: 'announcements', empty: 'No announcements',
      createLabel: 'Post announcement', onCreate: openCreateAnnouncement, createWrite: 'create_announcement',
      row: a => ({
        title: a.title || 'Announcement',
        sub: a.author || a.created_by_name || '—',
        badges: a.priority ? [{ text: String(a.priority).toUpperCase(), cls: prioCls(a.priority) }] : [],
        onclick: () => showDetail({
          title: a.title || 'Announcement',
          badge: a.priority ? { text: String(a.priority).toUpperCase(), cls: prioCls(a.priority) } : null,
          sections: [kvSection('Announcement', [
            ['Author', a.author || a.created_by_name],
            ['Content', a.content || a.description || a.body],
          ])],
        }),
      }),
    });
  }

  async function renderDispatch(slot) {
    return renderList(slot, {
      action: 'dispatches',
      empty: 'No active calls. New 911s and broadcasts appear here in real time.',
      row: d => ({
        title: d.title || d.type || 'Dispatch',
        sub: (d.location || '—') + (d.description ? (' · ' + d.description) : ''),
        badges: [
          (d.priority != null) ? { text: 'P' + d.priority, cls: (d.priority >= 4 ? 'pill-red' : d.priority >= 3 ? 'pill-amber' : 'pill-green'), tip: 'Priority ' + d.priority + ' of 5' } : null,
          d.status ? { text: prettyStatus(d.status), cls: 'pill-ghost', tip: STATUS_TIP[d.status] || null } : null,
        ].filter(Boolean),
        onclick: () => openDispatchDetail(d),
      }),
    });
  }

  // ----- Report-type detail views (with working lifecycle actions) ----------

  async function openWarrantDetail(arg) {
    // Always fetch the FULL record by id — list/rap-sheet objects are partial
    // (no resolved subject), which is why the detail showed no person.
    const wid = (arg && typeof arg === 'object') ? arg.id : arg;
    let w = null;
    if (wid != null) { const d = await callLua('warrant', { id: wid }); w = (d && d.ok) ? d.warrant : null; }
    if (!w && arg && typeof arg === 'object') w = arg;   // fallback to the row object
    if (!w) { toast('Warrant not found', 'error'); return; }
    const charges = (w.linked_charges || []).map(lc => lc.charge || lc);
    const cits = (w.linked_citizens || []).map(x => x.citizen || x);
    const officers = (w.linked_officers || []).map(x => x.officer || x);
    const actions = [];
    if (w.status === 'active') {
      if (capWrite('serve_warrant'))  actions.push(detailAction('Serve warrant', 'btn-primary', 'serve-warrant', { id: w.id }, 'Warrant served'));
      if (capWrite('cancel_warrant')) actions.push(detailAction('Cancel warrant', 'btn-danger', 'cancel-warrant', { id: w.id }, 'Warrant cancelled'));
      if (capWrite('link_records'))   actions.push({ label: 'Add charge', cls: 'btn-ghost', onclick: () => openLinkCharge('warrant', w.id) });
    }
    showDetail({
      title: w.title || 'Warrant',
      badge: statusBadgeObj(w.status),
      bookmark: { type: 'warrant', id: w.id, label: w.title || 'Warrant', sub: w.citizen_name || prettyStatus(w.status) },
      sections: [
        kvSection('Subject', [
          ['Citizen', w.citizen_name || w.citizen_id, w.citizen_id ? () => openEntity('citizen', w.citizen_id) : null],
          ['Date of birth', w.citizen_dob],
        ]),
        kvSection('Warrant', [
          ['Status', prettyStatus(w.status)],
          ['Description', w.description],
          ['Issued by', w.issued_by_name],
          ['Issued', fmtDate(w.created_at)],
          ['Served by', w.served_by_name],
          ['Served', fmtDate(w.served_at)],
          ['Property', w.property_address, w.property_id ? () => openEntity('property', w.property_id) : null],
        ]),
        charges.length ? chipRow('Linked charges',
          charges.map(c => ({ icon: '⚖', label: chargeChip(c), onclick: () => openChargeDetail(c) }))) : null,
        cits.length ? chipRow('Linked citizens',
          cits.map(c => ({ icon: '👤', label: citName(c), onclick: () => openEntity('citizen', c.identifier || c.cid || c.citizen_id) }))) : null,
        officers.length ? chipRow('Involved officers',
          officers.map(o => ({ icon: '🚔', label: o.name || o.callsign || 'Officer' }))) : null,
        notesSection('warrant', w.id),
      ],
      actions: actions,
    });
  }

  async function openBoloDetail(arg) {
    const b = await ensureObj(arg, 'bolo', 'bolo');
    if (!b) { toast('BOLO not found', 'error'); return; }
    const actions = [];
    if (b.status === 'active' && capWrite('resolve_bolo')) {
      actions.push(detailAction('Resolve BOLO', 'btn-primary', 'resolve-bolo', { id: b.id }, 'BOLO resolved'));
    }
    showDetail({
      title: b.title || 'BOLO',
      badge: statusBadgeObj(b.status),
      bookmark: { type: 'bolo', id: b.id, label: b.title || 'BOLO', sub: b.plate || prettyStatus(b.status) },
      sections: [
        kvSection('BOLO', [
          ['Status', prettyStatus(b.status)],
          ['Description', b.description],
          ['Plate', b.plate, b.plate ? () => openEntity('vehicle', b.plate) : null],
          ['Vehicle', b.vehicle_model],
          ['Owner', b.vehicle_owner],
          ['Issued by', b.issued_by_name],
          ['Issued', fmtDate(b.created_at)],
          ['Resolved by', b.resolved_by_name],
          ['Resolved', fmtDate(b.resolved_at)],
        ]),
        notesSection('bolo', b.id),
      ],
      actions: actions,
    });
  }

  async function openIncidentDetail(arg) {
    const i = await ensureObj(arg, 'incident', 'incident');
    if (!i) { toast('Incident not found', 'error'); return; }
    const charges = (i.linked_charges || []);   // flattened charge fields + link_metadata
    const cits = (i.linked_citizens || []).map(x => x.citizen || x);
    const vehs = (i.linked_vehicles || []).map(x => x.vehicle || x);
    const evs  = (i.linked_evidence || []).map(x => x.evidence || x);
    const officers = (i.linked_officers || []).map(x => x.officer || x);
    const actions = [];
    if (i.status !== 'closed') {
      if (capWrite('close_incident')) actions.push(detailAction('Close incident', 'btn-primary', 'close-incident', { id: i.id }, 'Incident closed'));
      if (capWrite('link_records'))   actions.push({ label: 'Add charge', cls: 'btn-ghost', onclick: () => openLinkCharge('incident', i.id) });
    }

    // Per-charge fine/jail breakdown (base + per-charge adjustments from link_metadata)
    function chargeBreakdown() {
      if (!charges.length) return null;
      const sec = el('div', { class: 'detail-section' },
        el('div', { class: 'detail-section-h' }, 'Charges (' + charges.length + ')'));
      charges.forEach(c => {
        const lm = c.link_metadata || {};
        const fine = lm.adjusted_fine != null ? lm.adjusted_fine : c.fine;
        const jail = lm.adjusted_jail != null ? lm.adjusted_jail : c.jail_time;
        const adjusted = (lm.adjusted_fine != null || lm.adjusted_jail != null || lm.fine_reduction || lm.jail_reduction);
        sec.appendChild(el('div', { class: 'charge-row kv-link', onclick: () => openChargeDetail(c) },
          el('div', { style: 'flex:1; min-width:0;' },
            el('div', { class: 'charge-row-t' }, c.title || 'Charge'),
            el('div', { class: 'charge-row-s' }, catLabel(c.category) + (adjusted ? ' · adjusted' : ''))),
          el('div', { class: 'charge-row-amt' },
            el('div', null, '$' + (fine || 0)),
            el('div', { class: 'charge-row-jail' }, (jail || 0) + ' min')),
        ));
      });
      return sec;
    }

    showDetail({
      title: (i.incident_number ? ('#' + i.incident_number + ' · ') : '') + (i.title || 'Incident'),
      badge: statusBadgeObj(i.status),
      bookmark: { type: 'incident', id: i.id, label: (i.incident_number ? ('#' + i.incident_number + ' ') : '') + (i.title || 'Incident'), sub: prettyStatus(i.status) },
      sections: [
        kvSection('Incident', [
          ['Status', prettyStatus(i.status)],
          ['Location', i.location],
          ['Description', i.description],
          ['Created by', i.created_by_name],
          ['Created', fmtDate(i.created_at)],
          ['Closed by', i.closed_by_name],
          ['Closed', fmtDate(i.closed_at)],
        ]),
        i.primary_citizen ? kvSection('Charged', [
          ['Citizen', i.primary_citizen_data ? citName(i.primary_citizen_data) : i.primary_citizen,
            () => openEntity('citizen', i.primary_citizen)],
        ]) : null,
        chargeBreakdown(),
        (i.total_fine != null || i.total_jail_time != null) ? kvSection('Penalty total', [
          ['Total fine', i.total_fine != null ? ('$' + i.total_fine) : null],
          ['Total jail', i.total_jail_time != null ? (i.total_jail_time + ' min') : null],
          (i.fine_reduction || i.jail_reduction) ? ['Reductions', (i.fine_reduction || 0) + '% fine · ' + (i.jail_reduction || 0) + '% jail'] : null,
          (i.manual_fine || i.manual_jail) ? ['Manual override', [i.manual_fine ? 'fine' : null, i.manual_jail ? 'jail' : null].filter(Boolean).join(' + ')] : null,
        ]) : null,
        cits.length ? chipRow('Involved citizens',
          cits.map(c => ({ icon: '👤', label: citName(c), onclick: () => openEntity('citizen', c.identifier || c.cid || c.citizen_id) }))) : null,
        vehs.length ? chipRow('Involved vehicles',
          vehs.map(v => ({ icon: '🚗', label: v.plate || '—', onclick: () => openEntity('vehicle', v.plate) }))) : null,
        officers.length ? chipRow('Involved officers',
          officers.map(o => ({ icon: '🚔', label: o.name || o.callsign || 'Officer' }))) : null,
        evs.length ? chipRow('Linked evidence',
          evs.map(e => ({ icon: '🔬', label: e.evidence_number || e.description || 'Evidence', onclick: () => openEntity('evidence', e.id) }))) : null,
        inlineNotes('Incident notes', i.notes),
      ],
      actions: actions,
    });
  }

  async function openEvidenceDetail(arg) {
    const e = await ensureObj(arg, 'evidence', 'evidence');
    if (!e) { toast('Evidence not found', 'error'); return; }
    const coc = (e.chain_of_custody || []);
    const lc = (e.linked_citizens || []).map(x => x.citizen || x);
    const lv = (e.linked_vehicles || []).map(x => x.vehicle || x);
    const lw = (e.linked_weapons || []).map(x => x.weapon || x);
    const lp = (e.linked_properties || []).map(x => x.property || x);
    const actions = [];
    if (e.status === 'checked_in' && capWrite('checkout_evidence')) {
      actions.push({ label: 'Check out', cls: 'btn-primary',
        onclick: () => openCustodyModal('checkout-evidence', e.id, 'Check out evidence', 'Evidence checked out') });
    } else if (e.status === 'checked_out' && capWrite('checkin_evidence')) {
      actions.push({ label: 'Check in', cls: 'btn-primary',
        onclick: () => openCustodyModal('checkin-evidence', e.id, 'Check in evidence', 'Evidence checked in') });
    }
    // Chain of custody — real entry fields: action, officer_name, notes, timestamp (NO location)
    const cocSection = coc.length ? (function () {
      const sec = el('div', { class: 'detail-section' },
        el('div', { class: 'detail-section-h' }, 'Chain of custody (' + coc.length + ')'));
      coc.forEach(en => sec.appendChild(el('div', { class: 'coc-row' },
        el('div', { class: 'coc-action' }, prettyStatus(en.action || '—')),
        el('div', { class: 'coc-main' },
          el('div', null, (en.officer_name || 'Unknown') + (fmtDate(en.timestamp) ? (' · ' + fmtDate(en.timestamp)) : '')),
          en.notes ? el('div', { class: 'coc-note' }, en.notes) : null))));
      return sec;
    })() : null;
    showDetail({
      title: (e.evidence_number ? (e.evidence_number + ' · ') : '') + (e.description || 'Evidence'),
      badge: statusBadgeObj(e.status),
      bookmark: { type: 'evidence', id: e.id, label: e.evidence_number || e.description || 'Evidence', sub: prettyStatus(e.status) },
      sections: [
        photoSection('Photos', e.photos, e.avatar),
        kvSection('Evidence', [
          ['Status', prettyStatus(e.status)],
          ['Type', e.evidence_type],
          ['Description', e.description],
          ['Found at', e.location_found],
          ['Stored at', e.storage_location],
          ['Collected by', e.collected_by_name],
          ['Collected', fmtDate(e.created_at)],
          ['Notes', e.notes],
        ]),
        lc.length ? chipRow('Linked citizens', lc.map(c => ({ icon: '👤', label: citName(c), onclick: () => openEntity('citizen', c.identifier || c.cid || c.citizen_id) }))) : null,
        lv.length ? chipRow('Linked vehicles', lv.map(v => ({ icon: '🚗', label: v.plate || '—', onclick: () => openEntity('vehicle', v.plate) }))) : null,
        lw.length ? chipRow('Linked weapons', lw.map(w => ({ icon: '🔫', label: w.weapon_label || w.serial_number || 'Weapon', onclick: () => openWeaponDetail(w) }))) : null,
        lp.length ? chipRow('Linked properties', lp.map(p => ({ icon: '🏠', label: p.address || 'Property', onclick: () => openEntity('property', p.id) }))) : null,
        cocSection,
        notesSection('evidence', e.id),
      ],
      actions: actions,
    });
  }

  async function openChargeDetail(arg) {
    const c = await ensureObj(arg, 'charge', 'charge');
    if (!c) { toast('Charge not found', 'error'); return; }
    const usage = await callLua('charge-usage', { id: c.id });
    const warrants = (usage && usage.ok && usage.warrants) || [];
    const incidents = (usage && usage.ok && usage.incidents) || [];
    const appliedChips = [
      ...warrants.map(w => ({ icon: '📛', label: (w.title || 'Warrant') + (w.citizen ? (' · ' + w.citizen) : ''), onclick: () => openEntity('warrant', w.id) })),
      ...incidents.map(i => ({ icon: '📋', label: (i.number ? ('#' + i.number + ' ') : '') + (i.title || 'Incident'), onclick: () => openEntity('incident', i.id) })),
    ];
    showDetail({
      title: c.title || 'Charge',
      badge: c.category ? { text: catLabel(c.category), cls: chargeCatCls(c.category) } : null,
      bookmark: { type: 'charge', id: c.id, label: c.title || 'Charge', sub: catLabel(c.category) },
      sections: [
        kvSection('Charge', [
          ['Category', catLabel(c.category)],
          ['Description', c.description],
          ['Fine', c.fine != null ? ('$' + c.fine) : null],
          ['Jail time', jailStr(c)],
          ['Created by', c.created_by_name],
          ['Created', fmtDate(c.created_at)],
        ]),
        appliedChips.length
          ? chipRow('Applied in', appliedChips)
          : el('div', { class: 'detail-note' },
              'Penal-code definition — not currently applied to any active warrant or incident. Charges are applied to people via warrants & incidents.'),
      ],
    });
  }

  function openDispatchDetail(d) {
    if (!d || typeof d !== 'object') return;
    const assigned = d.assigned_officers || {};
    const assignedList = Array.isArray(assigned) ? assigned : Object.keys(assigned).map(k => assigned[k]);
    const hasCoords = d.coords && d.coords.x != null && !(d.coords.x === 0 && d.coords.y === 0);
    const actions = capWrite('respond_dispatch') ? [
      detailAction('En route', 'btn-ghost', 'respond-dispatch', { id: d.id, status: 'en_route' }, 'Marked en route'),
      detailAction('On scene', 'btn-ghost', 'respond-dispatch', { id: d.id, status: 'on_scene' }, 'Marked on scene'),
      detailAction('Complete', 'btn-primary', 'respond-dispatch', { id: d.id, status: 'completed' }, 'Dispatch completed'),
    ] : [];
    if (hasCoords) actions.unshift({ label: 'Set GPS', cls: 'btn-ghost', onclick: () => gpsTo(d.coords) });

    const assignedSection = assignedList.length ? (function () {
      const sec = el('div', { class: 'detail-section' },
        el('div', { class: 'detail-section-h' }, 'Assigned units (' + assignedList.length + ')'));
      assignedList.forEach(o => sec.appendChild(el('div', { class: 'kv-row' },
        el('div', { class: 'kv-k' }, o.name || o.callsign || 'Unit'),
        el('div', { class: 'kv-v' }, prettyStatus(o.status || 'assigned')))));
      return sec;
    })() : null;

    showDetail({
      title: d.title || d.type || 'Dispatch',
      badge: (d.priority != null) ? { text: 'PRIORITY ' + d.priority, cls: (d.priority >= 4 ? 'pill-red' : d.priority >= 3 ? 'pill-amber' : 'pill-green'), tip: 'Priority ' + d.priority + ' of 5' } : null,
      sections: [
        kvSection('Dispatch', [
          ['Type', d.type],
          ['Status', d.status ? prettyStatus(d.status) : null],
          ['Location', d.location],
          ['Description', d.description],
          ['Created by', d.created_by_name],
          ['Time', fmtAgo(d.created_at)],
        ]),
        assignedSection,
      ],
      actions: actions,
    });
  }

  // ---------------------------------------------------------------------------
  // Autocomplete attach — wires an input field to a server-side suggestion fn.
  // source: async (query) → [{ value, label, sub? }]
  // ---------------------------------------------------------------------------

  function attachAutocomplete(input, source) {
    if (!input || input.parentNode == null) return;
    const dropdown = el('div', { class: 'autocomplete-dropdown' });
    input.parentNode.appendChild(dropdown);
    let timer = null;

    input.addEventListener('input', () => {
      if (timer) clearTimeout(timer);
      const q = input.value.trim();
      if (q.length < 2) {
        dropdown.classList.remove('open');
        dropdown.innerHTML = '';
        return;
      }
      timer = setTimeout(async () => {
        const items = await source(q);
        dropdown.innerHTML = '';
        if (!items || items.length === 0) {
          dropdown.classList.remove('open');
          return;
        }
        items.slice(0, 6).forEach(item => {
          dropdown.appendChild(el('div', {
            class: 'autocomplete-item',
            onmousedown: (ev) => {
              ev.preventDefault();
              input.value = item.value;
              dropdown.classList.remove('open');
              dropdown.innerHTML = '';
              kbRefreshPreview();
            },
          },
            el('div', { class: 'ac-label' }, item.label),
            item.sub ? el('div', { class: 'ac-sub' }, item.sub) : null,
          ));
        });
        dropdown.classList.add('open');
      }, 250);
    });

    // Hide when input blurs (small delay so click registers)
    input.addEventListener('blur', () => {
      setTimeout(() => dropdown.classList.remove('open'), 150);
    });
  }

  // Builders for the two suggestion sources we use
  async function suggestCitizens(q) {
    const data = await callLua('search-citizen', { query: q });
    if (!data || !data.ok) return [];
    return (data.results || []).map(r => ({
      value: r.cid,
      label: ((r.firstName || '') + ' ' + (r.lastName || '')).trim() || '—',
      sub:   'CID ' + (r.cid || '?') + (r.phone ? ' · ' + r.phone : ''),
    }));
  }

  async function suggestPlates(q) {
    const data = await callLua('plate-suggest', { query: q });
    if (!data || !data.ok) return [];
    return (data.results || []).map(r => ({
      value: r.plate,
      label: r.plate,
      sub:   r.model || '?',
    }));
  }

  // ===========================================================================
  // WRITE ACTIONS — one openX function per modal
  // ===========================================================================

  // Returns null on success (caller can toast their own message), or error string.
  // If successMsgFn is a function, it's called with the full response so the
  // caller can compose a richer toast (e.g. include the fine method).
  async function callWrite(action, payload, successMsg) {
    const data = await callLua(action, payload);
    if (!data) return 'no response from server';
    if (!data.ok) return data.reason || 'failed';
    if (typeof successMsg === 'function') {
      const txt = successMsg(data);
      if (txt) toast(txt, 'success');
    } else if (successMsg) {
      toast(successMsg, 'success');
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Cross-view navigation helpers — click a CID/plate anywhere → jump + load
  // ---------------------------------------------------------------------------

  // Cross-link helpers — open the entity as a stacked modal (no page jump).
  function gotoCitizen(cid) { if (cid) openCitizenDetail(cid); }
  function gotoVehicle(plate) { if (plate) openVehicleDetail(String(plate).toUpperCase()); }

  // Quick unflag with no confirmation modal (caller already had context)
  async function quickUnflag(plate) {
    if (!plate) return;
    const data = await callLua('unflag-plate', { plate: String(plate).toUpperCase() });
    if (!data || !data.ok) { toast(data && data.reason || 'unflag failed', 'error'); return; }
    toast('Plate ' + plate + ' unflagged', 'success');
    refreshAfterWrite();
  }

  // After a successful write, re-render the active view while preserving
  // the current lookup context (plate in Vehicles, citizen in Citizens).
  async function refreshAfterWrite() {
    // If a detail modal is open, it's the active context — refresh it in place.
    const top = detailStack[detailStack.length - 1];
    if (top && top.bookmark && top.bookmark.id != null) {
      return openEntity(top.bookmark.type, top.bookmark.id);
    }
    const nav = state.nav;
    if (nav === 'vehicles') {
      const oldInput = document.getElementById('veh-plate-input');
      const lastPlate = oldInput ? oldInput.value : '';
      await navigateTo('vehicles');
      if (lastPlate) {
        const newInput = document.getElementById('veh-plate-input');
        if (newInput) {
          newInput.value = lastPlate;
          vehDoLookup(lastPlate);
        }
      }
    } else if (nav === 'citizens' && state.data.citizen && state.data.citizen.cid) {
      citLoadDetail(state.data.citizen.cid);
    } else if (nav === 'dashboard' || nav === 'officers') {
      navigateTo(nav);
    }
  }

  function openIssueFineModal(presetCid) {
    showModal({
      title: 'Issue fine',
      submitLabel: 'Charge $',
      danger: true,
      fields: [
        { id: 'cid',    label: 'Target CID',  placeholder: 'Type name or CID...', value: presetCid || '',
          mono: true, uppercase: true, autocomplete: 'citizen',
          hint: 'Type 2+ characters to search. Click a result to select.' },
        { id: 'amount', label: 'Amount ($)',  placeholder: '500', type: 'number' },
        { id: 'reason', label: 'Reason',      placeholder: 'Speeding, reckless driving...', type: 'textarea' },
      ],
      submit: async (v) => {
        if (!v.cid)    return 'CID required';
        if (!v.amount) return 'amount required';
        const n = Number(v.amount);
        if (!isFinite(n) || n <= 0) return 'amount must be a positive number';
        const result = await callWrite('issue-fine',
          { cid: v.cid, amount: n, reason: v.reason },
          (resp) => {
            const m = resp && resp.method;
            if (m === 'invoice')   return 'Fine invoice sent: $' + n.toLocaleString();
            if (m === 'cash')      return 'Fined $' + n.toLocaleString() + ' (cash)';
            return 'Fined $' + n.toLocaleString() + ' (bank)';
          });
        if (!result) refreshAfterWrite();
        return result;
      },
    });
  }

  function openBroadcastModal() {
    showModal({
      title: '911 broadcast',
      submitLabel: 'Broadcast',
      fields: [
        { id: 'message', label: 'Alert message', placeholder: 'Robbery in progress at...', type: 'textarea',
          hint: 'Sent to all on-duty officers via dispatch' },
      ],
      submit: async (v) => {
        if (!v.message || v.message.trim().length < 3) return 'message required';
        return await callWrite('broadcast-911', { message: v.message }, 'Broadcast sent');
      },
    });
  }

  function openFlagPlateModal(presetPlate) {
    showModal({
      title: 'Flag plate · add to BOLO',
      submitLabel: 'Flag',
      danger: true,
      fields: [
        { id: 'plate',  label: 'License plate', placeholder: 'Type plate prefix...', value: presetPlate || '',
          uppercase: true, mono: true, autocomplete: 'plate',
          hint: 'Type 2+ characters to search. Click a result to select.' },
        { id: 'reason', label: 'Reason',        placeholder: 'Stolen, armed & dangerous...', type: 'textarea' },
      ],
      submit: async (v) => {
        if (!v.plate) return 'plate required';
        const result = await callWrite('flag-plate',
          { plate: v.plate.toUpperCase(), reason: v.reason },
          'Plate ' + v.plate.toUpperCase() + ' flagged');
        if (!result) refreshAfterWrite();
        return result;
      },
    });
  }

  function openUnflagModal(plate) {
    showModal({
      title: 'Unflag plate',
      submitLabel: 'Confirm',
      fields: [
        { id: 'plate', label: 'License plate', value: plate || '',
          uppercase: true, mono: true, autocomplete: 'plate',
          hint: 'This will remove the BOLO immediately' },
      ],
      submit: async (v) => {
        if (!v.plate) return 'plate required';
        const result = await callWrite('unflag-plate',
          { plate: v.plate.toUpperCase() },
          'Plate ' + v.plate.toUpperCase() + ' unflagged');
        if (!result) refreshAfterWrite();
        return result;
      },
    });
  }

  function openLicenseModal(cid, current) {
    current = current || {};
    showModal({
      title: 'Manage licenses',
      submitLabel: 'Apply',
      fields: [
        { id: 'cid',     label: 'Target CID', value: cid || '',
          mono: true, uppercase: true, autocomplete: 'citizen',
          hint: 'Type 2+ characters to search citizens' },
        { id: 'license', label: 'License type', type: 'select',
          options: [
            { value: 'driver',   label: 'Driver'   + (current.driver   ? ' (granted)' : ' (none)') },
            { value: 'weapon',   label: 'Weapon'   + (current.weapon   ? ' (granted)' : ' (none)') },
            { value: 'business', label: 'Business' + (current.business ? ' (granted)' : ' (none)') },
          ] },
        { id: 'action',  label: 'Action', type: 'select',
          options: [
            { value: 'grant',  label: 'Grant'  },
            { value: 'revoke', label: 'Revoke' },
          ] },
      ],
      submit: async (v) => {
        if (!v.cid) return 'CID required';
        const action = v.action === 'revoke' ? 'revoke-license' : 'grant-license';
        const result = await callWrite(action,
          { cid: v.cid, license: v.license },
          v.license + ' ' + (v.action === 'revoke' ? 'revoked' : 'granted'));
        if (!result) refreshAfterWrite();
        return result;
      },
    });
  }

  // ----- Boot --------------------------------------------------------------
  document.addEventListener('DOMContentLoaded', () => {
    showView('idle');

    document.addEventListener('keydown', (e) => {
      if (e.key === 'Escape') {
        if (kb.visible)  { kbHide();    return; }
        if (modalOpen)   { hideModal();  return; }    // form modal sits ON TOP of detail
        if (detailOpen)  { detailBack(); return; }    // pop one detail; closes at root
        callLua('exit', {});
      }
    });

    // Detail overlay: back pops one view, × / click-outside closes the stack
    const detailBackBtn = document.getElementById('detail-back');
    if (detailBackBtn) detailBackBtn.addEventListener('click', detailBack);
    const detailClose = document.getElementById('detail-close');
    if (detailClose) detailClose.addEventListener('click', hideDetail);
    const detailBackdrop = document.getElementById('detail-backdrop');
    if (detailBackdrop) detailBackdrop.addEventListener('mousedown', (ev) => {
      if (ev.target === detailBackdrop) hideDetail();
    });

    // Global search: close the dropdown when clicking anywhere outside the box.
    // (Result items live inside .gsearch, so their own mousedown fires first.)
    document.addEventListener('mousedown', (ev) => {
      if (!ev.target.closest || !ev.target.closest('.gsearch')) closeGsearch();
      if (!ev.target.closest || !ev.target.closest('.dropdown')) {
        $$('.dropdown.open').forEach(d => d.classList.remove('open'));
      }
    });

    // Mouse-down on an input → open the (invisible) NUI overlay and mark
    // the input as the mirror target. We use mousedown (not focusin) so a
    // second click on the SAME input reopens the NUI session even when it
    // never lost focus. We DON'T blur after — keeping native focus gives us
    // the :focus styling (border highlight + glow) AND the native blinking
    // caret for free.
    //
    // Clicks that don't hit an input clear kb.active so the previous input
    // stops showing the "active" look once the player moves on.
    document.addEventListener('mousedown', (e) => {
      const t = e.target && e.target.closest && e.target.closest('input, textarea');
      if (t) {
        kb.active = t;
        callLua('open-input', {
          mode:    state.mode,
          label:   t.getAttribute('data-kb-label') || t.placeholder || t.name || 'Input',
          current: t.value || '',
        });
      } else if (kb.active) {
        try { kb.active.blur(); } catch (_) {}
        kb.active = null;
      }
    });

    // "Done" button (delegated, since the bar is built statically)
    const done = document.getElementById('kb-done');
    if (done) done.addEventListener('mousedown', (ev) => { ev.preventDefault(); kbHide(); });

    // "Paste" button on keyboard head — inject state.clipboard into active input
    const pasteBtn = document.getElementById('kb-paste');
    if (pasteBtn) pasteBtn.addEventListener('mousedown', (ev) => {
      ev.preventDefault();
      clipPaste();
    });

    // Global click-to-copy on any .copyable element.
    // Capture phase so we can stop the click before reaching parent row handlers
    // (e.g. clicking a CID inside an Officer row should copy, not navigate).
    document.addEventListener('click', (e) => {
      const t = e.target.closest('.copyable');
      if (!t) return;
      e.preventDefault();
      e.stopPropagation();
      const txt = t.getAttribute('data-copy') || t.textContent || '';
      clipCopy(txt);
    }, true);

    refreshClipPreview();
  });

})();
