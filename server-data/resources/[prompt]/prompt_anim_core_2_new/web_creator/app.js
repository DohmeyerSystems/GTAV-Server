// anim_core · Gym Builder — NUI panel
// Ported from the approved mockup (C:\temp\anim_core_creator_ui\index.html).
// STATE is populated entirely by the host (client Lua, via postMessage);
// there is no hard-coded data. See task-4-brief.md for the message/callback
// protocol this file implements.

// per-equipment icon map — preserved verbatim from the mockup
const FA={bench:'fa-dumbbell',vin_chu:'fa-hand-fist',leg_press:'fa-shoe-prints',speedbag:'fa-hand-fist',
  gymbike:'fa-person-biking',gymlatpull:'fa-arrows-down-to-line',gymrowpull:'fa-arrows-left-right',gymspeedbag:'fa-hand-back-fist'};
function faIcon(t){return `<i class="fa-solid ${FA[t]||'fa-dumbbell'}"></i>`;}

const dumbbell='<i class="fa-solid fa-dumbbell"></i>';
const ic={move:'<i class="fa-solid fa-up-down-left-right"></i>',
  trash:'<i class="fa-solid fa-trash"></i>',
  pencil:'<i class="fa-solid fa-pen"></i>'};

// live state — replaced wholesale by 'open'/'refresh' messages from the host
let STATE={groups:[],config:[],scripts:{}};
// {type: label} equipment catalogue — replaced by 'setEquipment' messages
let EQUIP={};
let selectedName=null;
let searchQuery='';

// ---------------------------------------------------------------------------
// NUI plumbing
// ---------------------------------------------------------------------------
// NOTE: do NOT name this GetParentResourceName — that shadows FiveM's injected
// native and calling it here would recurse into itself (stack overflow).
function resName(){
  return (typeof window.GetParentResourceName === 'function')
    ? window.GetParentResourceName() : 'prompt_anim_core_2_new';
}

async function post(name, body) {
  try {
    const res = await fetch(`https://${resName()}/${name}`, {
      method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body || {})
    });
    return await res.json().catch(() => ({ ok:false }));
  } catch (e) {
    return { ok:false };
  }
}

function show(v){ document.getElementById('gbApp').classList.toggle('hidden', !v); }

window.addEventListener('message', (e) => {
  const m = e.data;
  if (!m || !m.action) return;
  if (m.action === 'open')          { STATE = m.data || STATE; show(true); render(); }
  else if (m.action === 'refresh')  { STATE = m.data || STATE; render(); }
  else if (m.action === 'close')    { show(false); }
  else if (m.action === 'hide')     { show(false); }   // temporarily hide while placing in-world
  else if (m.action === 'show')     { show(true); }     // restore after placement
  else if (m.action === 'setEquipment') { EQUIP = m.data || {}; }
  else if (m.action === 'shop:overlay') { document.getElementById('shopFrame').classList.toggle('hidden', !m.show); }
  else if (m.action === 'buffs:set')    { renderBuffs(m.data || []); }
  else if (m.action === 'buffs:place')  { const h = document.getElementById('buffHud');
    h.className = 'buff-hud ' + (m.position || 'top-right'); }
  else if (m.action === 'shop:state')   { const f = document.getElementById('shopFrame'); if (f && f.contentWindow) f.contentWindow.postMessage(m, '*'); }
});

// ── buff HUD ────────────────────────────────────────────────────────────────
// One dial per active buff: an icon inside a ring that drains as it runs out.
// Lua owns the state and sends the whole list once a second while any is up.
const RING = 2 * Math.PI * 26;   // r=26 in the svg below

function renderBuffs(list) {
  const hud = document.getElementById('buffHud');
  if (!hud) return;
  hud.innerHTML = list.map(b => {
    const left = Math.max(0, Math.min(1, b.remaining / b.total));
    const mins = Math.floor(b.remaining / 60), secs = b.remaining % 60;
    const time = mins > 0 ? mins + 'm' : secs + 's';
    return `
      <div class="buff" title="${b.label}">
        <svg viewBox="0 0 60 60">
          <circle class="track" cx="30" cy="30" r="26"></circle>
          <circle class="fill" cx="30" cy="30" r="26" stroke="${b.colour}"
                  stroke-dasharray="${RING}" stroke-dashoffset="${RING * (1 - left)}"></circle>
        </svg>
        <i class="fa-solid ${b.icon}" style="color:${b.colour}"></i>
        <span class="t">${time}</span>
      </div>`;
  }).join('');
}

document.addEventListener('keydown', (e) => {
  if (e.key !== 'Escape') return;
  if (document.getElementById('gbApp').classList.contains('hidden')) return; // panel not open
  const openOverlay = document.querySelector('#gbApp .overlay.show');
  if (openOverlay) { openOverlay.classList.remove('show'); return; }
  post('gb:close');
});

// ---------------------------------------------------------------------------
// Render
// ---------------------------------------------------------------------------
function allLocations(){
  return [...STATE.groups, ...STATE.config, ...Object.values(STATE.scripts || {}).flat()];
}
function findLoc(n){ return allLocations().find(l=>l.name===n); }
function select(n){ selectedName=n; render(); }

