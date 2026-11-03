/*
 * Compressed HTTP for the collision server.
 *
 * FiveM's PerformHttpRequest never sends Accept-Encoding, so the collision server, which honours
 * that header, answers every Lua request with plain bytes. A downtown /near is 5.4 MB of JSON that
 * the server already holds as an 822 KB gzip, and /draw/index is 29 MB per call. Node, which
 * FXServer embeds, can ask for compression and inflate the answer, so the Lua side routes its
 * collision requests through here (server/modules/collision/http.lua) and gets back exactly the
 * bytes it would have got before, only sooner.
 *
 * The export is callback-shaped on purpose: the Lua callback receives the same four arguments
 * PerformHttpRequest gives (status, body, headers, errorData), with FiveM's quirks kept, so every
 * existing caller works unchanged. A fifth argument `true` means "this module could not even try",
 * and the Lua wrapper then repeats the request through PerformHttpRequest.
 *
 * Only http, https and zlib are used: FXServer runs Node under the permission model, which forbids
 * file writes and child processes but leaves the network alone.
 *
 * Wrapped in a function: every server JS file of a resource shares one scope.
 */
;(() => {
  const http = require('http')
  const https = require('https')
  const zlib = require('zlib')

  // PerformHttpRequest follows redirects by default (followLocation = true), so this does too. The
  // limit only stops a redirect loop from running forever.
  const MAX_REDIRECTS = 5

  // A socket that has said nothing for this long is dead. The Lua callers keep their own, much
  // shorter deadlines; this only makes sure an abandoned request does not hold a socket for good.
  const IDLE_TIMEOUT_MS = 10 * 60 * 1000

  /**
   * The request body as bytes. Lua hands over a string; one that msgpack carried as `bin` arrives
   * as an ArrayBuffer instead, and is sent exactly as it came.
   */
  function bodyBytes(body) {
    if (body == null) return Buffer.alloc(0)
    if (Buffer.isBuffer(body)) return body
    if (body instanceof ArrayBuffer) return Buffer.from(body)
    if (body instanceof Uint8Array) return Buffer.from(body.buffer, body.byteOffset, body.byteLength)
    return Buffer.from(String(body), 'utf8')
  }

  /**
   * The caller's headers, with compression asked for.
   *
   * A caller that named an Accept-Encoding of its own keeps it. Content-Length is always computed
   * here, because a Lua table cannot know what a string is in bytes after the trip across.
   */
  function requestHeaders(given, length) {
    const out = {}
    let hasEncoding = false
    if (given && typeof given === 'object') {
      for (const key of Object.keys(given)) {
        const value = given[key]
        if (value == null) continue
        const lower = key.toLowerCase()
        if (lower === 'content-length') continue
        if (lower === 'accept-encoding') hasEncoding = true
        out[key] = String(value)
      }
    }
    if (!hasEncoding) out['Accept-Encoding'] = 'br, gzip'
    if (length > 0) out['Content-Length'] = String(length)
    return out
  }

  /** Inflate a body by its Content-Encoding, without blocking the server thread. */
  function decode(encoding, raw, done) {
    const name = String(encoding || '').trim().toLowerCase()
    if (name === '' || name === 'identity' || raw.length === 0) return done(null, raw)
    if (name === 'br') return zlib.brotliDecompress(raw, done)
    if (name === 'gzip' || name === 'x-gzip') return zlib.gunzip(raw, done)
    // "deflate" is meant to be zlib-wrapped, but some servers send it raw; inflate tells them apart.
    if (name === 'deflate') {
      return zlib.inflate(raw, (err, out) => err ? zlib.inflateRaw(raw, done) : done(null, out))
    }
    done(new Error('unsupported Content-Encoding: ' + name))
  }

  /**
   * Response headers in the shape PerformHttpRequest gives them: one string per name, or an array
   * when a name repeats. The encoding header goes, and the length is the decoded one, because the
   * body handed back is the decoded body.
   */
  function responseHeaders(res, decodedLength) {
    const out = {}
    const raw = res.rawHeaders || []
    for (let i = 0; i + 1 < raw.length; i += 2) {
      const key = raw[i]
      const lower = key.toLowerCase()
      if (lower === 'content-encoding' || lower === 'content-length' || lower === 'transfer-encoding') continue
      const value = raw[i + 1]
      if (out[key] === undefined) out[key] = value
      else if (Array.isArray(out[key])) out[key].push(value)
      else out[key] = [out[key], value]
    }
    out['Content-Length'] = String(decodedLength)
    return out
  }

  /**
   * Bytes for the Lua side, as an ArrayBuffer of exactly their length.
   *
   * FXServer's JS runtime packs arguments with msgpack-lite under `binarraybuffer: true`, which
   * writes an ArrayBuffer as `bin` and nothing else: a Buffer or a Uint8Array goes out as a map of
   * index to byte. Lua's MessagePack reads `bin` as a plain string, so an ArrayBuffer is how the
   * body arrives as the same Lua string PerformHttpRequest would have given, byte for byte, with no
   * UTF-8 round trip to damage it.
   */
  function forLua(buffer) {
    return buffer.buffer.slice(buffer.byteOffset, buffer.byteOffset + buffer.byteLength)
  }

  /**
   * One request, redirects followed, the answer decoded.
   *
   * `finish(status, body, headers, errorData, fallback)` is called exactly once.
   */
  function perform(method, url, body, headers, redirects, finish) {
    let target
    try {
      target = new URL(url)
    } catch (e) {
      return finish(0, null, {}, 'bad url: ' + url, true)
    }
    const client = target.protocol === 'https:' ? https : target.protocol === 'http:' ? http : null
    if (!client) return finish(0, null, {}, 'unsupported protocol: ' + target.protocol, true)

    const payload = bodyBytes(body)
    const options = {
      method,
      headers: requestHeaders(headers, payload.length),
      timeout: IDLE_TIMEOUT_MS,
    }

    let settled = false
    const settle = (...args) => {
      if (settled) return
      settled = true
      finish(...args)
    }

    const req = client.request(target, options, (res) => {
      const status = res.statusCode || 0

      // Redirects, the way curl's followLocation takes them: a 303, or a 301/302 after a POST,
      // becomes a GET without a body; 307 and 308 repeat the request as it was.
      const location = res.headers.location
      if (location && status >= 300 && status < 400 && redirects < MAX_REDIRECTS) {
        res.resume()
        const next = new URL(location, target).toString()
        const keep = status === 307 || status === 308 || (method === 'GET' || method === 'HEAD')
        return perform(keep ? method : 'GET', next, keep ? body : null, headers, redirects + 1, settle)
      }

      const chunks = []
      let wire = 0
      res.on('data', (chunk) => { chunks.push(chunk); wire += chunk.length })
      res.on('error', (err) => settle(0, null, {}, String(err && err.message || err)))
      res.on('end', () => {
        const raw = Buffer.concat(chunks, wire)
        decode(res.headers['content-encoding'], raw, (err, plain) => {
          if (err) {
            // Bytes arrived that this module cannot read. PerformHttpRequest never asked for an
            // encoding, so it would have got plain ones: let it ask again.
            return settle(0, null, {}, 'decode failed: ' + String(err.message || err), true)
          }

          // FiveM's HTTP client treats 400 and above as a failure: the body goes as nil and the
          // text of the answer travels in errorData behind "HTTP <code>: ", with empty headers.
          if (status >= 400) {
            const errorData = Buffer.concat([Buffer.from('HTTP ' + status + ': ', 'latin1'), plain])
            return settle(status, null, {}, forLua(errorData))
          }
          settle(status, forLua(plain), responseHeaders(res, plain.length), null)
        })
      })
    })

    req.on('timeout', () => req.destroy(new Error('timed out')))
    // A connection that never answered is status 0 with the reason in errorData, as curl reports it.
    req.on('error', (err) => settle(0, null, {}, String(err && err.message || err)))
    if (payload.length > 0) req.end(payload)
    else req.end()
  }

  /**
   * Lua: exports[res]:CollFetch(url, method, body, headers, cb)
   *
   * Returns nothing straight away; `cb(status, body, headers, errorData, fallback)` runs later, once.
   */
  function collFetch(url, method, body, headers, cb) {
    if (typeof cb !== 'function') throw new Error('CollFetch: a callback is required')
    const verb = String(method || 'GET').toUpperCase()
    const finish = (status, out, hdrs, errorData, fallback) => {
      try {
        cb(status, out, hdrs, errorData, fallback === true)
      } catch (e) {
        console.error('[collfetch] callback failed: ' + String(e && e.stack || e))
      }
    }
    try {
      perform(verb, String(url), body, headers, 0, finish)
    } catch (e) {
      finish(0, null, {}, String(e && e.message || e), true)
    }
  }

  exports('CollFetch', collFetch)
})()
