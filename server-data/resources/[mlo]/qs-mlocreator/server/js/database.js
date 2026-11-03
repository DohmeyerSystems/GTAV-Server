const fs = require('fs')
const path = require('path')
const zlib = require('zlib')

const RES = GetCurrentResourceName()
const ROOT = path.join(GetResourcePath(RES), 'data', 'database')

const state = {
  ready: false,
  loading: false,
  error: null,
  catalog: null, // { names: string[], dict: Record<string,{group,dict,y,txd}>, byHash: Record<number,string>, nameCount }
  world: null,   // { cellSize, cells: Record<string, any[]>, itemCount, cellCount }
  ybn: null,     // { rows, byName, names, nameCount, cellSize }
}

function log(msg) {
  console.log(`[${RES}][db] ${msg}`)
}

function warn(msg) {
  console.warn(`[${RES}][db] ${msg}`)
}

function readB64Json(fileName) {
  const full = path.join(ROOT, fileName)
  if (!fs.existsSync(full)) {
    return null
  }
  const b64 = fs.readFileSync(full, 'utf8')
  const buf = Buffer.from(b64, 'base64')
  const raw = zlib.gunzipSync(buf)
  return JSON.parse(raw.toString('utf8'))
}

function joaat(str) {
  let hash = 0
  const s = String(str).toLowerCase()
  for (let i = 0; i < s.length; i++) {
    hash = (hash + s.charCodeAt(i)) >>> 0
    hash = (hash + ((hash << 10) >>> 0)) >>> 0
    hash ^= hash >>> 6
  }
  hash = (hash + ((hash << 3) >>> 0)) >>> 0
  hash ^= hash >>> 11
  hash = (hash + ((hash << 15) >>> 0)) >>> 0
  return hash | 0
}

function normHash(h) {
  h = Number(h)
  if (!Number.isFinite(h)) return null
  h = h | 0
  return h
}

function buildCatalog(decoded) {
  const dict = Object.create(null)
  const names = []
  const byHash = Object.create(null)

  if (decoded && decoded.format === 'qs.catalog/1' && Array.isArray(decoded.rows)) {
    for (const row of decoded.rows) {
      if (!Array.isArray(row) || typeof row[0] !== 'string') continue
      const id = row[0]
      const group = row[1] || ''
      const d = row[2] || ''
      names.push(id)
      dict[id] = { group, dict: d, y: group, txd: d }
      byHash[joaat(id)] = id
    }
  } else if (decoded && typeof decoded === 'object') {
    for (const [name, meta] of Object.entries(decoded)) {
      if (typeof name !== 'string' || !meta || typeof meta !== 'object') continue
      const group = meta.group || meta.y || ''
      const d = meta.dict || meta.txd || ''
      names.push(name)
      dict[name] = { group, dict: d, y: group, txd: d }
      byHash[joaat(name)] = name
    }
  }

  return { names, dict, byHash, nameCount: names.length }
}

function buildYbn(decoded) {
  const rows = (decoded && decoded.rows) || []
  const byName = Object.create(null)
  const names = []
  for (const row of rows) {
    if (!Array.isArray(row) || typeof row[0] !== 'string') continue
    const id = row[0]
    const minX = Number(row[1]) || 0
    const minY = Number(row[2]) || 0
    const minZ = Number(row[3]) || 0
    const maxX = Number(row[4]) || 0
    const maxY = Number(row[5]) || 0
    const maxZ = Number(row[6]) || 0
    const cx = (minX + maxX) * 0.5
    const cy = (minY + maxY) * 0.5
    const cz = (minZ + maxZ) * 0.5
    const entry = {
      min: { x: minX, y: minY, z: minZ },
      max: { x: maxX, y: maxY, z: maxZ },
      center: { x: cx, y: cy, z: cz },
      size: {
        x: Math.abs(maxX - minX),
        y: Math.abs(maxY - minY),
        z: Math.abs(maxZ - minZ),
      },
    }
    byName[id] = entry
    names.push(id)
  }
  return {
    rows,
    byName,
    names,
    nameCount: names.length,
    cellSize: (decoded && decoded.cellSize) || 256,
  }
}

