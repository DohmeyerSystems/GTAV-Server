// Eingebettete Apps: die Oberfläche einer anderen Resource läuft im App-Fenster (iframe, ?eingebettet=1, Skript einbettung.js).
// Aufrufe gehen über den Client (NUI „einbettung“) an den Export NuiAufruf der Resource; Rechte prüft wie immer der Server.
// Start: „__start“ liefert die Nachricht zum Öffnen ({ nachricht }) oder einen Hinweis ({ fehler, text, knopf = { label, name } }).
'use strict';

const EINBETTUNG = {}; // [key] = { res, url, frame, start }

function einbettSenden(e, m) { if (e.frame && e.frame.contentWindow) e.frame.contentWindow.postMessage(m, '*'); }

async function einbettStarten(e) {
    const r = await post('einbettung', { res: e.res, name: '__start', data: e.start || {} });
    const hinweis = e.rahmen && e.rahmen.querySelector('.einbett-hinweis');
    if (r && r.nachricht) { if (hinweis) hinweis.remove(); return einbettSenden(e, r.nachricht); }
    if (!e.rahmen) return;
    const box = hinweis || document.createElement('div');
    box.className = 'einbett-hinweis';
    box.innerHTML = `<div class="leer"><b>${esc((r && r.fehler) || 'Nicht verfügbar')}</b>${esc((r && r.text) || '')}
        ${r && r.knopf ? `<div style="margin-top:1.2em"><button class="knopf">${esc(r.knopf.label)}</button></div>` : ''}</div>`;
    const k = box.querySelector('.knopf');
    if (k) k.addEventListener('click', async () => { k.disabled = true; await post('einbettung', { res: e.res, name: r.knopf.name, data: {} }); einbettStarten(e); });
    e.rahmen.appendChild(box);
}

function einbettApp(a, res, pfad) {
    const key = a.art;
    const e = EINBETTUNG[key] || (EINBETTUNG[key] = { res, url: `https://cfx-nui-${res}/${pfad}?eingebettet=1` });
    return {
        name: a.name, klasse: `t-${a.icon}`, icon: JOB_ICON[a.icon] || JOB_ICON.firma,
        start(p) { e.start = p || {}; },
        ansicht: () => ({
            hell: false,
            html: '<div class="einbett-rahmen" style="flex:1;position:relative"></div>',
            nachher(el) {
                if (!e.frame) {
                    e.frame = document.createElement('iframe');
                    e.frame.className = 'einbett-frame';
                    e.frame.addEventListener('load', () => einbettStarten(e));
                    e.frame.src = e.url;
                }
                e.rahmen = el.querySelector('.einbett-rahmen');
                e.rahmen.appendChild(e.frame); // Einhängen lädt neu; Start im load-Ereignis
            },
        }),
        schliessen() { einbettSenden(e, { action: 'close', aktion: 'schliessen' }); e.rahmen = null; },
    };
}

const SCHLIESSEN = ['close', 'schliessen'];
window.addEventListener('message', async (ev) => {
    const m = ev.data || {};
    if (m.quelle === 'einbettung') {
        const e = Object.values(EINBETTUNG).find((x) => x.frame && ev.source === x.frame.contentWindow);
        if (!e) return;
        let antwort = true;
        if (SCHLIESSEN.includes(m.name)) heim();     // ESC/Schließen in der eingebetteten Oberfläche → Home-Bildschirm
        else antwort = await post('einbettung', { res: e.res, name: m.name, data: m.data });
        einbettSenden(e, { quelle: 'ds_tablet', id: m.id, antwort });
    } else if (m.action === 'anApp' && EINBETTUNG[m.app]) einbettSenden(EINBETTUNG[m.app], m.m);
});
