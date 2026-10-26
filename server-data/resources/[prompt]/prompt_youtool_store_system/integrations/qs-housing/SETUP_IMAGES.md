# Setting Up Images for qs-housing

By default, YouTool items appear in qs-housing without preview images. Follow this guide to enable images.

## Quick Setup (5 minutes)

### Step 1: Create Folder

Create this folder in your qs-housing resource:

```
qs-housing/web/images/youtool/
```

### Step 2: Copy Images

Copy all `.webp` files:

```
FROM: prompt_youtool_store_system/images/*.webp
TO:   qs-housing/web/images/youtool/
```

**Windows Command:**
```cmd
xcopy "prompt_youtool_store_system\images\*.webp" "qs-housing\web\images\youtool\" /Y
```

**Linux Command:**
```bash
cp prompt_youtool_store_system/images/*.webp qs-housing/web/images/youtool/
```

### Step 3: Enable Image Loading

Edit `integrations/qs-housing/client/config.lua`:

```lua
return {
    enabled = true,
    imagesEnabled = true,  -- Change to true
    imagePath = 'nui://qs-housing/web/images/youtool/',
}
```

### Step 4: Restart

```
ensure qs-housing
ensure prompt_youtool_store_system
```

## Done!

Images will now display in qs-housing's decorator.

---

## Alternative: Host Images Online

If you prefer external hosting:

1. Upload images to your web server or CDN
2. Update config:

```lua
return {
    imagesEnabled = true,
    imagePath = 'https://your-server.com/youtool-images/',
}
```

---

## Notes

- Currently ~80 preview images are included
- Items without images still work, just show blank preview
- Images are optional - core functionality works without them
