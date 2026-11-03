# qs-mlocreator exports

Other resources (housing, doors, job scripts) can read what the studio has built. Every export
answers from memory, never from the database, so it is safe to call from anywhere and as often as
you like.

The server keeps an index of the projects and refreshes it in the background: the project list
every 30 seconds, a project's heavy data (an interior's rooms and portals, a building's doors)
when it was never read, right after its map is built, and every 10 minutes otherwise. A project
saved a second ago may not be in the answer yet; a project built a second ago is, within about two
seconds of the build ending.

All positions are world coordinates `{ x, y, z }`. Headings are GTA degrees (0 = north, counter-
clockwise). Every table returned is a copy: changing it changes nothing in qs-mlocreator.

---

## Server exports

```lua
local qs = exports['qs-mlocreator']
```

### `GetProjects(kind?)`

Every project of a kind, newest first, or of every kind when `kind` is nil.
`kind` is `'creator'` (MLO Creator interiors), `'architect'` (Architect buildings), `'ymap'` (YMAP
Creator prop maps) or `'editor'` (MLO Editor dressings).

```lua
{
  kind = 'creator', id = 'mlo_ab12cd34', name = 'Burger Shot',
  updatedAt = 1760600000, createdAt = 1760500000,
  location = { x = ..., y = ..., z = ... },        -- where the project is, when known
  slug = 'burger_shot',                            -- the map name the build uses
  resource = 'qs_mlo_burger_shot',                 -- the map resource
  state = 'started',                               -- GetResourceState of that resource
  built = true,                                    -- the resource exists on disk
  loaded = true,                                   -- and is running
}
```

`slug`, `resource`, `state`, `built` and `loaded` are nil/false for the editor, which writes into
the creator's map.

### `GetBuiltMaps(kind?)`

The same rows, only for projects whose map resource exists (built at least once).

### `GetInterior(key)` / `GetInteriors()`

One MLO Creator interior (or all of them, newest first). `key` is the project id, its name
(case-insensitive), its map slug or its resource name.

```lua
{
  id, name, slug, resource, state, built, loaded,
  archetype = 'burger_shot_milo',           -- the MLO archetype (GetInteriorLocationAndNamehash)
  position = { x, y, z },                   -- where the interior instance stands
  bounds = { min = {x,y,z}, max = {x,y,z} },
  rooms = {
    { index = 1, id = 3, name = 'kitchen', timecycle = 'int_...', floorId = 0,
      min = {x,y,z}, max = {x,y,z} },        -- the room's box from its geometry
  },
  portals = {
    { id, kind = 'door'|'window'|'portal', roomFrom = 'limbo', roomTo = 'kitchen',
      exterior = true,                       -- one side is outside (limbo)
      center = {x,y,z}, floorZ, width, height,
      heading,                               -- the way through, from roomFrom to roomTo
      corners = { {x,y,z}, {x,y,z}, {x,y,z}, {x,y,z} } },
  },
  entrance = <portal>,                       -- the lowest exterior doorway (not a window), or nil
  entrances = { <portal>, ... },             -- every exterior doorway, lowest first
  architect = 'arc_...',                     -- the Architect building it was made for, if any
  updatedAt,
}
```

### `GetBuilding(key)` / `GetBuildings()`

One Architect building (or all of them). `key` is the project id, its name, its slug or resource.

```lua
{
  id, name, slug, resource, state, built, loaded,
  position = { x, y, z },                   -- the lot's anchor (ground floor level)
  heading,                                   -- the lot's heading
  district, street,
  doors = {
    { id, kind = 'door'|'garage'|'arch'|'shopfront', block, level,
      ground = true,                         -- on the lowest level
      entrance = true,                       -- marked as the entrance in the Architect
      position = { x, y, z },                -- centre of the threshold, on the floor
      width, height,
      heading,                               -- facing out of the building
      interior = 'mlo_...' },                -- the creator interior behind it, if one was made
  },
  entrance = <door>,                         -- the marked entrance, else the first ground-floor door
  interiors = { 'mlo_...', ... },
  updatedAt,
}
```

### `GetRecentBuilds(limit?)`

The last builds this server ran, newest first (up to 25):

```lua
{ project = 'burger_shot', resource = 'qs_mlo_burger_shot', action = 'apply'|'unload',
  ok = true, error = nil, by = 'PlayerName', at = 1760600000 }
```

### `IsBuildRunning()`

`true` while a build is running. A build parks every player at a holdout point for a few seconds
while the map resource is swapped; hold teleports and spawns until it is false.

### Server events

```lua
-- After every build, with the GetRecentBuilds row.
AddEventHandler('qs-mlocreator:server:buildFinished', function(entry) end)

-- After every refresh of the index.
AddEventHandler('qs-mlocreator:server:indexUpdated', function() end)
```

---

## Client exports

The server sends each client a small index of the built interiors and buildings when it connects
and after every refresh. Nothing below waits on the network.

### `GetInteriors()` / `GetBuildings()`

Built interiors (`id, name, slug, resource, archetype, position, bounds, entrance, loaded, rooms`)
and built buildings (`id, name, slug, resource, position, heading, entrance, doors, loaded`), in
the shapes above.

### `GetCurrentInterior(entity?)`

The qs-mlocreator interior the player (or `entity`) is inside, or nil:

```lua
local here = exports['qs-mlocreator']:GetCurrentInterior()
if here then
  print(here.interior.name, here.room, here.interiorId)
end
```

`room` is the room's name, matched through `GetRoomKeyFromEntity`.

### `GetNearestEntrance(coords?, maxDistance?)`

The nearest entrance of a built interior or building to `coords` (default: the player), within
`maxDistance` metres when given:

```lua
local e = exports['qs-mlocreator']:GetNearestEntrance(nil, 50.0)
-- { kind = 'interior'|'building', id, name, entrance = <portal or door>, distance }
```

### Client event

```lua
AddEventHandler('qs-mlocreator:client:indexUpdated', function() end)
```

---

## Example: a door marker at every building entrance

```lua
CreateThread(function()
  while true do
    local e = exports['qs-mlocreator']:GetNearestEntrance(nil, 20.0)
    if e then
      local p = e.entrance.position or e.entrance.center
      DrawMarker(1, p.x, p.y, p.z - 1.0, 0, 0, 0, 0, 0, 0, 1.0, 1.0, 0.5, 59, 130, 246, 120, false, false, 2, false, nil, nil, false)
      Wait(0)
    else
      Wait(1000)
    end
  end
end)
```
