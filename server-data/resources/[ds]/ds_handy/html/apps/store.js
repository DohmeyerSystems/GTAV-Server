// App Store: Apps laden (Datenvolumen oder WLAN) und löschen. Der Server prüft Netz, Volumen und Dauer.
'use strict';

const storeApps = () => liste(S.cfg.apps).filter((a) => APPS[a.key]); // nur Apps, die es in dieser Version schon gibt
const storeApp = (k) => storeApps().find((a) => a.key === k);
const appIcon = (k, gross) => `<div class="ico ${APPS[k].klasse} ${gross ? 'gross' : ''}">${APPS[k].icon}</div>`;

function storeKnopf(k) {
    if (S.downloads[k]) {
        const d = S.downloads[k]; const vorbei = Date.now() - d.start;
        return `<div class="store-ring"><svg viewBox="0 0 36 36"><circle cx="18" cy="18" r="15"/><circle class="fort" cx="18" cy="18" r="15" style="animation-duration:${d.dauer}ms;animation-delay:-${Math.min(vorbei, d.dauer)}ms"/></svg></div>`;
    }
    if (installiert(k)) return `<button class="store-knopf" data-act="app" data-arg="${k}">ÖFFNEN</button>`;
    return `<button class="store-knopf" data-act="appLaden" data-arg="${k}">LADEN</button>`;
}

ANSICHTEN.appstore = (p) => {
    const q = (p.suche || '').toLowerCase();
    const l = storeApps().filter((a) => !q || a.name.toLowerCase().includes(q) || a.kategorie.toLowerCase().includes(q));
    const zeile = (a) => `<div class="reihe store-zeile" data-act="storeDetail" data-arg="${a.key}">${appIcon(a.key)}
        <div class="label"><b>${esc(a.name)}</b><small>${esc(a.kategorie)} · ${a.groesse} MB</small></div>${storeKnopf(a.key)}</div>`;
    return {
        html: `<div class="kopf"><div class="zeile"><span class="w-klein" style="text-transform:uppercase;color:var(--text2);font-size:0.75em">${esc(datumText())}</span><span></span></div><h1>Apps</h1>
            <div class="suche"><span class="ico-inline">${I.lupe}</span><input id="suche" placeholder="Spiele, Apps und mehr" value="${esc(p.suche || '')}"></div></div>
            <div class="inhalt">${l.length ? `<div class="gruppe">${l.map(zeile).join('')}</div>` : '<div class="leer"><b>Keine Treffer</b></div>'}
            <div class="gruppe-fuss" style="margin-top:-0.8em">${S.status.wlan ? 'Mit WLAN verbunden – Laden kostet kein Datenvolumen.' : 'Ohne WLAN wird die App-Größe vom Datenvolumen abgezogen. Zu Hause lädst du über WLAN kostenlos.'}</div></div>`,
    };
};

ANSICHTEN.storeApp = (p) => {
    const a = storeApp(p.key);
    if (!a) return { html: '<div class="leer">App nicht gefunden.</div>' };
    return {
        html: `<div class="kopf"><div class="zeile"><button class="link" data-act="zurueck"><span class="chev"></span>Apps</button><span></span></div></div>
            <div class="inhalt">
                <div class="store-kopf">${appIcon(a.key, true)}<div><b>${esc(a.name)}</b><small>${esc(a.kategorie)}</small><div style="margin-top:auto">${storeKnopf(a.key)}</div></div></div>
                <div class="store-infos"><div><small>GRÖSSE</small><b>${a.groesse}</b><small>MB</small></div><div><small>ALTER</small><b>4+</b><small>Jahre</small></div><div><small>ENTWICKLER</small><b style="font-size:1em;margin-top:0.35em">iFruit</b><small>Inc.</small></div></div>
                <div class="gruppe-titel" style="margin-top:1.4em">Beschreibung</div>
                <div class="gruppe"><div class="reihe" style="display:block;padding:0.8em 1em;line-height:1.4;cursor:default">${esc(a.beschreibung)}</div></div>
                ${installiert(a.key) ? `<div class="gruppe"><div class="reihe rot" data-act="appLoeschen" data-arg="${a.key}">App löschen</div></div>
                    <div class="gruppe-fuss">${a.key === 'notizen' || a.key === 'kalender' ? 'Deine Daten bleiben in deinem iFruit-Konto und sind nach erneutem Laden wieder da.' : a.key === 'uhr' ? 'Beim Löschen werden deine Wecker entfernt.' : ''}</div>` : ''}
            </div>`,
    };
};

function storeAktualisieren() {
    if (['appstore', 'storeApp', 'home'].includes(aktuelleAnsicht) && S.offen) neuZeichnen();
}

Object.assign(aktionen, {
    storeDetail(k) { oeffne('storeApp', { key: k }); },
    async appLaden(k) {
        const a = storeApp(k); if (!a || S.downloads[k]) return;
        const sim = S.geraet.sim;
        if (!S.status.wlan && sim && !sim.unbegrenzt && a.groesse >= 20) {
            const r = await alertBox({ titel: `„${a.name}“ mit mobilen Daten laden?`, text: `${a.groesse} MB werden von deinem Datenvolumen abgezogen (noch ${mb(sim.datenMb || 0)}).`, knoepfe: [{ label: 'Abbrechen' }, { label: 'Laden' }] });
            if (r.i !== 1) return;
        }
        const [ok, dauer] = await server('appLaden', k);
        if (!ok) return hinweis('Laden nicht möglich', dauer || 'Bitte später erneut versuchen.');
        S.downloads[k] = { start: Date.now(), dauer };
        storeAktualisieren();
        setTimeout(async () => {
            const [fertig, info] = await server('appFertig', k);
            delete S.downloads[k];
            if (fertig) {
                if (!S.geraet.einstellungen.apps || Array.isArray(S.geraet.einstellungen.apps)) S.geraet.einstellungen.apps = {};
                S.geraet.einstellungen.apps[k] = Math.floor(Date.now() / 1000);
                if (info) S.geraet.sim = info;
            } else if (S.offen) hinweis(`„${a.name}“`, info || 'Download abgebrochen.');
            storeAktualisieren();
        }, dauer);
    },
    async appLoeschen(k) {
        const a = storeApp(k); if (!a) return;
        const r = await alertBox({ titel: `„${a.name}“ löschen?`, text: 'Die App wird vom Gerät entfernt. Du kannst sie jederzeit erneut im App Store laden.', knoepfe: [{ label: 'Abbrechen' }, { label: 'Löschen', rot: true }] });
        if (r.i !== 1) return;
        const [ok] = await server('appLoeschen', k);
        if (!ok) return hinweis('Löschen', 'Nicht möglich.');
        delete S.geraet.einstellungen.apps[k];
        if (k === 'uhr') delete S.geraet.einstellungen.wecker;
        if (aktuelleAnsicht === 'storeApp') return zurueck();
        neuZeichnen();
    },
});

// Gedrückt halten (Rechtsklick) auf ein App-Symbol im Home-Bildschirm: App entfernen
document.addEventListener('contextmenu', (e) => {
    const el = e.target.closest('.home .app-icon[data-arg]'); if (!el) return;
    e.preventDefault();
    if (installiert(el.dataset.arg) && storeApp(el.dataset.arg)) aktionen.appLoeschen(el.dataset.arg);
});