function buildWorld(decoded) {
  return {
    cellSize: (decoded && decoded.cellSize) || 128,
    itemCount: (decoded && decoded.itemCount) || 0,
    cellCount: (decoded && decoded.cellCount) || 0,
    cells: (decoded && decoded.cells) || {},
  }
}

function ensureLoaded() {
  if (state.ready) return true
  if (state.loading) return false
  state.loading = true
  state.error = null

  try {
    const catalogRaw = readB64Json('catalog.json.b64')
    if (catalogRaw) {
      state.catalog = buildCatalog(catalogRaw)
    } else {
      warn('catalog.json.b64 missing')
      state.catalog = { names: [], dict: Object.create(null), byHash: Object.create(null), nameCount: 0 }
    }

    const worldRaw = readB64Json('world.json.b64')
    if (worldRaw && (worldRaw.format === 'qs.world.pack/1' || worldRaw.cells)) {
      state.world = buildWorld(worldRaw)
    } else {
      warn('world.json.b64 missing or invalid')
      state.world = { cellSize: 128, itemCount: 0, cellCount: 0, cells: {} }
    }

    const ybnRaw = readB64Json('ybn.json.b64')
    if (ybnRaw && (ybnRaw.format === 'qs.ybn.pack/1' || ybnRaw.format === 'qs.ybn.index/1' || ybnRaw.rows)) {
      state.ybn = buildYbn(ybnRaw)
    } else {
      warn('ybn.json.b64 missing or invalid')
      state.ybn = { rows: [], byName: Object.create(null), names: [], nameCount: 0, cellSize: 256 }
    }

    state.ready = true
    state.loading = false
    return true
  } catch (e) {
    state.loading = false
    state.error = String(e && e.message ? e.message : e)
    warn(`load failed: ${state.error}`)
    return false
  }
}

function pointInPoly(x, y, polygon) {
  let inside = false
  for (let i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
    const xi = polygon[i].x
    const yi = polygon[i].y
    const xj = polygon[j].x
    const yj = polygon[j].y
    const intersect = yi > y !== yj > y && x < ((xj - xi) * (y - yi)) / (yj - yi + 1e-12) + xi
    if (intersect) inside = !inside
  }
  return inside
}

function parseHashQuery(query) {
  if (/^0[xX][0-9a-fA-F]+$/.test(query)) return normHash(parseInt(query, 16))
  if (/^-?\d+$/.test(query) && query.length >= 5) return normHash(Number(query))
  return null
}

exports('dbReady', () => {
  ensureLoaded()
  return state.ready === true
})

exports('dbStats', () => {
  ensureLoaded()
  return {
    loaded: state.ready,
    loading: state.loading,
    error: state.error,
    nameCount: state.catalog ? state.catalog.nameCount : 0,
    worldReady: !!(state.world && state.world.cellCount > 0),
    worldItems: state.world ? state.world.itemCount : 0,
    ybnReady: !!(state.ybn && state.ybn.nameCount > 0),
    ybnCount: state.ybn ? state.ybn.nameCount : 0,
  }
})

exports('dbCatalogSearch', (query, offset, limit) => {
  ensureLoaded()
  const cat = state.catalog
  query = typeof query === 'string' ? query.toLowerCase().trim() : ''
  offset = Math.max(0, Number(offset) || 0)
  limit = Math.min(Number(limit) || 80, 400)

  const empty = { items: [], total: 0, offset, limit, nameCount: cat.nameCount }
  if (query.length < 2) return empty

  const asHash = parseHashQuery(query)
  if (asHash != null) {
    const name = cat.byHash[asHash]
    if (!name) return empty
    const meta = cat.dict[name] || {}
    return {
      items: [{ name, y: meta.y, txd: meta.txd, hash: asHash }],
      total: 1,
      offset: 0,
      limit,
      nameCount: cat.nameCount,
    }
  }

  const items = []
  let total = 0
  for (let i = 0; i < cat.names.length; i++) {
    const name = cat.names[i]
    if (name.toLowerCase().includes(query)) {
      total++
      if (total > offset && items.length < limit) {
        const meta = cat.dict[name] || {}
        items.push({
          name,
          y: meta.y,
          txd: meta.txd,
          hash: joaat(name),
        })
      }
    }
  }
  return { items, total, offset, limit, nameCount: cat.nameCount }
})

