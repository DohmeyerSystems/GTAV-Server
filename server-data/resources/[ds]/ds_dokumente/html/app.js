'use strict';

// Spielerdaten nur per textContent einsetzen (kein innerHTML).
const $ = (id) => document.getElementById(id);

function formatDate(value) {
    if (!value) return '–';
    const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(value);
    return m ? `${m[3]}.${m[2]}.${m[1]}` : value;
}

function show(doc, photo) {
    document.documentElement.style.setProperty('--doc', /^#[0-9a-fA-F]{6}$/.test(doc.color || '') ? doc.color : '#2563eb');
    $('doc-title').textContent = doc.label || 'Dokument';
    $('f-name').textContent = doc.name || '–';
    $('f-birth').textContent = formatDate(doc.birthdate);
    $('f-nat').textContent = doc.nationality || '–';
    $('f-gender').textContent = doc.gender || '–';
    $('f-cid').textContent = doc.citizenid || '–';
    $('f-issued').textContent = doc.issued || '–';

    const hasExtra = Boolean(doc.extra);
    $('f-extra-label').classList.toggle('hidden', !hasExtra);
    $('f-extra').classList.toggle('hidden', !hasExtra);
    $('f-extra').textContent = doc.extra || '';
    $('f-extra-label').textContent = doc.type === 'weaponlicense' ? 'Kategorie' : 'Klasse';

    // Foto: nur Spiel-Texturen (nui-img) mit gültigem Namen zulassen
    const p = $('photo');
    if (photo && /^[A-Za-z0-9_]+$/.test(photo)) {
        p.style.backgroundImage = `url("https://nui-img/${photo}/${photo}")`;
        p.classList.add('has-photo');
    } else {
        p.style.backgroundImage = '';
        p.classList.remove('has-photo');
    }

    $('stamp').classList.toggle('hidden', doc.valid !== false);
    $('foot').textContent = doc.valid === false ? 'Lizenz eingezogen oder Dokument ungültig' : 'Gültig';
    $('card').classList.remove('hidden');
}

window.addEventListener('message', (event) => {
    const msg = event.data;
    if (!msg) return;
    if (msg.action === 'show' && msg.doc) show(msg.doc, msg.photo);
    if (msg.action === 'hide') $('card').classList.add('hidden');
});
