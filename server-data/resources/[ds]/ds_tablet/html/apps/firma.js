// Firmen-App im Tablet: die Oberfläche aus ds_firmen (dieselbe wie am Büro-PC) läuft eingebettet im iPad-Stil.
// Ihre Aufrufe kommen per postMessage und gehen über den Client (NUI „firma“) an ds_firmen; der Server prüft Modus und Rechte.
'use strict';

let firmaFrame = null;
let firmaStart = null;

function firmaSenden(m) { if (firmaFrame && firmaFrame.contentWindow) firmaFrame.contentWindow.postMessage(m, '*'); }

function firmaApp(a) {
    return {
        name: a.name, klasse: `t-${a.icon}`, icon: JOB_ICON[a.icon] || JOB_ICON.firma,
        start(p) { firmaStart = { aktion: 'oeffnen', firma: p.firma || null }; },
        ansicht: () => ({
            hell: false,
            html: '<div id="firma-rahmen" style="flex:1;position:relative"></div>',
            nachher(el) {
                if (!firmaFrame) {
                    firmaFrame = document.createElement('iframe');
                    firmaFrame.className = 'firma-frame';
                    firmaFrame.addEventListener('load', () => { if (firmaStart) firmaSenden(firmaStart); });
                    firmaFrame.src = 'https://cfx-nui-ds_firmen/html/index.html?eingebettet=1';
                }
                // Einhängen lädt das iframe neu; „oeffnen“ geht im load-Ereignis raus
                el.querySelector('#firma-rahmen').appendChild(firmaFrame);
            },
        }),
        schliessen() { firmaSenden({ aktion: 'schliessen' }); },
    };
}

window.addEventListener('message', async (e) => {
    const m = e.data || {};
    if (m.quelle === 'ds_firmen' && firmaFrame && e.source === firmaFrame.contentWindow) {
        let antwort = null;
        if (m.name === 'schliessen') { heim(); antwort = 1; }       // ESC in der Firmen-Oberfläche → zurück zum Home-Bildschirm
        else if (m.name === 'modus') antwort = 1;                    // Tablet hält das Tablet schon in der Hand
        else antwort = await post('firma', { name: m.name, data: m.data });
        firmaSenden({ quelle: 'ds_tablet', id: m.id, antwort });
    } else if (m.action === 'anApp' && m.app === 'firma') firmaSenden(m.m);
});