exports('dbCatalogGet', (name) => {
  ensureLoaded()
  if (typeof name !== 'string') return null
  const meta = state.catalog.dict[name]
  if (!meta) return null
  return { name, y: meta.y, txd: meta.txd, hash: joaat(name) }
})

exports('dbCatalogResolve', (hash) => {
  ensureLoaded()
  const h = normHash(hash)
  if (h == null) return null
  const name = state.catalog.byHash[h]
  if (!name) return null
  const meta = state.catalog.dict[name] || {}
  return { name, y: meta.y, txd: meta.txd, hash: h }
})

exports('dbCatalogResolveMany', (hashes) => {
  ensureLoaded()
  const out = {}
  if (!Array.isArray(hashes)) return out
  const n = Math.min(hashes.length, 200)
  for (let i = 0; i < n; i++) {
    const h = normHash(hashes[i])
    if (h == null) continue
    const name = state.catalog.byHash[h]
    if (!name) continue
    const meta = state.catalog.dict[name] || {}
    out[String(h)] = { name, y: meta.y, txd: meta.txd, hash: h }
  }
  return out
})

exports('dbWorldScan', (polygon, minZ, maxZ, limit) => {
  ensureLoaded()
  const world = state.world
  if (!world || !polygon || polygon.length < 3) {
    return { ok: false, results: [], reason: 'no_world_index' }
  }
  if (world.cellCount === 0) {
    return { ok: false, results: [], reason: 'no_world_index' }
  }

  // Cut resolve needs room for map shells in dense streets; a hard 200 cap fills with props
  // before buildings and the drawable half of a cut never sees the model it should rewrite.
  limit = Math.min(Math.max(Number(limit) || 120, 1), 5000)
  minZ = Number(minZ)
  maxZ = Number(maxZ)
  if (!Number.isFinite(minZ)) minZ = -9999
  if (!Number.isFinite(maxZ)) maxZ = 9999

  let minX = polygon[0].x
  let maxX = polygon[0].x
  let minY = polygon[0].y
  let maxY = polygon[0].y
  for (let i = 1; i < polygon.length; i++) {
    const p = polygon[i]
    if (p.x < minX) minX = p.x
    if (p.x > maxX) maxX = p.x
    if (p.y < minY) minY = p.y
    if (p.y > maxY) maxY = p.y
  }

  const size = world.cellSize || 128
  const cx0 = Math.floor(minX / size)
  const cx1 = Math.floor(maxX / size)
  const cy0 = Math.floor(minY / size)
  const cy1 = Math.floor(maxY / size)

  const junk = ['lod', 'ladder', 'light', 'ovh', 'decal']
  const byName = Object.create(null)
  const results = []

  for (let cx = cx0; cx <= cx1; cx++) {
    for (let cy = cy0; cy <= cy1; cy++) {
      const key = `${cx}_${cy}`
      const items = world.cells[key]
      if (!items) continue
      for (let i = 0; i < items.length; i++) {
        const row = items[i]
        const id = row[0]
        const x = row[1]
        const y = row[2]
        const z = row[3]
        if (!id || x == null || y == null || z == null) continue
        if (z < minZ || z > maxZ) continue
        if (!pointInPoly(x, y, polygon)) continue
        const lower = String(id).toLowerCase()
        let skip = false
        for (const token of junk) {
          if (lower.includes(token)) {
            skip = true
            break
          }
        }
        if (skip) continue
        if (byName[id]) {
          byName[id].count = (byName[id].count || 1) + 1
        } else {
          const entry = {
            name: id,
            ymap: row[4] ?? null,
            pos: { x, y, z },
            count: 1,
            named: true,
          }
          byName[id] = entry
          results.push(entry)
        }
      }
    }
  }

  // Prefer map shells over street props when trimming: prop_* fills dense cells and would
  // otherwise crowd the buildings a cut actually needs out of the result list.
  const rank = (name) => {
    const n = String(name).toLowerCase()
    if (n.startsWith('prop_') || n.startsWith('prop')) return 2
    if (n.includes('dumpster') || n.includes('binbag') || n.includes('rub_') || n.includes('trash')) return 3
    if (/_bld\d|_building|building_/.test(n)) return 0
    return 1
  }
  results.sort((a, b) => {
    const ra = rank(a.name)
    const rb = rank(b.name)
    if (ra !== rb) return ra - rb
    return String(a.name).localeCompare(String(b.name))
  })
  return { ok: true, results: results.slice(0, limit), source: 'world' }
})

