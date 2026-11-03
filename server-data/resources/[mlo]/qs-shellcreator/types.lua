---@class ServerFramework
---@field getIdentifier fun(self: ServerFramework, source: number): string
---@field playerIsAdmin fun(self: ServerFramework, source: number): boolean

---@class ClientFramework

---@class BuildingExportData
---@field gs number Grid size (gridSize)
---@field gsp number Grid spacing (gridSpacing)
---@field gc {x: number, y: number, z: number} Grid center coordinates (gridCenter)
---@field fl BuildingFloorData[] Array of floor data (floors)

---@class BuildingFloorData
---@field fl number Floor level (1 = ground floor) (floorLevel)
---@field c BuildingCellData[] Array of cell data (cells)

---@class BuildingCellData
---@field x number Grid X coordinate
---@field y number Grid Y coordinate
---@field hs? boolean Whether cell has stairs (hasStairs)
---@field hso? boolean Whether cell has stairs opening above (hasStairsOpening)
---@field sm? string Stairs model name (stairsModel)
---@field ft? string Floor texture model name (floorTexture)
---@field wt? string Wall texture suffix (wallTexture)
---@field rt? string Roof texture model name (roofTexture)
---@field o BuildingObjectData[] Foundation objects (walls, ground, stairs) (objects)
---@field r BuildingObjectData[] Roof objects (roofs)
---@field w BuildingWindowData[] Window objects (windows)
---@field d BuildingDoorData[] Door objects
---@field co BuildingObjectData[] Construction objects (constructionObjects)
---@field deco BuildingObjectData[] Decorate objects (decorateObjects)

---@class BuildingObjectData
---@field m number Model hash (model)
---@field p number[] Position as vector4 array [x, y, z, heading] (position)

---@class BuildingWindowData
---@field wm number Wall model hash (wallModel)
---@field wp number[] Wall position as vector4 array [x, y, z, heading] (wallPosition)
---@field win string Window model name (windowModel)
---@field rel number[] Relative position to wall as array [x, y, z] (relativePosition)
---@field h number Heading in degrees (heading)

---@class BuildingDoorData
---@field dm number Doorway model hash (doorwayModel)
---@field dp number[] Doorway position as vector4 array [x, y, z, heading] (doorwayPosition)
---@field door string Door model name (doorModel)
---@field rel number[] Relative position to doorway as array [x, y, z] (relativePosition)
---@field h number Heading in degrees (heading)
---@field ic? boolean Whether door is on construction object (isConstruction)

---@class ShellDatabaseRow
---@field id number Shell ID
---@field name string Shell name
---@field creator string Creator identifier
---@field data string JSON encoded building data
---@field created_at string Creation timestamp

---@class ShellListRow
---@field id number Shell ID
---@field name string Shell name
---@field creator string Creator identifier
---@field created_at string Creation timestamp
