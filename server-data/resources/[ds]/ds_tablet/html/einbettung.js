// Für Oberflächen anderer Resources, die im Tablet eingebettet laufen (…/index.html?eingebettet=1):
// NUI-Aufrufe (fetch an https://<resource>/<name>) gehen per postMessage ans Tablet, das sie an die Resource weiterreicht.
// Ohne ?eingebettet=1 (eigene NUI, z. B. Büro-PC, Streifenwagen, F10) tut dieses Skript nichts.
(() => {
    if (!new URLSearchParams(location.search).has('eingebettet')) return;
    document.documentElement.classList.add('eingebettet');
    const warten = {};
    let nr = 0;
    window.addEventListener('message', (e) => {
        const m = e.data || {};
        if (m.quelle === 'ds_tablet' && warten[m.id]) { warten[m.id](m.antwort); delete warten[m.id]; }
    });
    const original = window.fetch.bind(window);
    window.fetch = (url, opts) => {
        const t = /^https:\/\/([a-z0-9_-]+)\/([A-Za-z0-9_]+)$/.exec(String(url));
        if (!t || t[1].startsWith('cfx-nui')) return original(url, opts);
        let data = {};
        try { data = JSON.parse((opts && opts.body) || '{}'); } catch { data = {}; }
        return new Promise((ok) => {
            const id = ++nr;
            warten[id] = (a) => ok(new Response(JSON.stringify(a === undefined ? null : a), { headers: { 'Content-Type': 'application/json' } }));
            parent.postMessage({ quelle: 'einbettung', id, name: t[2], data }, '*');
        });
    };
})();
