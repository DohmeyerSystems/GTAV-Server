/*
  Occluders in the .ymap files of other running map resources.

  The occlusion tool's own database (data/occlusion/vanilla) is the game's files, dumped once. A
  server also runs map resources of its own, and their .ymap files can carry box and model
  occluders that cull a build just as a vanilla one does. This reads them where they are:

    - every started resource but this one and its data folder is walked for .ymap files (READ only:
      FXServer's filesystem permissions limit writes, not reads, and nothing here writes);
    - each file is an RSC7 resource around a meta container, which carries its own structure
      table, so fields are found by NAME (case-preserving joaat) rather than at offsets copied from
      anywhere;
    - box occluders come back as the eight raw shorts the vanilla database stores, model occluders
      as their raw blob in hex, so the Lua side scans and exports both with the same code;
    - a patched copy is the original file with the dropped items compacted out of their arrays and
      the counts lowered: every other byte (entities, lights, extents) is the author's own.

  Results are cached per file by size and mtime; a rescan only reads what changed.
*/

// One scope of its own: FXServer runs every server script of a resource in one context, and
// database.js already declares `fs`.
;(() => {
const fs = require('fs')
const path = require('path')
const zlib = require('zlib')

const RES = GetCurrentResourceName()
const DATA_RES = 'qs-mlocreator-data'

const MAX_FILES = 6000
const MAX_DEPTH = 8
const MAX_BYTES = 32 * 1024 * 1024
const SKIP_DIRS = new Set(['node_modules', '.git', 'web', 'html', 'ui', 'nui', 'dist', 'build', 'cache'])

const RSC7 = 0x37435352
const META_MAGIC = 0x50524430

/** joaat over the bytes as given (the meta format keeps case; see rsc7-meta-format-facts). */
function joaat(text) {
  let h = 0
  for (let i = 0; i < text.length; i++) {
    h = (h + text.charCodeAt(i)) >>> 0
    h = (h + (h << 10)) >>> 0
    h = (h ^ (h >>> 6)) >>> 0
  }
  h = (h + (h << 3)) >>> 0
  h = (h ^ (h >>> 11)) >>> 0
  h = (h + (h << 15)) >>> 0
  return h >>> 0
}

const H = {}
for (const n of ['boxOccluders', 'occludeModels', 'iCenterX', 'iCenterY', 'iCenterZ', 'iCosZ', 'iLength', 'iWidth', 'iHeight', 'iSinZ',
  'bmin', 'bmax', 'dataSize', 'verts', 'numVertsInBytes', 'numTris', 'flags']) H[n] = joaat(n)

// ------------------------------------------------------------------ parsing

/** Inflate an RSC7 file. Returns { header, body } or null when it is not one. */
function openRsc7(file) {
  if (file.length < 16 || file.readUInt32LE(0) !== RSC7) return null
  let body
  try { body = zlib.inflateRawSync(file.subarray(16)) } catch (e) { return null }
  return { header: file.subarray(0, 16), body }
}

/** A system-segment pointer → offset into the body (null when it is not one). */
function sysOffset(body, at) {
  const lo = body.readUInt32LE(at)
  const hi = body.readUInt32LE(at + 4)
  if (hi !== 0 || (lo & 0xF0000000) !== 0x50000000) return null
  const o = lo & 0x0FFFFFFF
  return o < body.length ? o : null
}

/** The meta container: structure infos by hash, data blocks with their body offsets, the root. */
function readMeta(body) {
  if (body.length < 0x70 || body.readUInt32LE(0x10) !== META_MAGIC) return null
  const root = body.readInt32LE(0x1C)
  const structAt = sysOffset(body, 0x20)
  const blockAt = sysOffset(body, 0x30)
  const structCount = body.readUInt16LE(0x48)
  const blockCount = body.readUInt16LE(0x4C)
  if (structAt == null || blockAt == null) return null

  const structs = new Map()
  for (let i = 0; i < structCount; i++) {
    const o = structAt + i * 32
    const name = body.readUInt32LE(o)
    const entriesAt = sysOffset(body, o + 0x10)
    const size = body.readUInt32LE(o + 0x18)
    const count = body.readUInt16LE(o + 0x1E)
    const entries = new Map()
    if (entriesAt != null) {
      for (let e = 0; e < count; e++) {
        const eo = entriesAt + e * 16
        entries.set(body.readUInt32LE(eo), body.readUInt32LE(eo + 4))
      }
    }
    structs.set(name, { size, entries })
  }
  const blocks = []
  for (let i = 0; i < blockCount; i++) {
    const o = blockAt + i * 16
    blocks.push({ name: body.readUInt32LE(o), length: body.readUInt32LE(o + 4), at: sysOffset(body, o + 8) })
  }
  return { root, structs, blocks }
}

/** A packed meta pointer (block index 1-based in the low 12 bits) → body offset. */
function resolvePacked(meta, packed) {
  if (!packed) return null
  const block = meta.blocks[(packed & 0xFFF) - 1]
  if (!block || block.at == null) return null
  const offset = packed >>> 12
  if (offset >= block.length) return null
  return block.at + offset
}

/**
 * Where the occluder arrays of a .ymap live: { box: { field, at, count, size, info }, model: … }.
 * Null when the file is not a CMapData or carries no occluders at all.
 */
function locate(body) {
  const meta = readMeta(body)
  if (!meta) return null
  const rootBlock = meta.blocks[meta.root - 1]
  if (!rootBlock || rootBlock.at == null) return null
  const mapInfo = meta.structs.get(rootBlock.name)
  if (!mapInfo) return null

  const arrayOf = (fieldHash) => {
    const fieldOffset = mapInfo.entries.get(fieldHash)
    if (fieldOffset == null) return null
    const field = rootBlock.at + fieldOffset
    const count = body.readUInt16LE(field + 8)
    if (count === 0) return null
    const at = resolvePacked(meta, body.readUInt32LE(field))
    if (at == null) return null
    // The element structure is the one the array's block names.
    const block = meta.blocks[(body.readUInt32LE(field) & 0xFFF) - 1]
    const info = block && meta.structs.get(block.name)
    if (!info || !info.size) return null
    if (at + count * info.size > body.length) return null
    return { field, at, count, size: info.size, info }
  }
  const box = arrayOf(H.boxOccluders)
  const model = arrayOf(H.occludeModels)
  if (!box && !model) return null
  return { meta, box, model }
}

function f32(body, at) { return Math.round(body.readFloatLE(at) * 10000) / 10000 }

/** The occluders of one .ymap, in the vanilla database's own shapes. */
function readOccluders(file) {
  const rsc = openRsc7(file)
  if (!rsc) return null
  const found = locate(rsc.body)
  if (!found) return null
  const { body } = rsc
  const boxes = []
  if (found.box) {
    const e = found.box.info.entries
    const order = ['iCenterX', 'iCenterY', 'iCenterZ', 'iCosZ', 'iSinZ', 'iLength', 'iWidth', 'iHeight']
    for (let i = 0; i < found.box.count; i++) {
      const base = found.box.at + i * found.box.size
      boxes.push(order.map(n => body.readInt16LE(base + (e.get(H[n]) || 0))))
    }
  }
  const models = []
  if (found.model) {
    const e = found.model.info.entries
    for (let i = 0; i < found.model.count; i++) {
      const base = found.model.at + i * found.model.size
      const min = e.get(H.bmin), max = e.get(H.bmax)
      const dataSize = body.readUInt32LE(base + e.get(H.dataSize))
      const verts = resolvePacked(found.meta, body.readUInt32LE(base + e.get(H.verts)))
      const numVertsInBytes = body.readUInt16LE(base + e.get(H.numVertsInBytes))
      const numTris = body.readUInt16LE(base + e.get(H.numTris))
      const flags = body.readUInt32LE(base + e.get(H.flags))
      const ok = verts != null && verts + dataSize <= body.length
      models.push({
        min: [f32(body, base + min), f32(body, base + min + 4), f32(body, base + min + 8)],
        max: [f32(body, base + max), f32(body, base + max + 4), f32(body, base + max + 8)],
        dataSize, numVertsInBytes, numTris, flags,
        hex: ok ? body.subarray(verts, verts + dataSize).toString('hex') : '',
      })
    }
  }
  return { boxes, models }
}

/**
 * The same file with some occluders taken out: kept items move to the front of their array, the
 * array counts drop, the tail is zeroed. Everything else, header included, is the original.
 */
function patchOccluders(file, dropBoxes, dropModels) {
  const rsc = openRsc7(file)
  if (!rsc) return null
  const body = Buffer.from(rsc.body)
  const found = locate(body)
  if (!found) return null
  let removedBoxes = 0, removedModels = 0
  const compact = (arr, drop) => {
    if (!arr) return 0
    const kept = []
    for (let i = 0; i < arr.count; i++) {
      if (!drop.has(i)) kept.push(Buffer.from(body.subarray(arr.at + i * arr.size, arr.at + (i + 1) * arr.size)))
    }
    const removed = arr.count - kept.length
    if (removed === 0) return 0
    kept.forEach((chunk, i) => chunk.copy(body, arr.at + i * arr.size))
    body.fill(0, arr.at + kept.length * arr.size, arr.at + arr.count * arr.size)
    body.writeUInt16LE(kept.length, arr.field + 8)
    body.writeUInt16LE(kept.length, arr.field + 10)
    // An array emptied entirely points at nothing, the way a writer leaves an empty one.
    if (kept.length === 0) body.writeUInt32LE(0, arr.field)
    return removed
  }
  removedBoxes = compact(found.box, new Set(dropBoxes))
  removedModels = compact(found.model, new Set(dropModels))
  const packed = zlib.deflateRawSync(body, { level: 9 })
  return {
    data: Buffer.concat([rsc.header, packed]).toString('base64'),
    removedBoxes,
    removedModels,
    keptBoxes: (found.box ? found.box.count : 0) - removedBoxes,
    keptModels: (found.model ? found.model.count : 0) - removedModels,
  }
}

// ------------------------------------------------------------------ the scan

/** file key → { size, mtime, doc } */
const cache = new Map()
/** key → absolute path, from the last walk. */
let known = new Map()

function walk(dir, depth, out) {
  if (depth > MAX_DEPTH || out.length >= MAX_FILES) return
  let entries
  try { entries = fs.readdirSync(dir, { withFileTypes: true }) } catch (e) { return }
  for (const entry of entries) {
    if (out.length >= MAX_FILES) return
    const full = path.join(dir, entry.name)
    if (entry.isDirectory()) {
      if (!SKIP_DIRS.has(entry.name.toLowerCase()) && !entry.name.startsWith('.')) walk(full, depth + 1, out)
    } else if (entry.isFile() && entry.name.toLowerCase().endsWith('.ymap')) {
      out.push(full)
    }
  }
}

function startedResources() {
  const out = []
  const n = GetNumResources()
  for (let i = 0; i < n; i++) {
    const name = GetResourceByFindIndex(i)
    if (!name || name === RES || name === DATA_RES) continue
    if (GetResourceState(name) !== 'started') continue
    const dir = GetResourcePath(name)
    if (dir) out.push({ name, dir })
  }
  return out
}

/**
 * Every started resource's .ymap files that carry occluders: one row per file, the shape of the
 * vanilla index rows (name, file key, box, counts) plus the resource it came from.
 */
function scanAll() {
  const rows = []
  const next = new Map()
  let files = 0
  for (const res of startedResources()) {
    const list = []
    walk(res.dir, 0, list)
    for (const full of list) {
      files++
      let stat
      try { stat = fs.statSync(full) } catch (e) { continue }
      if (stat.size > MAX_BYTES || stat.size < 16) continue
      const rel = path.relative(res.dir, full).split(path.sep).join('/')
      const key = `res:${res.name}/${rel}`
      next.set(key, full)
      let hit = cache.get(key)
      if (!hit || hit.size !== stat.size || hit.mtime !== stat.mtimeMs) {
        let doc = null
        try { doc = readOccluders(fs.readFileSync(full)) } catch (e) { doc = null }
        hit = { size: stat.size, mtime: stat.mtimeMs, doc }
        cache.set(key, hit)
      }
      const doc = hit.doc
      if (!doc || (doc.boxes.length === 0 && doc.models.length === 0)) continue
      const name = path.basename(full).replace(/\.ymap$/i, '')
      const box = { min: [Infinity, Infinity, Infinity], max: [-Infinity, -Infinity, -Infinity] }
      const grow = (x, y, z) => {
        box.min[0] = Math.min(box.min[0], x); box.min[1] = Math.min(box.min[1], y); box.min[2] = Math.min(box.min[2], z)
        box.max[0] = Math.max(box.max[0], x); box.max[1] = Math.max(box.max[1], y); box.max[2] = Math.max(box.max[2], z)
      }
      for (const b of doc.boxes) {
        const r = Math.max(b[5], b[6]) / 4
        grow(b[0] / 4 - r, b[1] / 4 - r, b[2] / 4 - b[7] / 8)
        grow(b[0] / 4 + r, b[1] / 4 + r, b[2] / 4 + b[7] / 8)
      }
      for (const m of doc.models) { grow(m.min[0], m.min[1], m.min[2]); grow(m.max[0], m.max[1], m.max[2]) }
      rows.push({
        name, file: key, resource: res.name, path: rel,
        boxes: doc.boxes.length, models: doc.models.length,
        min: box.min, max: box.max, active: true,
      })
    }
  }
  for (const key of cache.keys()) if (!next.has(key)) cache.delete(key)
  known = next
  return { ymaps: rows, files, at: Date.now() }
}

exports('occlCustomIndex', () => {
  try { return scanAll() } catch (e) { return { ymaps: [], files: 0, error: String(e && e.message || e) } }
})

/** One file's occluders, as the vanilla database's per-ymap document. */
exports('occlCustomDoc', (key) => {
  const hit = cache.get(key)
  if (!hit || !hit.doc) return null
  const rel = key.replace(/^res:[^/]+\//, '')
  return {
    name: path.basename(rel).replace(/\.ymap$/i, ''),
    rpf: key.slice(4).split('/')[0],
    active: true,
    boxes: hit.doc.boxes,
    models: hit.doc.models,
  }
})

/** The file with the given items dropped, as base64 RSC7, plus what was dropped. */
exports('occlCustomPatch', (key, dropBoxes, dropModels) => {
  const full = known.get(key)
  if (!full) return null
  try {
    return patchOccluders(fs.readFileSync(full), Array.isArray(dropBoxes) ? dropBoxes : [], Array.isArray(dropModels) ? dropModels : [])
  } catch (e) {
    return null
  }
})

// For the checks in [development]/tools (FXServer has no `module` here).
if (typeof module !== 'undefined' && module.exports) module.exports = { joaat, readOccluders, patchOccluders, openRsc7, locate }
})()
