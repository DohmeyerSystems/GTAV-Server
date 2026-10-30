// Videoanruf live: Spielbild abgreifen (FiveM-Spieltextur wie in screenshot-basic), auf Hochformat zuschneiden,
// per WebRTC an den Partner. Klappt die Verbindung nicht: Notbetrieb mit Einzelbildern über den Server.
'use strict';

const LIVE = {
    pc: null, lokal: null, fremd: null, canvas: null, gl: null, raf: 0, zuletzt: 0,
    fps: 24, senden: false, kamera: 'front', modus: 'aus', // aus | verbinde | live | bild
    wartend: [], kandidaten: [], notTimer: null, bildTimer: null, fremdBild: null, klein: null,
};

// ------------------------------------------------------------------ Spielbild → Canvas → MediaStream
function spielbildStarten() {
    if (LIVE.canvas) return true;
    const c = document.createElement('canvas');
    c.width = 360; c.height = 640;
    const gl = c.getContext('webgl', { antialias: false, depth: false, stencil: false, alpha: false, preserveDrawingBuffer: true });
    if (!gl) return false;
    const shader = (typ, code) => { const s = gl.createShader(typ); gl.shaderSource(s, code); gl.compileShader(s); return s; };
    const prog = gl.createProgram();
    gl.attachShader(prog, shader(gl.VERTEX_SHADER, `attribute vec2 p; uniform vec2 aus; varying vec2 uv;
        void main() { uv = vec2(0.5 + p.x * 0.5 * aus.x, 0.5 - p.y * 0.5 * aus.y); gl_Position = vec4(p, 0.0, 1.0); }`));
    gl.attachShader(prog, shader(gl.FRAGMENT_SHADER, `precision mediump float; varying vec2 uv; uniform sampler2D t;
        void main() { gl_FragColor = vec4(texture2D(t, uv).rgb, 1.0); }`));
    gl.linkProgram(prog);
    gl.useProgram(prog);
    const buf = gl.createBuffer();
    gl.bindBuffer(gl.ARRAY_BUFFER, buf);
    gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1]), gl.STATIC_DRAW);
    const lage = gl.getAttribLocation(prog, 'p');
    gl.enableVertexAttribArray(lage);
    gl.vertexAttribPointer(lage, 2, gl.FLOAT, false, 0, 0);
    // FiveM: diese Folge von Parametern bindet die Textur an das aktuelle Spielbild (wie CfxTexture in @citizenfx/three)
    const tex = gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D, tex);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGB, 1, 1, 0, gl.RGB, gl.UNSIGNED_BYTE, new Uint8Array(3));
    gl.texParameterf(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
    gl.texParameterf(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.MIRRORED_REPEAT);
    gl.texParameterf(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.REPEAT);
    // Hochformat-Ausschnitt aus der Bildmitte
    const anteil = Math.min(1, (c.width / c.height) / (window.innerWidth / window.innerHeight));
    gl.uniform2f(gl.getUniformLocation(prog, 'aus'), anteil, 1);
    gl.viewport(0, 0, c.width, c.height);
    LIVE.canvas = c; LIVE.gl = gl;
    LIVE.lokal = c.captureStream(LIVE.fps);
    const zeichnen = (t) => {
        LIVE.raf = requestAnimationFrame(zeichnen);
        if (!LIVE.senden || t - LIVE.zuletzt < 1000 / LIVE.fps - 2) return;
        LIVE.zuletzt = t;
        gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
    };
    LIVE.raf = requestAnimationFrame(zeichnen);
    return true;
}

function spielbildStoppen() {
    cancelAnimationFrame(LIVE.raf);
    if (LIVE.lokal) LIVE.lokal.getTracks().forEach((t) => t.stop());
    if (LIVE.gl) { const e = LIVE.gl.getExtension('WEBGL_lose_context'); if (e) e.loseContext(); }
    LIVE.canvas = LIVE.gl = LIVE.lokal = null;
}

// ------------------------------------------------------------------ Verbindung
function rtcSenden(typ, daten) { post('rtc', { typ, daten }); }

async function rtcVerarbeiten(m) {
    const pc = LIVE.pc;
    if (!pc) { LIVE.wartend.push(m); return; }
    try {
        if (m.typ === 'sdp') {
            await pc.setRemoteDescription(m.daten);
            if (m.daten.type === 'offer') {
                const a = await pc.createAnswer();
                await pc.setLocalDescription(a);
                rtcSenden('sdp', { type: a.type, sdp: a.sdp });
            }
            for (const k of LIVE.kandidaten.splice(0)) await pc.addIceCandidate(k);
        } else if (m.typ === 'ice' && m.daten) {
            if (pc.remoteDescription) await pc.addIceCandidate(m.daten); else LIVE.kandidaten.push(m.daten);
        }
    } catch (e) { /* kaputte Nachricht: Notbetrieb greift über den Zeitgeber */ }
}

