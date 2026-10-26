# YouTool Store - PS-Housing Integration

This integration allows YouTool Furniture Store to deliver purchased items to ps-housing properties.

## How It Works

```
YouTool Store (tablet) → Purchase → Database → ps-housing Furniture Menu → Place
```

1. Player opens YouTool Store at the furniture shop
2. Browses catalog, adds items to cart, completes purchase
3. Items are added to their property's furniture storage (database)
4. Player goes to their property, opens **Radial Menu → Furniture Menu**
5. Purchased items appear ready to place
6. Player places items using ps-housing's decorator

**Note:** Items are ONLY sold through YouTool Store, not through ps-housing's built-in furniture shop.

## Installation

### Step 1: Add External API to ps-housing

**IMPORTANT:** This integration requires a small addition to ps-housing.

Add the following code at the **end** of `ps-housing/server/sv_property.lua`:

```lua
-- ═══════════════════════════════════════════════════════════════════════════
-- EXTERNAL FURNITURE API (for YouTool and other external furniture systems)
-- ═══════════════════════════════════════════════════════════════════════════

local function AddExternalFurniture(propertyId, furnitureData)
    local property = Property.Get(tostring(propertyId))
    if not property then
        return false, "Property not found"
    end
    
    local id = tostring(math.random(100000, 999999) .. propertyId)
    
    local newItem = {
        id = id,
        object = furnitureData.object or furnitureData.model,
        label = furnitureData.label or furnitureData.name or furnitureData.object,
        price = furnitureData.price or 0,
        position = furnitureData.position or {x = 0, y = 0, z = 0},
        rotation = furnitureData.rotation or {x = 0, y = 0, z = 0},
        type = furnitureData.type or nil
    }
    
    local currentFurnitures = property.propertyData.furnitures or {}
    table.insert(currentFurnitures, newItem)
    property:UpdateFurnitures(currentFurnitures)
    
    return true, nil
end

exports('AddExternalFurniture', AddExternalFurniture)

local function AddExternalFurnitures(propertyId, items)
    local property = Property.Get(tostring(propertyId))
    if not property then
        return false, 0, "Property not found"
    end
    
    local currentFurnitures = property.propertyData.furnitures or {}
    local addedCount = 0
    
    for _, furnitureData in ipairs(items) do
        local id = tostring(math.random(100000, 999999) .. propertyId .. addedCount)
        
        local newItem = {
            id = id,
            object = furnitureData.object or furnitureData.model,
            label = furnitureData.label or furnitureData.name or furnitureData.object,
            price = furnitureData.price or 0,
            position = furnitureData.position or {x = 0, y = 0, z = 0},
            rotation = furnitureData.rotation or {x = 0, y = 0, z = 0},
            type = furnitureData.type or nil
        }
        
        table.insert(currentFurnitures, newItem)
        addedCount = addedCount + 1
    end
    
    property:UpdateFurnitures(currentFurnitures)
    
    return true, addedCount, nil
end

exports('AddExternalFurnitures', AddExternalFurnitures)

print('[ps-housing] External furniture API loaded')
```

**Why?** ps-housing caches furniture in memory. Direct database inserts don't update the cache, causing items to disappear. These exports update both cache AND database properly.

### Step 2: Ensure Required Resources

Make sure these resources are running:
- `ps-housing` (with the API addition above)
- `ox_lib`
- `oxmysql`

## Configuration

Edit `integrations/ps-housing/client/config.lua`:

```lua
return {
    enabled = true,   -- Enable/disable integration
    debug = false,    -- Show debug messages in F8 console
}
```

## Testing

1. Restart server
2. Check console for: `[YouTool PS-Housing] Integration active`
3. Buy furniture from YouTool Store
4. Go to your property
5. Open Radial Menu → Furniture Menu
6. Purchased items should appear for placement

## Troubleshooting

### Items not appearing after purchase

1. Check server console for errors
2. Verify you own the property you selected during checkout
3. Exit and re-enter the property to refresh

### Purchase fails

1. Check you have enough money
2. Verify you own at least one property
3. Check server console for adapter errors

## Technical Details

### Database

Purchased items are stored in `properties` table, `furnitures` JSON column:

```json
{
    "id": "123456_1",
    "object": "prop_bar_caddy",
    "label": "Bar Caddy",
    "price": 220,
    "position": {"x": 0, "y": 0, "z": 0},
    "rotation": {"x": 0, "y": 0, "z": 0}
}
```

### Files

```
integrations/ps-housing/
├── README.md              # This file
├── client/
│   ├── config.lua         # Settings
│   └── sync.lua           # Minimal client script
└── server/
    └── adapter.lua        # Database operations
```

The server adapter (`adapter.lua`) handles:
- Verifying property ownership
- Adding furniture to database
- Triggering cache refresh so items appear immediately
