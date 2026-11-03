/*
 * The Architect store, relayed through the game server.
 *
 * The studio page fetches the store (/arch/*) straight from the collision server. When the
 * player's browser cannot reach it (a LAN address, a firewall, a private-network block), the page
 * asks again through here: NUI -> client Lua -> server Lua (permission, config) -> this file ->
 * collision server, and the answer goes back to the one player as a single latent event, base64
 * because NUI messages are JSON.
 *
 * Only the store's own routes are relayed, never an arbitrary URL: the base is the configured
 * collision server and the path must be one of the routes store.ts asks for.
 *
 * Answers are kept in memory (least recently used, bounded by bytes): everything under a
 * non-empty ?v=<dataVersion> is immutable, the manifest is kept for a few seconds only (it is what
 * every other cache key is made of). One answer serves every player asking the same thing.
 *
 * The core (createRelay) is plain Node, so it can be required and timed outside the game.
 * Wrapped in a function: every server JS file of a resource shares one scope.
 */
;(() => {
  const http = require('http')
  const https = require('https')
  const zlib = require('zlib')
  const crypto = require('crypto')

  const GET_ROUTES = /^\/arch\/(manifest|materials|lights|index|site|physics|prop\/[^?#]+|tex\/[^?#]+|dds\/[^?#]+)$/
  const POST_ROUTES = /^\/arch\/(batch|lot)$/
  const MAX_PATH = 2048
  const MAX_BODY = 512 * 1024
  const MANIFEST_TTL_MS = 5000
  // Bodies smaller than this go as they are: compressing them saves less than it costs.
  const GZIP_MIN = 16 * 1024

  /** Whether `method path` is a store request the relay may make. */
  function allowedRequest(method, path) {
    if (typeof path !== 'string' || path.length === 0 || path.length > MAX_PATH) return false
    if (path.includes('..') || path.includes('\\') || path.includes('//') || /[\s#]/.test(path)) return false
    const q = path.indexOf('?')
    const route = q < 0 ? path : path.slice(0, q)
    if (method === 'GET') return GET_ROUTES.test(route)
    if (method === 'POST') return POST_ROUTES.test(route)
    return false
  }

  /** How long an answer may be kept, ms: 0 = not at all. */
  function ttlFor(path, status) {
    if (status !== 200) return 0
    const q = path.indexOf('?')
    const route = q < 0 ? path : path.slice(0, q)
    if (route === '/arch/manifest') return MANIFEST_TTL_MS
    const v = q < 0 ? null : new URLSearchParams(path.slice(q + 1)).get('v')
    return v ? Infinity : 0
  }

  function cacheKey(method, path, body) {
    return crypto.createHash('sha1').update(method + ' ' + path + '\n').update(body || '').digest('hex')
  }

  /** A map bounded by the bytes of what it holds, the least recently used dropped first. */
  class ByteLru {
    constructor(maxBytes) {
      this.maxBytes = Math.max(0, maxBytes | 0)
      this.bytes = 0
      this.map = new Map()
    }
    get(key) {
      const e = this.map.get(key)
      if (!e) return undefined
      if (e.expires <= Date.now()) {
        this.delete(key)
        return undefined
      }
      this.map.delete(key)
      this.map.set(key, e)
      return e.value
    }
    set(key, value, size, ttlMs) {
      if (!(ttlMs > 0) || size > this.maxBytes) return false
      this.delete(key)
      this.map.set(key, { value, size, expires: Date.now() + ttlMs })
      this.bytes += size
      for (const [k] of this.map) {
        if (this.bytes <= this.maxBytes) break
        this.delete(k)
      }
      return true
    }
    delete(key) {
      const e = this.map.get(key)
      if (!e) return
      this.map.delete(key)
      this.bytes -= e.size
    }
    get size() {
      return this.map.size
    }
  }

  /** One request to the collision server; the body as it came (gzip kept, anything else decoded). */
  function upstream(base, key, method, path, body, timeoutMs) {
    return new Promise((resolve) => {
      let target
      try {
        target = new URL(base.replace(/\/+$/, '') + path)
      } catch (e) {
        return resolve({ status: 0, error: 'bad_url' })
      }
      const client = target.protocol === 'https:' ? https : target.protocol === 'http:' ? http : null
      if (!client) return resolve({ status: 0, error: 'bad_protocol' })
      const payload = Buffer.from(body || '', 'utf8')
      const headers = { 'Accept-Encoding': 'gzip' }
      if (key) headers['Authorization'] = 'Bearer ' + key
      if (method === 'POST') {
        headers['Content-Type'] = 'application/json'
        headers['Content-Length'] = String(payload.length)
      }
      let done = false
      const finish = (v) => {
        if (done) return
        done = true
        clearTimeout(timer)
        resolve(v)
      }
      const req = client.request(target, { method, headers }, (res) => {
        const chunks = []
        res.on('data', (c) => chunks.push(c))
        res.on('error', (err) => finish({ status: 0, error: String(err && err.message || err) }))
        res.on('end', () => {
          const raw = Buffer.concat(chunks)
          const enc = String(res.headers['content-encoding'] || '').trim().toLowerCase()
          const answer = (enc2, data) => finish({ status: res.statusCode || 0, enc: enc2, ctype: String(res.headers['content-type'] || ''), body: data })
          if (!enc || enc === 'identity' || raw.length === 0) return answer('', raw)
          if (enc === 'gzip' || enc === 'x-gzip') return answer('gzip', raw)
          const inflate = enc === 'br' ? zlib.brotliDecompress : enc === 'deflate' ? zlib.inflate : null
          if (!inflate) return finish({ status: 0, error: 'encoding ' + enc })
          inflate(raw, (err, out) => (err ? finish({ status: 0, error: 'decode failed' }) : answer('', out)))
        })
      })
      const timer = setTimeout(() => req.destroy(new Error('timed out')), timeoutMs)
      req.on('error', (err) => finish({ status: 0, error: String(err && err.message || err) }))
      if (payload.length) req.end(payload)
      else req.end()
    })
  }

  /**
   * What goes on the wire to the player: gzip when it is worth it. A QAR2 batch is already brotli
   * item by item, so it goes as it is.
   */
  function wireForm(ans) {
    return new Promise((resolve) => {
      const body = ans.body
      const qar2 = body.length >= 4 && body.readUInt32LE(0) === 0x32524151
      if (ans.enc === 'gzip' || body.length < GZIP_MIN || qar2) return resolve({ enc: ans.enc, data: body })
      zlib.gzip(body, { level: 5 }, (err, packed) => {
        if (err || packed.length > body.length * 0.9) return resolve({ enc: '', data: body })
        resolve({ enc: 'gzip', data: packed })
      })
    })
  }

  /**
   * The relay core. `handle` answers `{ status, enc, ctype, b64, size, cached, ms, error }`;
   * status 0 means the collision server was never reached.
   */
  function createRelay(opts) {
    const o = opts || {}
    const cache = new ByteLru((o.maxBytes || 96 * 1024 * 1024))
    const timeoutMs = o.timeoutMs || 60000
    const inFlight = new Map()
    const stats = { requests: 0, hits: 0, upstream: 0, failed: 0 }

    async function fetchOnce(base, key, method, path, body, ck) {
      const t0 = Date.now()
      stats.upstream++
      const ans = await upstream(base, key, method, path, body, timeoutMs)
      if (!ans.status) {
        stats.failed++
        return { status: 0, error: ans.error || 'unreachable', b64: '', size: 0, ms: Date.now() - t0 }
      }
      const wire = await wireForm(ans)
      const b64 = wire.data.toString('base64')
      const out = { status: ans.status, enc: wire.enc, ctype: ans.ctype, b64, size: wire.data.length, ms: Date.now() - t0 }
      cache.set(ck, out, b64.length + 256, ttlFor(path, ans.status))
      return out
    }

    async function handle(req) {
      stats.requests++
      const method = String(req.method || 'GET').toUpperCase()
      const path = String(req.path || '')
      const body = method === 'POST' ? String(req.body || '') : ''
      if (!req.base) return { status: 0, error: 'no_server', b64: '' }
      if (!allowedRequest(method, path)) return { status: 403, error: 'path_not_allowed', b64: '' }
      if (body.length > MAX_BODY) return { status: 413, error: 'body_too_large', b64: '' }
      const ck = cacheKey(method, String(req.base) + path, body)
      const hit = cache.get(ck)
      if (hit) {
        stats.hits++
        return Object.assign({}, hit, { cached: true, ms: 0 })
      }
      // Two players asking the same thing at once share one upstream request.
      let p = inFlight.get(ck)
      if (!p) {
        p = fetchOnce(String(req.base), req.key ? String(req.key) : '', method, path, body, ck)
        inFlight.set(ck, p)
        p.finally(() => inFlight.delete(ck)).catch(() => {})
      }
      return Object.assign({}, await p, { cached: false })
    }

    return { handle, cache, stats }
  }

  const api = { createRelay, allowedRequest, ttlFor, cacheKey, ByteLru }
  if (typeof module !== 'undefined' && module && module.exports) module.exports = api

  // ── In FXServer ──────────────────────────────────────────────────────────
  if (typeof exports === 'function' && typeof TriggerLatentClientEvent === 'function') {
    const mb = Number(GetConvar('qs_mlo_arch_relay_cache_mb', '96')) || 96
    const relay = createRelay({ maxBytes: Math.max(8, mb) * 1024 * 1024 })
    // Requests a player may have going at once; the page sends at most three.
    const MAX_PER_PLAYER = 6
    const busy = new Map()
    const ANSWER = 'mlocreator:archRelay:answer'

    /**
     * Lua (server/modules/architect/relay.lua), after the permission check:
     * exports[res]:ArchRelay(src, { id, base, key, method, path, body, bps })
     */
    exports('ArchRelay', (src, req) => {
      const target = Number(src)
      const id = req && req.id
      const bps = Math.max(64000, Math.min(Number(req && req.bps) || 2000000, 2000000))
      const n = busy.get(target) || 0
      if (n >= MAX_PER_PLAYER) {
        emitNet(ANSWER, target, id, { status: 429, error: 'busy' }, '')
        return
      }
      busy.set(target, n + 1)
      relay.handle(req || {}).then((out) => {
        const meta = { status: out.status, enc: out.enc || '', ctype: out.ctype || '', size: out.size || 0, cached: !!out.cached, ms: out.ms || 0, error: out.error || null }
        // One event per transfer, paced (latent-event-pacing): small answers go as a plain event.
        if (out.b64.length < 8000) emitNet(ANSWER, target, id, meta, out.b64)
        else TriggerLatentClientEvent(ANSWER, target, bps, id, meta, out.b64)
      }).catch((e) => {
        console.error('[archrelay] ' + String(e && e.stack || e))
        emitNet(ANSWER, target, id, { status: 0, error: 'relay_failed' }, '')
      }).finally(() => {
        const left = (busy.get(target) || 1) - 1
        if (left > 0) busy.set(target, left)
        else busy.delete(target)
      })
    })

    exports('ArchRelayStats', () => ({ ...relay.stats, entries: relay.cache.size, bytes: relay.cache.bytes }))
  }
})()