/**
 * How many places the map puts each of these models.
 *
 * The one number that decides how a cut lands. A model the map places once can have the game's own
 * file replaced under it, because changing that file changes that one building. A model placed two
 * hundred times cannot: cutting the door off one garage would take the door off all of them, so the
 * cut copy needs a name of its own and a placement of its own.
 *
 * Counted by walking the world index once and keeping the tally. The index is a spatial grid, not a
 * name index, so there is no cheaper way to ask — but the answer never changes while the process
 * runs, and the walk is a few hundred thousand array reads.
 */
let worldCounts = null

exports('dbWorldCountNames', (names) => {
  ensureLoaded()
  const world = state.world
  const out = Object.create(null)
  if (!world || !Array.isArray(names)) return out

  if (!worldCounts) {
    worldCounts = new Map()
    for (const key of Object.keys(world.cells)) {
      const items = world.cells[key]
      if (!Array.isArray(items)) continue
      for (let i = 0; i < items.length; i++) {
        const row = items[i]
        if (!Array.isArray(row) || typeof row[0] !== 'string') continue
        const id = row[0].toLowerCase()
        worldCounts.set(id, (worldCounts.get(id) || 0) + 1)
      }
    }
    log(`world usage counted: ${worldCounts.size} distinct models`)
  }

  for (const name of names) {
    if (typeof name !== 'string' || !name) continue
    out[name] = worldCounts.get(name.toLowerCase()) || 0
  }
  return out
})

exports('dbWorldFindName', (name, origin, radius) => {
  ensureLoaded()
  const world = state.world
  if (!world || typeof name !== 'string' || !name) return null
  const needle = name.toLowerCase()
  const ox = Number(origin && origin.x) || 0
  const oy = Number(origin && origin.y) || 0
  const oz = Number(origin && origin.z) || 0
  const r = Number(radius) || 160
  const r2 = r * r
  const size = world.cellSize || 128
  const cx0 = Math.floor((ox - r) / size)
  const cx1 = Math.floor((ox + r) / size)
  const cy0 = Math.floor((oy - r) / size)
  const cy1 = Math.floor((oy + r) / size)
  let best = null
  let bestD = r2
  for (let cx = cx0; cx <= cx1; cx++) {
    for (let cy = cy0; cy <= cy1; cy++) {
      const items = world.cells[`${cx}_${cy}`]
      if (!items) continue
      for (let i = 0; i < items.length; i++) {
        const row = items[i]
        const id = row[0]
        if (!id || String(id).toLowerCase() !== needle) continue
        const x = row[1]
        const y = row[2]
        const z = row[3]
        if (x == null || y == null || z == null) continue
        const dx = x - ox
        const dy = y - oy
        const dz = z - oz
        const d = dx * dx + dy * dy + dz * dz
        if (d <= bestD) {
          bestD = d
          best = { name: id, pos: { x, y, z }, ymap: row[4] ?? null }
        }
      }
    }
  }
  return best
})

exports('dbYbnSearch', (query, offset, limit) => {
  ensureLoaded()
  const ybn = state.ybn
  query = typeof query === 'string' ? query.toLowerCase().trim() : ''
  offset = Math.max(0, Number(offset) || 0)
  limit = Math.min(Number(limit) || 80, 400)
  const empty = { items: [], total: 0, offset, limit, nameCount: ybn.nameCount, kind: 'ybn' }
  if (query.length < 2) return empty

  const items = []
  let total = 0
  for (let i = 0; i < ybn.names.length; i++) {
    const name = ybn.names[i]
    if (name.toLowerCase().includes(query)) {
      total++
      if (total > offset && items.length < limit) {
        const b = ybn.byName[name]
        items.push({
          name,
          kind: 'ybn',
          y: b ? `${b.size.x.toFixed(0)}x${b.size.y.toFixed(0)}x${b.size.z.toFixed(0)}` : null,
          txd: 'ybn',
          pos: b ? b.center : null,
          size: b ? b.size : null,
        })
      }
    }
  }
  return { items, total, offset, limit, nameCount: ybn.nameCount, kind: 'ybn' }
})

