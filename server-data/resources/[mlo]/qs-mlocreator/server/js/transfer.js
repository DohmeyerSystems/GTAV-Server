/*
 * Moving a map to another server: the reading half.
 *
 * The Lua side (server/modules/transfer/main.lua) knows which resources make up a map and why. This
 * file does what Lua cannot: walk those folders, size and fingerprint every file, read the door
 * data the editor left behind, and plan the .zip (which files, under which names, and what changed
 * since the last package).
 *
 * It only reads. FXServer runs Node with the file-system permission model, so a write from here
 * fails ("Access to this API has been restricted"); the C# helper writes the zip (MloWriteZip) and
 * Lua writes the state file.
 *
 * Wrapped in a function: every server JS file of a resource shares one scope (database.js already
 * declares `fs`).
 */
;(() => {
  const fs = require('fs')
  const path = require('path')
  const crypto = require('crypto')

  // ── Small helpers ───────────────────────────────────────────────────────

  /** GTA's one-at-a-time hash, as GetHashKey: lower-cased first. */
  function joaat(text) {
    const s = String(text || '').toLowerCase()
    let h = 0
    for (let i = 0; i < s.length; i++) {
      h = (h + s.charCodeAt(i)) >>> 0
      h = (h + (h << 10)) >>> 0
      h = (h ^ (h >>> 6)) >>> 0
    }
    h = (h + (h << 3)) >>> 0
    h = (h ^ (h >>> 11)) >>> 0
    h = (h + (h << 15)) >>> 0
    return h | 0 // signed, the way scripts print and compare model hashes
  }

  function safeName(text) {
    return String(text || 'map').toLowerCase().replace(/[^a-z0-9_-]+/g, '_').replace(/^_+|_+$/g, '') || 'map'
  }

  function readJson(file) {
    try {
      return JSON.parse(fs.readFileSync(file, 'utf8'))
    } catch (e) {
      return null
    }
  }

  function resourceDir(name) {
    const p = GetResourcePath(name)
    if (!p || typeof p !== 'string' || p === '') return null
    try {
      return fs.statSync(p).isDirectory() ? p : null
    } catch (e) {
      return null
    }
  }

  /** Every file under a folder, relative with forward slashes. Staging folders a build left are skipped. */
  function walk(root) {
    const out = []
    const stack = ['']
    while (stack.length) {
      const rel = stack.pop()
      let entries
      try {
        entries = fs.readdirSync(path.join(root, rel), { withFileTypes: true })
      } catch (e) {
        continue
      }
      for (const ent of entries) {
        const childRel = rel ? `${rel}/${ent.name}` : ent.name
        if (ent.isDirectory()) {
          if (ent.name.endsWith('.building') || ent.name === '.git') continue
          stack.push(childRel)
        } else if (ent.isFile()) {
          out.push(childRel)
        }
      }
    }
    out.sort()
    return out
  }

  function sha1(file) {
    return crypto.createHash('sha1').update(fs.readFileSync(file)).digest('hex')
  }

  // ── State: what the last package held ──────────────────────────────────

  function statePath(dataRoot, key) {
    return path.join(dataRoot, 'transfer', `${safeName(key)}.state.json`)
  }

  /**
   * Fingerprints of every file in the given resources. A file whose size and mtime match the last
   * state keeps its old hash: rehashing a 40 MB texture dictionary on every look is what made the
   * first version of this feel slow.
   */
  function fingerprint(resources, previous) {
    const prevFiles = (previous && previous.files) || {}
    const out = {}
    const info = {}
    for (const name of resources) {
      const dir = resourceDir(name)
      const res = { name, exists: Boolean(dir), path: dir, files: [], bytes: 0, streams: [], cargens: false, manifest: '' }
      info[name] = res
      if (!dir) continue
      for (const rel of walk(dir)) {
        const abs = path.join(dir, rel)
        let st
        try {
          st = fs.statSync(abs)
        } catch (e) {
          continue
        }
        const key = `${name}/${rel}`
        const prev = prevFiles[key]
        const hash = prev && prev.size === st.size && prev.mtime === Math.floor(st.mtimeMs) ? prev.sha1 : sha1(abs)
        out[key] = { size: st.size, mtime: Math.floor(st.mtimeMs), sha1: hash }
        res.files.push({ rel, size: st.size })
        res.bytes += st.size
        if (rel.startsWith('stream/') && rel.indexOf('/', 7) === -1) res.streams.push(rel.slice(7))
        // Written for every YMAP map, as [] when it has no parked cars: only a list with spots counts.
        if (rel === 'cargens.json') {
          const list = readJson(abs)
          res.cargens = Array.isArray(list) && list.length > 0
        }
        if (rel === 'fxmanifest.lua') {
          try {
            res.manifest = fs.readFileSync(abs, 'utf8')
          } catch (e) {}
        }
      }
    }
    return { files: out, info }
  }

  function diff(now, previous) {
    const prev = (previous && previous.files) || {}
    const added = []
    const changed = []
    const removed = []
    for (const key of Object.keys(now)) {
      if (!prev[key]) added.push(key)
      else if (prev[key].sha1 !== now[key].sha1) changed.push(key)
    }
    for (const key of Object.keys(prev)) if (!now[key]) removed.push(key)
    return { added, changed, removed }
  }

  // ── Size report ─────────────────────────────────────────────────────────

  const MB = 1024 * 1024

  /**
   * What is likely to hurt on a live server. The numbers are the community's working limits, not
   * the engine's: a texture dictionary much past 16 MB is what players see as texture loss, and a
   * single drawable that large usually means textures were embedded in it.
   */
  function sizeReport(info) {
    const all = []
    let total = 0
    for (const res of Object.values(info)) {
      for (const f of res.files) {
        all.push({ resource: res.name, rel: f.rel, size: f.size })
        total += f.size
      }
    }
    all.sort((a, b) => b.size - a.size)
    const warnings = []
    for (const f of all) {
      const ext = path.extname(f.rel).toLowerCase()
      if (ext === '.ytd' && f.size > 16 * MB) warnings.push({ kind: 'ytd_big', ...f })
      else if (ext === '.ytd' && f.size > 8 * MB) warnings.push({ kind: 'ytd_large', ...f })
      else if ((ext === '.ydr' || ext === '.yft' || ext === '.ydd') && f.size > 16 * MB) warnings.push({ kind: 'model_big', ...f })
      else if (ext === '.ybn' && f.size > 8 * MB) warnings.push({ kind: 'bound_big', ...f })
    }
    return { total, count: all.length, biggest: all.slice(0, 8), warnings }
  }

  // ── Doors ───────────────────────────────────────────────────────────────

  /**
   * The doors of a map, for a door-lock script.
   *
   * Two sources, because neither has everything. The editor's pack (exports/editor/<slug>_pack.json)
   * has each placed leaf with its world position, heading and its partner for double doors; the
   * built resource's doors.json has every door the game registers but no heading, and folds two
   * placements of one model into one entry. Pack first, doors.json for what the pack lacks.
   */
  function doorsOf(dataRoot, mapResources, info) {
    const doors = []
    const editorDir = path.join(dataRoot, 'exports', 'editor')
    let packs = []
    try {
      packs = fs.readdirSync(editorDir).filter((f) => f.endsWith('_pack.json'))
    } catch (e) {}
    for (const resource of mapResources) {
      const fromJson = new Map()
      const res = info[resource]
      if (res && res.path) {
        const dj = readJson(path.join(res.path, 'doors.json'))
        for (const d of (dj && dj.doors) || []) {
          if (d && d.model && !fromJson.has(d.model)) fromJson.set(d.model, d)
        }
      }
      let found = false
      for (const file of packs) {
        const pack = readJson(path.join(editorDir, file))
        if (!pack || pack.resource !== resource || !Array.isArray(pack.doors)) continue
        found = true
        pack.doors.forEach((d, i) => {
          const j = fromJson.get(d.archetype)
          const pos = d.world || (j && j.pos) || null
          if (!pos) return
          doors.push({
            resource,
            model: d.archetype,
            hash: joaat(d.archetype),
            pos: { x: +pos.x, y: +pos.y, z: +pos.z },
            heading: typeof d.yaw === 'number' ? ((d.yaw % 360) + 360) % 360 : null,
            pairId: d.pairId || null,
            mechanism: d.mechanism || (j && j.mechanism) || 'hinged',
            locked: j ? j.state === 1 : true,
            index: i,
          })
        })
      }
      if (!found) {
        for (const d of fromJson.values()) {
          if (!d.pos) continue
          doors.push({
            resource,
            model: d.model,
            hash: joaat(d.model),
            pos: { x: +d.pos.x, y: +d.pos.y, z: +d.pos.z },
            heading: null,
            pairId: null,
            mechanism: d.mechanism || 'hinged',
            locked: d.state === 1,
            index: doors.length,
          })
        }
      }
    }
    return groupDoors(doors)
  }

  /** Leaves that share a pairId become one double door; the rest stay single. */
  function groupDoors(leaves) {
    const out = []
    const pairs = new Map()
    for (const leaf of leaves) {
      if (leaf.pairId) {
        const key = `${leaf.resource}|${leaf.pairId}`
        if (!pairs.has(key)) {
          const entry = { double: true, leaves: [], resource: leaf.resource }
          pairs.set(key, entry)
          out.push(entry)
        }
        pairs.get(key).leaves.push(leaf)
      } else {
        out.push({ double: false, leaves: [leaf], resource: leaf.resource })
      }
    }
    // A pair with one leaf left (the other deleted) is a single door.
    for (const d of out) if (d.double && d.leaves.length < 2) d.double = false
    out.forEach((d, i) => {
      d.id = `${safeName(d.resource.replace(/^qs_mlo_/, ''))}_door${String(i + 1).padStart(2, '0')}`
      const n = d.leaves.length
      d.center = {
        x: d.leaves.reduce((s, l) => s + l.pos.x, 0) / n,
        y: d.leaves.reduce((s, l) => s + l.pos.y, 0) / n,
        z: d.leaves.reduce((s, l) => s + l.pos.z, 0) / n,
      }
      d.headingKnown = d.leaves.every((l) => l.heading !== null)
    })
    return out
  }

  const f3 = (n) => (Math.round(Number(n) * 1000) / 1000).toFixed(3)
  const f1 = (n) => (Math.round(Number(n || 0) * 10) / 10).toFixed(1)
  const sqlText = (s) => String(s).replace(/\\/g, '\\\\').replace(/'/g, "''")

  /** ox_doorlock keeps its doors in its own table; this is the INSERT its editor would have made. */
  function oxDoorlock(doors) {
    if (!doors.length) return ''
    const lines = [
      '-- ox_doorlock: run this on the production database, then restart ox_doorlock.',
      '-- Every door starts locked with no job set; add groups/items in ox_doorlock\'s editor (/doorlock).',
      '',
    ]
    for (const d of doors) {
      const leaf = (l) => ({ model: l.hash, heading: Math.round(l.heading || 0), coords: { x: +f3(l.pos.x), y: +f3(l.pos.y), z: +f3(l.pos.z) } })
      const data = d.double
        ? { coords: { x: +f3(d.center.x), y: +f3(d.center.y), z: +f3(d.center.z) }, doors: d.leaves.slice(0, 2).map(leaf), state: 1, maxDistance: 2.5 }
        : { ...leaf(d.leaves[0]), state: 1, maxDistance: 2.0 }
      lines.push(`INSERT INTO \`ox_doorlock\` (\`name\`, \`data\`) VALUES ('${sqlText(d.id)}', '${sqlText(JSON.stringify(data))}');`)
    }
    return lines.join('\n') + '\n'
  }

  /** qb-doorlock: one file for its configs/ folder. */
  function qbDoorlock(doors) {
    if (!doors.length) return ''
    const lines = [
      '-- qb-doorlock: put this file in qb-doorlock/configs/ and restart qb-doorlock.',
      '-- Set authorizedJobs (or authorizedGangs / authorizedCitizenIDs) for each door.',
      '',
    ]
    for (const d of doors) {
      lines.push(`Config.DoorList['${d.id}'] = {`)
      if (d.double) {
        lines.push(`    doorType = 'double',`)
        lines.push(`    doors = {`)
        for (const l of d.leaves.slice(0, 2)) {
          lines.push(`        { objName = ${l.hash}, objYaw = ${f1(l.heading)}, objCoords = vec3(${f3(l.pos.x)}, ${f3(l.pos.y)}, ${f3(l.pos.z)}) }, -- ${l.model}`)
        }
        lines.push(`    },`)
      } else {
        const l = d.leaves[0]
        lines.push(`    doorType = 'door',`)
        lines.push(`    objName = ${l.hash}, -- ${l.model}`)
        lines.push(`    objYaw = ${f1(l.heading)},`)
        lines.push(`    objCoords = vec3(${f3(l.pos.x)}, ${f3(l.pos.y)}, ${f3(l.pos.z)}),`)
      }
      lines.push(`    locked = true,`)
      lines.push(`    distance = ${d.double ? '2.5' : '2.0'},`)
      lines.push(`    doorRate = 1.0,`)
      lines.push(`    fixText = false,`)
      lines.push(`    authorizedJobs = { ['police'] = 0 },`)
      lines.push(`}`)
      lines.push('')
    }
    return lines.join('\n')
  }

  /** esx_doorlock (and its forks that keep the classic Config.DoorList array). */
  function esxDoorlock(doors) {
    if (!doors.length) return ''
    const lines = [
      '-- esx_doorlock: paste these entries into Config.DoorList in esx_doorlock/config.lua.',
      '-- Set authorizedJobs for each door.',
      '',
    ]
    for (const d of doors) {
      lines.push(`-- ${d.id}`)
      lines.push('{')
      if (d.double) {
        lines.push('    doors = {')
        for (const l of d.leaves.slice(0, 2)) {
          lines.push(`        { objHash = ${l.hash}, objHeading = ${f1(l.heading)}, objCoords = vector3(${f3(l.pos.x)}, ${f3(l.pos.y)}, ${f3(l.pos.z)}) }, -- ${l.model}`)
        }
        lines.push('    },')
        lines.push(`    textCoords = vector3(${f3(d.center.x)}, ${f3(d.center.y)}, ${f3(d.center.z + 1.0)}),`)
        lines.push('    size = 2,')
      } else {
        const l = d.leaves[0]
        lines.push(`    objHash = ${l.hash}, -- ${l.model}`)
        lines.push(`    objHeading = ${f1(l.heading)},`)
        lines.push(`    objCoords = vector3(${f3(l.pos.x)}, ${f3(l.pos.y)}, ${f3(l.pos.z)}),`)
        lines.push(`    textCoords = vector3(${f3(l.pos.x)}, ${f3(l.pos.y)}, ${f3(l.pos.z + 1.0)}),`)
      }
      lines.push(`    authorizedJobs = { 'police' },`)
      lines.push('    locked = true,')
      lines.push(`    maxDistance = ${d.double ? '2.5' : '2.0'},`)
      lines.push('},')
      lines.push('')
    }
    return lines.join('\n')
  }

  /**
   * A door as qs-doorlock-creator keeps it in `qs_doorlocks.data` (see its server/modules/door.lua:
   * validateDoorData): one slot, or two with isMultiDoor; coords.w is the heading. Locked, for the
   * police job (requirements.jobs with minGrade 0); everything else is edited in its creator.
   */
  function qsDoorData(d) {
    const leaves = d.double ? d.leaves.slice(0, 2) : d.leaves.slice(0, 1)
    return {
      name: d.id,
      distance: d.double ? 2.5 : 2.0,
      isMultiDoor: leaves.length === 2,
      doors: leaves.map((l) => ({
        model: l.hash,
        coords: { x: +f3(l.pos.x), y: +f3(l.pos.y), z: +f3(l.pos.z), w: Math.round((l.heading || 0) * 10) / 10 },
      })),
      requirements: { jobs: [{ name: 'police', minGrade: 0 }] },
      hidden: false,
    }
  }

  /** qs-doorlock-creator: rows for its qs_doorlocks table; INSERT IGNORE skips a name it already has. */
  function qsDoorlock(doors) {
    if (!doors.length) return ''
    const lines = [
      '-- qs-doorlock-creator: run this on the production database, then restart qs-doorlock-creator.',
      '-- Every door starts locked for the police job; change jobs, items or passcodes in its creator.',
      '',
    ]
    for (const d of doors) {
      lines.push(`INSERT IGNORE INTO \`qs_doorlocks\` (\`name\`, \`state\`, \`data\`) VALUES ('${sqlText(d.id)}', 1, '${sqlText(JSON.stringify(qsDoorData(d)))}');`)
    }
    return lines.join('\n') + '\n'
  }

  function doorFiles(doors) {
    if (!doors.length) return {}
    return {
      'doorlock/qs-doorlock.sql': qsDoorlock(doors),
      'doorlock/ox_doorlock.sql': oxDoorlock(doors),
      'doorlock/qb-doorlock.lua': qbDoorlock(doors),
      'doorlock/esx_doorlock.lua': esxDoorlock(doors),
    }
  }

  // ── Exports ─────────────────────────────────────────────────────────────

  /**
   * Look at a map's resources without writing anything.
   * spec: { key, dataRoot, resources: string[], mapResources: string[] }
   */
  exports('TransferScan', (spec) => {
    try {
      const previous = readJson(statePath(spec.dataRoot, spec.key))
      const { files, info } = fingerprint(spec.resources || [], previous)
      const changes = previous ? diff(files, previous) : null
      const doors = doorsOf(spec.dataRoot, spec.mapResources || [], info)
      const resources = {}
      for (const [name, res] of Object.entries(info)) {
        resources[name] = {
          exists: res.exists,
          path: res.path,
          bytes: res.bytes,
          count: res.files.length,
          streams: res.streams,
          cargens: res.cargens,
          thisIsAMap: /^\s*this_is_a_map/m.test(res.manifest),
          hasScripts: /client_script|server_script/.test(res.manifest),
        }
      }
      return {
        ok: true,
        resources,
        sizes: sizeReport(info),
        doors,
        doorFiles: doorFiles(doors),
        qsDoors: doors.map(qsDoorData),
        changes: changes && { added: changes.added.length, changed: changes.changed.length, removed: changes.removed.length, list: [...changes.added, ...changes.changed].slice(0, 40), removedList: changes.removed.slice(0, 40) },
        lastPackage: previous ? { at: previous.at, file: previous.file, mode: previous.mode, resources: previous.resources || null } : null,
      }
    } catch (e) {
      return { ok: false, error: 'failed', detail: String((e && e.stack) || (e && e.message) || e) }
    }
  })

  /**
   * Plan the package: what goes in it and the state to remember once it is written.
   * spec: { key, dataRoot, resources, mapResources, mode: 'full' | 'changes', extras: { [path]: text } }
   * The caller writes the zip from `zip` (MloWriteZip) and then `stateText` to `statePath`.
   */
  exports('TransferPlan', (spec) => {
    try {
      const statefile = statePath(spec.dataRoot, spec.key)
      const previous = readJson(statefile)
      const { files, info } = fingerprint(spec.resources || [], previous)
      const changes = previous ? diff(files, previous) : null
      const onlyChanges = spec.mode === 'changes' && changes
      const pick = onlyChanges ? new Set([...changes.added, ...changes.changed]) : null

      // Resources the live server already has (the shared texture pack and loader): fingerprinted
      // like the rest, so the next "changes" package does not count them as new, but left out of
      // the zip.
      const skip = new Set(spec.skip || [])
      const zipFiles = []
      for (const res of Object.values(info)) {
        if (!res.path || skip.has(res.name)) continue
        for (const f of res.files) {
          const key = `${res.name}/${f.rel}`
          if (pick && !pick.has(key)) continue
          zipFiles.push({ src: path.join(res.path, f.rel), name: `resources/${key}` })
        }
      }
      const doors = doorsOf(spec.dataRoot, spec.mapResources || [], info)
      const extras = { ...(spec.extras || {}), ...doorFiles(doors) }
      if (onlyChanges && changes.removed.length) {
        extras['REMOVED_FILES.txt'] =
          'Delete these files on the production server: the map no longer has them.\n\n' +
          changes.removed.map((k) => `resources/${k}`).join('\n') +
          '\n'
      }
      if (onlyChanges && zipFiles.length === 0 && !changes.removed.length) {
        return { ok: false, error: 'nothing_changed' }
      }
      const texts = Object.entries(extras)
        .filter(([, text]) => typeof text === 'string' && text !== '')
        .map(([name, text]) => ({ name, text }))

      const stamp = new Date().toISOString().replace(/[-:]/g, '').replace('T', '_').slice(0, 15)
      const zipPath = path.join(spec.dataRoot, 'transfer', `${safeName(spec.key)}_${stamp}${onlyChanges ? '_changes' : ''}.zip`)
      return {
        ok: true,
        zipPath,
        zip: JSON.stringify({ files: zipFiles, texts }),
        statePath: statefile,
        stateText: JSON.stringify({ at: Math.floor(Date.now() / 1000), file: zipPath, mode: onlyChanges ? 'changes' : 'full', resources: spec.resources || [], files }),
        mode: onlyChanges ? 'changes' : 'full',
        removed: onlyChanges ? changes.removed.length : 0,
      }
    } catch (e) {
      return { ok: false, error: 'failed', detail: String((e && e.stack) || (e && e.message) || e) }
    }
  })

})()