function notbetrieb() {
    if (LIVE.modus === 'bild' || LIVE.modus === 'aus') return;
    LIVE.modus = 'bild';
    clearInterval(LIVE.bildTimer);
    if (!LIVE.klein) { LIVE.klein = document.createElement('canvas'); LIVE.klein.width = 240; LIVE.klein.height = 426; }
    const ctx = LIVE.klein.getContext('2d');
    LIVE.bildTimer = setInterval(() => {
        if (!LIVE.senden || !LIVE.canvas) return;
        LIVE.gl.drawArrays(LIVE.gl.TRIANGLE_STRIP, 0, 4);
        ctx.drawImage(LIVE.canvas, 0, 0, 240, 426);
        post('videoBild', { bild: LIVE.klein.toDataURL('image/jpeg', 0.5) });
    }, 300);
    videoNeu();
}

async function liveStarten(d) {
    const frueh = LIVE.wartend; // Nachrichten des Partners, die vor dem Start ankamen
    liveStoppen();
    LIVE.wartend = frueh;
    LIVE.modus = 'verbinde';
    LIVE.fps = Math.max(5, Math.min(30, Number(d.fps) || 24));
    if (!spielbildStarten() || typeof RTCPeerConnection === 'undefined') { notbetrieb(); return; }
    const pc = new RTCPeerConnection({ iceServers: liste(d.ice) });
    LIVE.pc = pc;
    LIVE.lokal.getTracks().forEach((t) => pc.addTrack(t, LIVE.lokal));
    pc.onicecandidate = (e) => { if (e.candidate) rtcSenden('ice', e.candidate.toJSON()); };
    pc.ontrack = (e) => { LIVE.fremd = e.streams[0] || new MediaStream([e.track]); videoNeu(); };
    pc.onconnectionstatechange = () => {
        if (pc !== LIVE.pc) return;
        if (pc.connectionState === 'connected') { LIVE.modus = 'live'; clearTimeout(LIVE.notTimer); clearInterval(LIVE.bildTimer); videoNeu(); }
        else if (pc.connectionState === 'failed') notbetrieb();
    };
    LIVE.notTimer = setTimeout(() => { if (LIVE.pc === pc && pc.connectionState !== 'connected') notbetrieb(); }, 15000);
    for (const m of LIVE.wartend.splice(0)) await rtcVerarbeiten(m);
    if (d.anrufer) {
        const o = await pc.createOffer();
        await pc.setLocalDescription(o);
        rtcSenden('sdp', { type: o.type, sdp: o.sdp });
    }
}

function liveStoppen() {
    clearTimeout(LIVE.notTimer); clearInterval(LIVE.bildTimer);
    if (LIVE.pc) { try { LIVE.pc.close(); } catch (e) { /* schon zu */ } }
    spielbildStoppen();
    Object.assign(LIVE, { pc: null, fremd: null, fremdBild: null, modus: 'aus', wartend: [], kandidaten: [], senden: false });
}

// Streams nach jedem Neuzeichnen wieder an die Video-Elemente hängen
function videoNeu() {
    if (aktuelleAnsicht !== 'anruf' || !(S.tel.aktiv && S.tel.aktiv.video)) return;
    if (!$('#v-partner')) return neuZeichnen();
    videoAnhaengen();
}
function videoAnhaengen() {
    const p = $('#v-partner'); const ich = $('#v-ich'); const nb = $('#v-notbild'); const st = $('#v-zustand');
    if (p && LIVE.fremd && p.srcObject !== LIVE.fremd) { p.srcObject = LIVE.fremd; p.play().catch(() => {}); }
    if (ich && LIVE.lokal && ich.srcObject !== LIVE.lokal) { ich.srcObject = LIVE.lokal; ich.play().catch(() => {}); }
    const live = LIVE.modus === 'live' && LIVE.fremd;
    if (p) p.style.display = live ? '' : 'none';
    if (nb) { nb.style.display = !live && LIVE.fremdBild ? '' : 'none'; if (LIVE.fremdBild) nb.src = LIVE.fremdBild; }
    const warte = $('#v-warte'); if (warte) warte.style.display = live || LIVE.fremdBild ? 'none' : '';
    if (st) { st.textContent = !live && LIVE.fremdBild ? 'Langsame Verbindung' : ''; st.style.display = st.textContent ? '' : 'none'; }
    const k = $('#v-kamera small'); if (k) k.textContent = LIVE.kamera === 'front' ? 'Rückkamera' : 'Frontkamera';
}

Object.assign(aktionen, {
    async kameraWechsel() {
        const r = await post('kameraWechsel');
        if (r && r.kamera) LIVE.kamera = r.kamera;
        videoAnhaengen();
    },
});

Object.assign(handler, {
    videoStart(d) { liveStarten(d); },
    videoStop() { liveStoppen(); videoNeu(); },
    videoSenden(d) {
        LIVE.senden = !!d.an;
        if (d.kamera) LIVE.kamera = d.kamera;
        if (LIVE.lokal) LIVE.lokal.getTracks().forEach((t) => { t.enabled = LIVE.senden; });
        videoAnhaengen();
    },
    rtc(d) { rtcVerarbeiten({ typ: d.typ, daten: d.daten }); },
    videoFremdbild(d) {
        LIVE.fremdBild = d.bild;
        if (LIVE.modus !== 'live') videoAnhaengen();
    },
});