exports('dbYbnGet', (name) => {
  ensureLoaded()
  if (typeof name !== 'string') return null
  const b = state.ybn.byName[name]
  if (!b) return null
  return {
    name,
    kind: 'ybn',
    pos: b.center,
    min: b.min,
    max: b.max,
    size: b.size,
    named: true,
    stats: { mesh: 0, box: 1, prims: 0, hasGeo: false },
  }
})

exports('dbYbnScan', (polygon, minZ, maxZ, limit, center) => {
  ensureLoaded()
  const ybn = state.ybn
  if (!ybn || ybn.nameCount === 0) {
    return { ok: false, results: [], reason: 'no_ybn_index' }
  }
  if (!polygon || polygon.length < 3) {
    return { ok: true, results: [], source: 'ybn' }
  }

  limit = Math.min(Number(limit) || 25, 40)
  minZ = Number(minZ)
  maxZ = Number(maxZ)
  if (!Number.isFinite(minZ)) minZ = -9999
  if (!Number.isFinite(maxZ)) maxZ = 9999

  let minX = polygon[0].x
  let maxX = polygon[0].x
  let minY = polygon[0].y
  let maxY = polygon[0].y
  for (let i = 1; i < polygon.length; i++) {
    const p = polygon[i]
    if (p.x < minX) minX = p.x
    if (p.x > maxX) maxX = p.x
    if (p.y < minY) minY = p.y
    if (p.y > maxY) maxY = p.y
  }

  const cxCenter = center && center.x != null ? center.x : (minX + maxX) * 0.5
  const cyCenter = center && center.y != null ? center.y : (minY + maxY) * 0.5

  const hits = []
  for (let i = 0; i < ybn.names.length; i++) {
    const id = ybn.names[i]
    const b = ybn.byName[id]
    if (!b) continue
    const n = id.toLowerCase()
    if (n.includes('kjui') || n.includes('ma@')) continue

    // AABB vs scan AABB + Z overlap
    if (maxX < b.min.x || minX > b.max.x || maxY < b.min.y || minY > b.max.y) continue
    if (maxZ < b.min.z || minZ > b.max.z) continue

    const c = b.center
    const dist = Math.hypot(c.x - cxCenter, c.y - cyCenter)
    hits.push({
      name: id,
      kind: 'ybn',
      pos: { x: c.x, y: c.y, z: c.z },
      min: b.min,
      max: b.max,
      size: b.size,
      distance: dist,
      named: true,
      count: 1,
    })
  }

  hits.sort((a, b) => a.distance - b.distance)
  return { ok: true, results: hits.slice(0, limit), source: 'ybn' }
})

exports('dbYbnProbe', (point, limit, zPad) => {
  ensureLoaded()
  const ybn = state.ybn
  if (!ybn || ybn.nameCount === 0) {
    return { ok: false, results: [], reason: 'no_ybn_index' }
  }
  if (!point || point.x == null || point.y == null) {
    return { ok: true, results: [], source: 'ybn' }
  }

  const px = Number(point.x)
  const py = Number(point.y)
  const pz = Number(point.z)
  limit = Math.min(Number(limit) || 32, 48)
  zPad = Number.isFinite(Number(zPad)) ? Number(zPad) : 14
  const zLo = Number.isFinite(pz) ? pz - zPad : -9999
  const zHi = Number.isFinite(pz) ? pz + zPad : 9999

  const hits = []
  for (let i = 0; i < ybn.names.length; i++) {
    const id = ybn.names[i]
    const b = ybn.byName[id]
    if (!b) continue

    if (px < b.min.x || px > b.max.x || py < b.min.y || py > b.max.y) continue
    if (zHi < b.min.z || zLo > b.max.z) continue

    const c = b.center
    const dist = Math.sqrt((c.x - px) * (c.x - px) + (c.y - py) * (c.y - py) + (c.z - (Number.isFinite(pz) ? pz : c.z)) ** 2)
    hits.push({
      name: id,
      kind: 'ybn',
      pos: { x: c.x, y: c.y, z: c.z },
      min: b.min,
      max: b.max,
      size: b.size,
      distance: dist,
      named: true,
      count: 1,
    })
  }

  hits.sort((a, b) => a.distance - b.distance)
  return { ok: true, results: hits.slice(0, limit), source: 'ybn' }
})

setImmediate(() => {
  ensureLoaded()
})
