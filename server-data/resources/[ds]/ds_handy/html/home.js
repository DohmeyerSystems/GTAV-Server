// Home-Bildschirm wie iOS/iPadOS – gemeinsam für Handy (ds_handy) und Tablet (ds_tablet).
// Seiten mit Raster, Dock, Ordner, Widgets, App-Mediathek. Gedrückt halten → Bearbeiten (wackeln, ziehen, Ordner bilden,
// entfernen, Widgets hinzufügen). Das Layout ist reine Daten und wird über opts.speichern gesichert:
//   { seiten: [[{ t:'app', k } | { t:'ordner', id, name, apps:[k] } | { t:'widget', w, g:'klein'|'mittel'|'gross', id }]], dock: [k], versteckt: [k] }
'use strict';

const HomeScreen = (() => {
    const GROESSE = { klein: [2, 2], mittel: [4, 2], gross: [4, 4] };
    const HALTEN_MS = 550;
    const ORDNER_MS = 520;
    const KANTE_MS = 650;
    const escH = (t) => String(t ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
    const kopie = (x) => JSON.parse(JSON.stringify(x));
    let zaehler = 0;
    let AKTIV = null; // die zuletzt eingehängte Instanz bekommt Zeigerbewegungen des Fensters
    window.addEventListener('pointermove', (ev) => { if (AKTIV) AKTIV.move(ev); });
    window.addEventListener('pointerup', (ev) => { if (AKTIV) AKTIV.up(ev); });
    const neueId = () => `${Date.now().toString(36)}${(zaehler++).toString(36)}`;

    function erstellen(opts) {
        const H = {
            o: opts, seite: 0, bearbeiten: false, ziehen: null, ordnerOffen: null, galerie: false,
            layout: { seiten: [[]], dock: [], versteckt: [] },
        };
        const sp = opts.spalten; const ze = opts.zeilen;

        // ------------------------------------------------------------ Layout prüfen und ergänzen
        function normalisieren(l) {
            const verfuegbar = opts.apps();
            const ok = new Set(verfuegbar);
            const gesehen = new Set();
            const app = (k) => { if (!ok.has(k) || gesehen.has(k)) return false; gesehen.add(k); return true; };
            const r = { seiten: [], dock: [], versteckt: [] };
            for (const k of (l && Array.isArray(l.dock) ? l.dock : [])) if (r.dock.length < opts.dockMax && app(k)) r.dock.push(k);
            for (const s of (l && Array.isArray(l.seiten) ? l.seiten : [])) {
                const seite = [];
                for (const e of (Array.isArray(s) ? s : [])) {
                    if (!e || typeof e !== 'object') continue;
                    if (e.t === 'app' && app(e.k)) seite.push({ t: 'app', k: e.k });
                    else if (e.t === 'widget' && opts.widgets[e.w]) seite.push({ t: 'widget', w: e.w, g: GROESSE[e.g] && (opts.widgets[e.w].groessen || []).includes(e.g) ? e.g : (opts.widgets[e.w].groessen || ['klein'])[0], id: e.id || neueId() });
                    else if (e.t === 'ordner') {
                        const apps = (Array.isArray(e.apps) ? e.apps : []).filter(app);
                        if (apps.length > 1) seite.push({ t: 'ordner', id: e.id || neueId(), name: String(e.name || 'Ordner').slice(0, 24), apps });
                        else if (apps.length === 1) seite.push({ t: 'app', k: apps[0] });
                    }
                }
                r.seiten.push(seite);
            }
            for (const k of (l && Array.isArray(l.versteckt) ? l.versteckt : [])) if (app(k)) r.versteckt.push(k);
            if (!r.seiten.length) r.seiten.push([]);
            // neue Apps hinten anfügen
            for (const k of verfuegbar) if (!gesehen.has(k)) { gesehen.add(k); r.seiten[r.seiten.length - 1].push({ t: 'app', k }); }
            return umbrechen(r);
        }

        // Elemente in Zellen legen (zeilenweise, Widgets auf gerade Spalten); was nicht passt, wandert auf die nächste Seite
        function platzieren(seite) {
            const belegt = Array.from({ length: ze }, () => new Array(sp).fill(false));
            const pos = []; const rest = [];
            for (const e of seite) {
                const [w, h] = e.t === 'widget' ? [Math.min(sp, GROESSE[e.g][0]), GROESSE[e.g][1]] : [1, 1];
                let gefunden = null;
                for (let y = 0; y <= ze - h && !gefunden; y++) {
                    for (let x = 0; x <= sp - w; x += (w > 1 ? 2 : 1)) {
                        let frei = true;
                        for (let yy = y; yy < y + h && frei; yy++) for (let xx = x; xx < x + w; xx++) if (belegt[yy][xx]) { frei = false; break; }
                        if (frei) { gefunden = [x, y]; break; }
                    }
                }
                if (!gefunden) { rest.push(e); continue; }
                for (let yy = gefunden[1]; yy < gefunden[1] + h; yy++) for (let xx = gefunden[0]; xx < gefunden[0] + w; xx++) belegt[yy][xx] = true;
                pos.push({ e, x: gefunden[0], y: gefunden[1], w, h });
            }
            return { pos, rest };
        }
        function umbrechen(l) {
            for (let i = 0; i < l.seiten.length; i++) {
                const { rest } = platzieren(l.seiten[i]);
                if (rest.length) {
                    l.seiten[i] = l.seiten[i].filter((e) => !rest.includes(e));
                    if (!l.seiten[i + 1]) l.seiten[i + 1] = [];
                    l.seiten[i + 1] = [...rest, ...l.seiten[i + 1]];
                }
            }
            while (l.seiten.length > 1 && !l.seiten[l.seiten.length - 1].length) l.seiten.pop();
            return l;
        }

        function speichern() { H.layout = umbrechen(H.layout); opts.speichern(kopie(H.layout)); }

        // ------------------------------------------------------------ Darstellung
        function iconHtml(k, extra = '') {
            const a = opts.info(k);
            if (!a) return '';
            if (a.html) return a.html;
            const badge = a.badge > 0 ? `<div class="badge">${a.badge > 99 ? '99+' : a.badge}</div>` : '';
            return `<div class="app-icon ${extra}" data-app="${escH(k)}"><div class="ico ${escH(a.klasse || '')}">${a.icon || ''}</div>${badge}<span>${escH(a.name)}</span>${H.bearbeiten ? '<b class="hs-x" data-x="1">−</b>' : ''}</div>`;
        }
        function elementHtml(p, si, i) {
            const e = p.e;
            const stil = `grid-column:${p.x + 1}/span ${p.w};grid-row:${p.y + 1}/span ${p.h}`;
            const ref = `data-s="${si}" data-i="${i}"`;
            if (e.t === 'app') return `<div class="hs-zelle" style="${stil}" ${ref}>${iconHtml(e.k)}</div>`;
            if (e.t === 'ordner') {
                const mini = e.apps.slice(0, 9).map((k) => { const a = opts.info(k); return a ? `<i class="ico ${escH(a.klasse || '')}">${a.icon || ''}</i>` : ''; }).join('');
                const badge = e.apps.reduce((s, k) => s + ((opts.info(k) || {}).badge || 0), 0);
                return `<div class="hs-zelle" style="${stil}" ${ref}><div class="app-icon hs-ordner"><div class="ico hs-ordner-ico">${mini}</div>${badge > 0 ? `<div class="badge">${badge}</div>` : ''}<span>${escH(e.name)}</span></div></div>`;
            }
            const w = opts.widgets[e.w];
            return `<div class="hs-zelle hs-widget hs-${e.g}" style="${stil}" ${ref}><div class="hs-w-inhalt">${w.render(e.g)}</div><div class="hs-w-name">${escH(w.name)}</div>${H.bearbeiten ? '<b class="hs-x" data-x="1">−</b>' : ''}</div>`;
        }
        function mediathekHtml() {
            const alle = opts.apps().slice().sort((a, b) => ((opts.info(a) || {}).name || a).localeCompare((opts.info(b) || {}).name || b, 'de'));
            return `<div class="hs-seite hs-mediathek"><div class="hs-m-titel">App-Mediathek</div><div class="hs-m-raster">${alle.map((k) =>
                `<div class="hs-m-app ${H.layout.versteckt.includes(k) ? 'versteckt' : ''}" data-mapp="${escH(k)}">${iconHtml(k)}${H.bearbeiten && H.layout.versteckt.includes(k) ? '<b class="hs-plus">+</b>' : ''}</div>`).join('')}</div></div>`;
        }
        function render() {
            if (!el) return;
            const anzahl = H.layout.seiten.length + 1;
            H.seite = Math.max(0, Math.min(H.seite, anzahl - 1));
            el.classList.toggle('hs-bearbeiten', H.bearbeiten);
            el.innerHTML = `${H.bearbeiten ? `<div class="hs-leiste"><button class="hs-knopf" data-hs="galerie">+</button><button class="hs-knopf hs-fertig" data-hs="fertig">Fertig</button></div>` : ''}
                <div class="hs-bahn" style="transform:translateX(${-H.seite * 100}%)">${H.layout.seiten.map((s, si) => {
                    const { pos } = platzieren(s);
                    return `<div class="hs-seite" data-seite="${si}" style="grid-template-columns:repeat(${sp},1fr);grid-template-rows:repeat(${ze},1fr)">${pos.map((p) => elementHtml(p, si, s.indexOf(p.e))).join('')}</div>`;
                }).join('')}${mediathekHtml()}</div>
                <div class="hs-punkte">${Array.from({ length: anzahl }, (_, i) => `<i class="${i === H.seite ? 'an' : ''} ${i === anzahl - 1 ? 'm' : ''}" data-punkt="${i}"></i>`).join('')}</div>
                <div class="hs-dock" style="grid-template-columns:repeat(${Math.max(H.layout.dock.length, opts.dockMin || 4)},1fr)">${H.layout.dock.map((k, i) => `<div class="hs-zelle" data-dock="${i}">${iconHtml(k)}</div>`).join('')}</div>
                ${H.ordnerOffen ? ordnerHtml() : ''}${H.galerie ? galerieHtml() : ''}`;
            if (opts.nachRender) opts.nachRender(el);
        }
        function ordnerHtml() {
            const o = finde(H.ordnerOffen);
            if (!o) { H.ordnerOffen = null; return ''; }
            return `<div class="hs-ordner-offen" data-hs="ordnerZu"><div class="hs-ordner-kasten" data-stopp="1">
                ${H.bearbeiten ? `<input class="hs-ordner-name" value="${escH(o.e.name)}" maxlength="24">` : `<div class="hs-ordner-titel">${escH(o.e.name)}</div>`}
                <div class="hs-ordner-raster">${o.e.apps.map((k) => `<div class="hs-zelle" data-oapp="${escH(k)}">${iconHtml(k)}</div>`).join('')}</div>
                ${H.bearbeiten ? '<div class="hs-ordner-tipp">„−“ legt die App zurück auf den Home-Bildschirm.</div>' : ''}</div></div>`;
        }
        function galerieHtml() {
            return `<div class="hs-galerie" data-hs="galerieZu"><div class="hs-galerie-kasten" data-stopp="1"><div class="hs-galerie-kopf"><b>Widgets</b><button class="hs-knopf" data-hs="galerieZu">Schließen</button></div>
                <div class="hs-galerie-liste">${Object.entries(opts.widgets).filter(([, w]) => !w.verfuegbar || w.verfuegbar()).map(([key, w]) => `<div class="hs-g-eintrag"><div class="hs-g-name">${escH(w.name)}<small>${escH(w.beschreibung || '')}</small></div>
                    <div class="hs-g-groessen">${(w.groessen || ['klein']).map((g) => `<div class="hs-g-vorschau hs-${g}" data-wadd="${escH(key)}|${g}"><div class="hs-w-inhalt">${w.render(g)}</div><span>${{ klein: 'Klein', mittel: 'Mittel', gross: 'Groß' }[g]}</span></div>`).join('')}</div></div>`).join('')}</div></div></div>`;
        }

        // ------------------------------------------------------------ Layout ändern
        function finde(id) {
            for (let si = 0; si < H.layout.seiten.length; si++) {
                const i = H.layout.seiten[si].findIndex((e) => e.t === 'ordner' && e.id === id);
                if (i >= 0) return { si, i, e: H.layout.seiten[si][i] };
            }
            return null;
        }
        // Quelle: { art:'seite', si, i } | { art:'dock', i } | { art:'ordner', id, k }
        function herausnehmen(q) {
            if (q.art === 'dock') return { t: 'app', k: H.layout.dock.splice(q.i, 1)[0] };
            if (q.art === 'ordner') {
                const o = finde(q.id); if (!o) return null;
                o.e.apps = o.e.apps.filter((k) => k !== q.k);
                if (o.e.apps.length === 1) H.layout.seiten[o.si][o.i] = { t: 'app', k: o.e.apps[0] };
                return { t: 'app', k: q.k };
            }
            return H.layout.seiten[q.si].splice(q.i, 1)[0];
        }
        function setzen(e, z) {
            if (z.art === 'dock') {
                if (e.t !== 'app') return false;
                if (H.layout.dock.length >= opts.dockMax) return false;
                H.layout.dock.splice(Math.min(z.i, H.layout.dock.length), 0, e.k);
                return true;
            }
            if (z.art === 'ordner') {
                const ziel = H.layout.seiten[z.si][z.i];
                if (!ziel || e.t !== 'app') return false;
                if (ziel.t === 'ordner') { if (!ziel.apps.includes(e.k)) ziel.apps.push(e.k); return true; }
                if (ziel.t === 'app') { H.layout.seiten[z.si][z.i] = { t: 'ordner', id: neueId(), name: opts.ordnerName ? opts.ordnerName(ziel.k, e.k) : 'Ordner', apps: [ziel.k, e.k] }; return true; }
                return false;
            }
            if (!H.layout.seiten[z.si]) H.layout.seiten[z.si] = [];
            H.layout.seiten[z.si].splice(Math.min(z.i, H.layout.seiten[z.si].length), 0, e);
            return true;
        }
        function bewegen(q, z) {
            const sicher = kopie(H.layout);
            // Index nach dem Herausnehmen auf derselben Seite korrigieren
            if (q.art === 'seite' && z.art === 'seite' && q.si === z.si && q.i < z.i) z.i--;
            if (q.art === 'seite' && z.art === 'ordner' && q.si === z.si && q.i < z.i) z.i--;
            if (q.art === 'dock' && z.art === 'dock' && q.i < z.i) z.i--;
            const e = herausnehmen(q);
            if (!e || !setzen(e, z)) { H.layout = sicher; return false; }
            speichern();
            return true;
        }

        // ------------------------------------------------------------ Eingaben (Klick, Halten, Ziehen)
        let el = opts.el;
        let halten = null;
        let vorZiehen = null; // { q, x, y } – Ziehen beginnt erst nach etwas Bewegung (sonst ist es ein Tipp)
        const quelleVon = (t) => {
            const z = t.closest('.hs-zelle'); if (!z) return null;
            if (z.dataset.dock !== undefined) return { art: 'dock', i: Number(z.dataset.dock), z };
            if (z.dataset.oapp !== undefined) return { art: 'ordner', id: H.ordnerOffen, k: z.dataset.oapp, z };
            return { art: 'seite', si: Number(z.dataset.s), i: Number(z.dataset.i), z };
        };
        function bearbeitenAn() { if (H.bearbeiten) return; H.bearbeiten = true; render(); }
        function zielUnter(x, y) {
            const t = document.elementFromPoint(x, y); if (!t || !el.contains(t)) return null;
            const r = el.getBoundingClientRect();
            const zelle = t.closest('.hs-zelle');
            if (t.closest('.hs-dock')) {
                if (zelle && zelle.dataset.dock !== undefined) {
                    const zr = zelle.getBoundingClientRect();
                    return { art: 'dock', i: Number(zelle.dataset.dock) + (x > zr.left + zr.width / 2 ? 1 : 0), z: zelle };
                }
                return { art: 'dock', i: H.layout.dock.length };
            }
            if (zelle && zelle.dataset.s !== undefined) {
                const zr = zelle.getBoundingClientRect();
                const mitte = Math.abs(x - (zr.left + zr.width / 2)) < zr.width * 0.28 && Math.abs(y - (zr.top + zr.height / 2)) < zr.height * 0.3;
                return { art: 'seite', si: Number(zelle.dataset.s), i: Number(zelle.dataset.i) + (x > zr.left + zr.width / 2 ? 1 : 0), basis: Number(zelle.dataset.i), mitte, z: zelle };
            }
            const seite = t.closest('.hs-seite');
            if (seite && seite.dataset.seite !== undefined) return { art: 'seite', si: Number(seite.dataset.seite), i: H.layout.seiten[Number(seite.dataset.seite)].length };
            return { art: 'leer', rand: x < r.left + r.width * 0.06 ? -1 : x > r.right - r.width * 0.06 ? 1 : 0 };
        }
        function ziehStart(q, ev) {
            const ziel = q.z.querySelector('.app-icon, .hs-w-inhalt') || q.z;
            const geist = ziel.cloneNode(true);
            const r = ziel.getBoundingClientRect();
            geist.className += ' hs-geist';
            geist.style.width = `${r.width}px`; geist.style.height = `${r.height}px`;
            document.body.appendChild(geist);
            q.z.classList.add('hs-weg');
            H.ziehen = { q, geist, dx: ev.clientX - r.left, dy: ev.clientY - r.top, ordnerSeit: 0, ordnerZiel: null, kanteSeit: 0, istApp: q.art !== 'seite' || H.layout.seiten[q.si][q.i].t === 'app' };
            if (q.art === 'ordner') { H.ordnerOffen = null; el.querySelector('.hs-ordner-offen')?.remove(); }
            ziehBewegen(ev);
        }
        function ziehBewegen(ev) {
            const Z = H.ziehen; if (!Z) return;
            Z.geist.style.left = `${ev.clientX - Z.dx}px`; Z.geist.style.top = `${ev.clientY - Z.dy}px`;
            const z = zielUnter(ev.clientX, ev.clientY);
            el.querySelectorAll('.hs-ziel-ordner,.hs-ziel-vor,.hs-ziel-nach').forEach((x) => x.classList.remove('hs-ziel-ordner', 'hs-ziel-vor', 'hs-ziel-nach'));
            Z.z = z;
            if (!z) return;
            if (z.art === 'leer' && z.rand) {
                if (!Z.kanteSeit) Z.kanteSeit = Date.now();
                else if (Date.now() - Z.kanteSeit > KANTE_MS) {
                    const neu = H.seite + z.rand;
                    if (neu >= 0 && neu <= H.layout.seiten.length) {
                        if (neu === H.layout.seiten.length) H.layout.seiten.push([]);
                        H.seite = neu; Z.kanteSeit = Date.now();
                        el.querySelector('.hs-bahn').style.transform = `translateX(${-H.seite * 100}%)`;
                    }
                }
                return;
            }
            Z.kanteSeit = 0;
            if (z.art === 'seite' && z.mitte && Z.istApp && z.z && !(Z.q.art === 'seite' && Z.q.si === z.si && Z.q.i === z.basis)) {
                const e = H.layout.seiten[z.si][z.basis];
                if (e && (e.t === 'app' || e.t === 'ordner')) {
                    if (Z.ordnerZiel !== `${z.si}:${z.basis}`) { Z.ordnerZiel = `${z.si}:${z.basis}`; Z.ordnerSeit = Date.now(); }
                    if (Date.now() - Z.ordnerSeit > ORDNER_MS) z.z.classList.add('hs-ziel-ordner');
                    return;
                }
            }
            Z.ordnerZiel = null;
            if (z.z) z.z.classList.add(z.i > (z.basis ?? z.i) ? 'hs-ziel-nach' : 'hs-ziel-vor');
        }
        function ziehEnde() {
            const Z = H.ziehen; if (!Z) return;
            H.ziehen = null;
            Z.geist.remove();
            const z = Z.z;
            if (z && z.art === 'seite' && z.z && z.z.classList.contains('hs-ziel-ordner')) bewegen(Z.q, { art: 'ordner', si: z.si, i: z.basis });
            else if (z && (z.art === 'seite' || z.art === 'dock')) bewegen(Z.q, z.art === 'dock' ? { art: 'dock', i: z.i } : { art: 'seite', si: z.si, i: z.i });
            render();
        }

        function fensterMove(ev) {
            if (vorZiehen && !H.ziehen && Math.hypot(ev.clientX - vorZiehen.x, ev.clientY - vorZiehen.y) > 7) {
                const q = vorZiehen.q; vorZiehen = null;
                q.z = zelleZu(q) || q.z;
                if (q.z && document.body.contains(q.z)) ziehStart(q, ev);
            }
            if (H.ziehen) ziehBewegen(ev);
        }
        function fensterUp() {
            if (halten) { clearTimeout(halten.t); halten = null; }
            vorZiehen = null;
            if (H.ziehen) { H.klickSperre = true; ziehEnde(); }
            // der Klick direkt nach Halten/Ziehen soll nichts öffnen – danach wieder normal
            if (H.klickSperre || H.nachHalten) setTimeout(() => { H.klickSperre = false; H.nachHalten = false; }, 80);
        }
        // Zelle zu einer Quelle im aktuellen DOM (nach einem Neuzeichnen)
        function zelleZu(q) {
            if (q.art === 'dock') return el.querySelector(`[data-dock="${q.i}"]`);
            if (q.art === 'ordner') return el.querySelector(`[data-oapp="${CSS.escape(q.k)}"]`);
            return el.querySelector(`[data-s="${q.si}"][data-i="${q.i}"]`);
        }

        function binden() {
        el.addEventListener('pointerdown', (ev) => {
            if (ev.button !== 0) return;
            if (ev.target.closest('[data-x],[data-hs],[data-wadd],input,.hs-punkte')) return;
            const q = quelleVon(ev.target);
            if (H.bearbeiten && q && !ev.target.closest('.hs-mediathek')) { ev.preventDefault(); vorZiehen = { q, x: ev.clientX, y: ev.clientY }; return; }
            halten = { t: setTimeout(() => {
                halten = null;
                if (ev.target.closest('.hs-mediathek')) return;
                bearbeitenAn();
                // wie iOS: nach dem Halten direkt weiterziehen können
                if (q) { const z = zelleZu(q); if (z) vorZiehen = { q: { ...q, z }, x: ev.clientX, y: ev.clientY }; }
                H.nachHalten = true;
            }, HALTEN_MS), x: ev.clientX, y: ev.clientY };
        });
        el.addEventListener('pointermove', (ev) => {
            if (halten && Math.hypot(ev.clientX - halten.x, ev.clientY - halten.y) > 8) { clearTimeout(halten.t); halten = null; }
        });

        el.addEventListener('click', (ev) => {
            const t = ev.target;
            if (H.ziehen) return;
            if (H.klickSperre || H.nachHalten) { H.klickSperre = false; H.nachHalten = false; return; }
            const hs = t.closest('[data-hs]');
            if (hs && (hs.dataset.hs !== 'ordnerZu' && hs.dataset.hs !== 'galerieZu' || !t.closest('[data-stopp]') || t.closest('.hs-knopf'))) {
                const a = hs.dataset.hs;
                if (a === 'fertig') { H.bearbeiten = false; H.ordnerOffen = null; speichern(); }
                else if (a === 'galerie') H.galerie = true;
                else if (a === 'galerieZu') H.galerie = false;
                else if (a === 'ordnerZu') {
                    const name = el.querySelector('.hs-ordner-name');
                    const o = finde(H.ordnerOffen);
                    if (name && o) { o.e.name = name.value.trim().slice(0, 24) || 'Ordner'; speichern(); }
                    H.ordnerOffen = null;
                }
                return render();
            }
            const punkt = t.closest('[data-punkt]');
            if (punkt) { H.seite = Number(punkt.dataset.punkt); return render(); }
            const wadd = t.closest('[data-wadd]');
            if (wadd) {
                const [w, g] = wadd.dataset.wadd.split('|');
                const s = Math.min(H.seite, H.layout.seiten.length - 1);
                H.layout.seiten[s].unshift({ t: 'widget', w, g, id: neueId() });
                H.galerie = false; speichern(); return render();
            }
            if (t.closest('[data-x]')) {
                const q = quelleVon(t);
                if (!q) return;
                if (q.art === 'ordner') { const e = herausnehmen(q); H.layout.seiten[Math.min(H.seite, H.layout.seiten.length - 1)].push(e); }
                else if (q.art === 'dock') { const e = herausnehmen(q); H.layout.versteckt.push(e.k); }
                else { const e = herausnehmen(q); if (e.t === 'app') H.layout.versteckt.push(e.k); }
                speichern(); return render();
            }
            const mapp = t.closest('[data-mapp]');
            if (mapp) {
                const k = mapp.dataset.mapp;
                if (H.bearbeiten && H.layout.versteckt.includes(k)) {
                    H.layout.versteckt = H.layout.versteckt.filter((x) => x !== k);
                    H.layout.seiten[H.layout.seiten.length - 1].push({ t: 'app', k });
                    speichern(); return render();
                }
                if (!H.bearbeiten) opts.oeffnen(k);
                return;
            }
            const q = quelleVon(t);
            if (!q) return;
            if (H.bearbeiten) {
                const e = q.art === 'seite' && H.layout.seiten[q.si][q.i];
                if (e && e.t === 'ordner') { H.ordnerOffen = e.id; render(); }
                return;
            }
            if (q.art === 'seite') {
                const e = H.layout.seiten[q.si][q.i];
                if (!e) return;
                if (e.t === 'ordner') { H.ordnerOffen = e.id; return render(); }
                if (e.t === 'widget') { const w = opts.widgets[e.w]; if (w.oeffnen) w.oeffnen(); return; }
                return opts.oeffnen(e.k);
            }
            if (q.art === 'dock') return opts.oeffnen(H.layout.dock[q.i]);
            if (q.art === 'ordner') { H.ordnerOffen = null; render(); return opts.oeffnen(q.k); }
        });
        el.addEventListener('wheel', (ev) => {
            if (H.ordnerOffen || H.galerie || Math.abs(ev.deltaY) + Math.abs(ev.deltaX) < 30) return;
            const d = (Math.abs(ev.deltaX) > Math.abs(ev.deltaY) ? ev.deltaX : ev.deltaY) > 0 ? 1 : -1;
            const neu = Math.max(0, Math.min(H.layout.seiten.length, H.seite + d));
            if (neu !== H.seite && !H.radSperre) { H.seite = neu; H.radSperre = true; setTimeout(() => { H.radSperre = false; }, 350); render(); }
        }, { passive: true });
        }

        H.layout = normalisieren(opts.layout);
        AKTIV = { move: fensterMove, up: fensterUp };
        if (el) binden();
        return {
            render,
            // neues Element (die App zeichnet den Home-Bildschirm neu): Zustand bleibt, Ereignisse neu binden
            einhaengen(neu) { el = neu; AKTIV = { move: fensterMove, up: fensterUp }; binden(); H.layout = normalisieren(H.layout); render(); },
            setzeLayout(l) { H.layout = normalisieren(l); render(); },
            aktualisieren() { H.layout = normalisieren(H.layout); render(); },
            bearbeiten: () => H.bearbeiten,
            beenden() { if (H.bearbeiten || H.ordnerOffen || H.galerie) { H.bearbeiten = false; H.ordnerOffen = null; H.galerie = false; speichern(); render(); return true; } return false; },
            seiteZurueck() { if (H.seite > 0) { H.seite = 0; render(); return true; } return false; },
            layout: () => kopie(H.layout),
        };
    }
    return { erstellen, GROESSE };
})();