function metaLine(l){
  const parts=[`${l.props.length} props`];
  if(l.autoload)parts.push('auto');
  if(l.requireMembership)parts.push('members');
  if(l.blip)parts.push('blip');
  return parts.map((p,i)=>i===0?`<span>${p}</span>`:`<span class="sep">·</span><span class="flag">${p}</span>`).join(' ');
}
function locRow(l){
  const act=(selectedName===l.name)?'active':'';
  return `<div class="loc ${act}" onclick='select(${JSON.stringify(l.name)})'>
    <div class="loc-name"><span class="dot ${l.loaded?'on':''}"></span>${l.name}</div>
    <div class="loc-meta">${metaLine(l)}</div></div>`;
}
function matchesSearch(l){
  if(!searchQuery)return true;
  return l.name.toLowerCase().includes(searchQuery.toLowerCase());
}
function railHtml(){
  let h='';
  const groups=STATE.groups.filter(matchesSearch);
  if(groups.length || !searchQuery){
    h+=`<div class="group-head">Groups <span class="badge">EDITABLE</span></div>`;
    groups.forEach(l=>h+=locRow(l));
  }
  const config=STATE.config.filter(matchesSearch);
  if(config.length || !searchQuery){
    h+=`<div class="group-head">Config</div>`;
    config.forEach(l=>h+=locRow(l));
  }
  for(const[res,list]of Object.entries(STATE.scripts||{})){
    const filtered=list.filter(matchesSearch);
    if(!filtered.length && searchQuery)continue;
    h+=`<div class="group-head">${res} <span class="badge">SCRIPT</span></div>`;
    filtered.forEach(l=>h+=locRow(l));
  }
  return h;
}

function toggleRow(name, source, flag, title, subtitle, on, ovr){
  return `<div class="toggle-row"><div class="toggle-txt"><b>${title}</b><span class="${ovr?'ovr':''}">${subtitle}</span></div>
    <div class="switch ${on?'on':''}" onclick='toggleFlag(${JSON.stringify(name)},${JSON.stringify(source)},${JSON.stringify(flag)},${!on})'></div></div>`;
}
function toggleFlag(name, source, flag, value){
  post('gb:toggleFlag', { name, source, flag, value });
}

function detailHtml(l){
  if(!l)return `<div class="empty">${dumbbell}<b>Select a location</b><span>Pick one on the left, or create a new group.</span></div>`;
  const ro=l.readonly;
  const canEdit=!ro && l.canEdit!==false;
  let h=`<div class="d-head"><div>
    <div class="d-title">${l.name}${canEdit?`<span class="edit-pencil" title="Rename" onclick='post("gb:editGroup",{name:${JSON.stringify(l.name)}})'>${ic.pencil}</span>`:''}</div>
    <div class="d-sub">
      <span class="tag ${l.source==='group'?'gold':''}">${l.source==='group'?'GROUP':(l.source==='config'?'CONFIG':l.source)}</span>
      <span class="dot ${l.loaded?'on':''}"></span>${l.loaded?'Loaded':'Unloaded'}
      ${l.legacy?'<span style="color:var(--faint)">· legacy export</span>':''}
    </div></div>
    <div class="d-actions">
      ${ro?'':(l.loaded?`<button class="btn" onclick='post("gb:unloadGroup",{name:${JSON.stringify(l.name)}})'>Unload</button>`:`<button class="btn primary" onclick='post("gb:loadGroup",{name:${JSON.stringify(l.name)}})'>Load</button>`)}
      ${canEdit?`<button class="btn" onclick='editProps(${JSON.stringify(l.name)})'>Edit props</button>`:''}
      ${(!ro && l.canDelete)?`<button class="btn danger" onclick='confirmDelete(${JSON.stringify(l.name)}, this)'>Delete</button>`:''}
    </div></div>`;

  if(ro){
    h+=`<div class="note"><svg viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" stroke-width="2"><rect x="3" y="11" width="18" height="10" rx="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/></svg>
      Props owned by <b>${l.source}</b> — read-only. The two flags below are overridable; overrides save to anim_core's own file.</div>`;
  }

  h+=`<div class="card"><div class="card-h">Settings${ro?'<span class="r">override</span>':''}</div>`;
  if(!ro)h+=toggleRow(l.name,l.source,'autoload','Auto-load','Load on server start',l.autoload);
  h+=toggleRow(l.name,l.source,'requireMembership','Members only',ro?'Script sent '+(l.legacy?'nothing (default off)':(l.requireMembership?'on':'off')):'Only members can use it',l.requireMembership,ro);
  h+=toggleRow(l.name,l.source,'blip','Map blip',ro?'Script sent '+(l.legacy?'nothing (default on)':(l.blip?'on':'off')):'Show a blip on the map',l.blip,ro);
  h+=`</div>`;

  h+=`<div class="card" id="equipCard"><div class="card-h">Equipment <span class="r">${l.props.length} placed</span></div>`;
  l.props.forEach((p,i)=>{
    h+=`<div class="prop"><span class="prop-idx">${i+1}</span><span class="prop-ic">${faIcon(p.type)}</span>
      <span class="prop-info"><b>${EQUIP[p.type]||p.type}</b><span>${p.x}, ${p.y}, ${p.z} · ${p.w}°</span></span>
      ${canEdit?`<span class="prop-acts"><button class="icon-btn" title="Move" onclick='post("gb:moveProp",{name:${JSON.stringify(l.name)},index:${p.index||i+1},equipmentType:${JSON.stringify(p.type)}})'>${ic.move}</button><button class="icon-btn del" title="Delete" onclick='confirmDeleteProp(${JSON.stringify(l.name)},${p.index||i+1})'>${ic.trash}</button></span>`:''}</div>`;
  });
  if(canEdit)h+=`<button class="add-prop" onclick="openPicker()"><svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2"><path d="M12 5v14M5 12h14"/></svg>Add equipment</button>`;
  h+=`</div>`;

  // World props this group deletes when it loads (map clutter in the way of the
  // equipment). Editable groups only — read-only sources have no despawn list.
  if(!ro){
    const dsp=l.despawned||[];
    h+=`<div class="card"><div class="card-h">Removed props <span class="r">${dsp.length} marked</span></div>`;
    dsp.forEach((d,i)=>{
      h+=`<div class="prop"><span class="prop-idx">${i+1}</span><span class="prop-ic">${ic.trash}</span>
        <span class="prop-info"><b>Model ${d.model}</b><span>${d.x}, ${d.y}, ${d.z}</span></span>
        ${canEdit?`<span class="prop-acts"><button class="icon-btn del" title="Unmark" onclick='post("gb:removeDespawn",{name:${JSON.stringify(l.name)},index:${d.index||i+1}})'>${ic.trash}</button></span>`:''}</div>`;
    });
    if(canEdit)h+=`<button class="add-prop" onclick='post("gb:markDespawn",{name:${JSON.stringify(l.name)}})'>${ic.trash}Mark props for removal</button>`;
    h+=`</div>`;
  }
  return h;
}

