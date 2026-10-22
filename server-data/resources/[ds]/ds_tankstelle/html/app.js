// Zapfsäulen-Anzeige (nur Zahlen/Texte aus dem eigenen Script, trotzdem textContent)
const $ = (id) => document.getElementById(id);
const fmt = (n) => (Number(n) || 0).toFixed(2).replace('.', ',');
let preis = 0;
let timer = null;

window.addEventListener('message', (e) => {
    const d = e.data || {};
    if (d.action === 'open') {
        clearTimeout(timer);
        preis = Number(d.preis) || 0;
        $('sorte').textContent = d.label;
        $('zahlung').textContent = d.zahlung === 'bar' ? 'Bar' : 'Karte';
        $('preis').textContent = fmt(preis);
        $('einheit').textContent = d.einheit;
        $('preiseinheit').textContent = '$/' + d.einheit;
        $('menge').textContent = fmt(0);
        $('betrag').textContent = fmt(0);
        $('foot').textContent = '[E] Zapfen beenden';
        $('pump').classList.remove('hidden', 'done');
    } else if (d.action === 'update') {
        $('menge').textContent = fmt(d.menge);
        $('betrag').textContent = fmt(d.menge * preis);
    } else if (d.action === 'paid') {
        $('menge').textContent = fmt(d.menge);
        $('betrag').textContent = fmt(d.preis);
        $('foot').textContent = 'Bezahlt – gute Fahrt!';
        $('pump').classList.add('done');
        timer = setTimeout(() => $('pump').classList.add('hidden'), 4000);
    } else if (d.action === 'close') {
        $('pump').classList.add('hidden');
    }
});