function render(){
  document.getElementById('rail').innerHTML=railHtml();
  document.getElementById('detail').innerHTML=detailHtml(findLoc(selectedName));
}

function onSearch(v){ searchQuery=v; render(); }

// Two-step inline confirm. NEVER use window.confirm()/alert() here: CEF/NUI
// has no native dialogs — confirm() blocks the JS thread forever with NUI
// focus held, freezing the panel and all game input.
let pendingDelete=null;
function confirmDelete(name, btn){
  if(pendingDelete===name){
    pendingDelete=null;
    post('gb:deleteGroup', { name });
    return;
  }
  pendingDelete=name;
  if(btn){ btn.textContent='Click again to delete'; }
  setTimeout(()=>{ if(pendingDelete===name){ pendingDelete=null; render(); } }, 4000);
}
function confirmDeleteProp(name, index){
  post('gb:deleteProp', { name, index });
}
// Open a server-side editing session (required before add/move/delete can
// touch a saved group), then reveal the equipment card.
async function editProps(name){
  await post('gb:editGroup', { name });
  const el=document.getElementById('equipCard');
  if(el)el.scrollIntoView({behavior:'smooth'});
}

// ---------------------------------------------------------------------------
// Equipment picker
// ---------------------------------------------------------------------------
async function openPicker(){
  if(Object.keys(EQUIP).length===0){
    const res = await post('gb:getEquipment', {});
    if(res && res.items) EQUIP=res.items;
  }
  document.getElementById('pickerGrid').innerHTML=Object.entries(EQUIP).map(([k,v])=>`<div class="tile" onclick="pick('${k}')"><div class="ti">${faIcon(k)}</div><b>${v}</b><span>${k}</span></div>`).join('');
  document.getElementById('pickerOverlay').classList.add('show');
}
function pick(k){
  closeOverlay('pickerOverlay');
  const l=findLoc(selectedName);
  if(!l)return;
  post('gb:addProp', { name: l.name, equipmentType: k });
}

// ---------------------------------------------------------------------------
// Create group
// ---------------------------------------------------------------------------
function openCreate(){
  document.getElementById('createName').value='';
  document.getElementById('createMembers').classList.remove('on');
  document.getElementById('createBlip').classList.add('on');
  document.getElementById('createOverlay').classList.add('show');
}
async function submitCreate(){
  const name=document.getElementById('createName').value.trim();
  if(!name)return;
  const requireMembership=document.getElementById('createMembers').classList.contains('on');
  const blip=document.getElementById('createBlip').classList.contains('on');
  closeOverlay('createOverlay');
  const res=await post('gb:createGroup', { name, requireMembership, blip });
  if(res && res.ok){
    // "Create & place": select the new group and drop straight into the picker.
    select(name);
    openPicker();
  }
}

function closeOverlay(id){document.getElementById(id).classList.remove('show');}

render();
