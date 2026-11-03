# Custom Texture Guide

This guide explains how to add your own custom textures to the shell creator.

---

## Folder Structure

```
textures/
├── floors/          # Floor textures
│   ├── 1/
│   │   ├── diffuse.png
│   │   └── normal.png
│   ├── 2/
│   │   ├── diffuse.png
│   │   └── normal.png
│   └── 3/           # Your new texture folder
│       ├── diffuse.png
│       └── normal.png
│
└── walls/           # Wall textures
    ├── 1/
    │   ├── diffuse.png
    │   └── normal.png
    ├── 2/
    │   ├── diffuse.png
    │   └── normal.png
    └── 3/           # Your new texture folder
        ├── diffuse.png
        └── normal.png
```

---

## How to Add a New Texture

### Step 1: Create a New Folder

Create a new numbered folder inside `floors/` or `walls/` directory.

- For floor textures: `textures/floors/3/`
- For wall textures: `textures/walls/3/`

> **Note:** Use the next available number (e.g., if you have 1 and 2, create 3)

### Step 2: Add Your Texture Files

Each texture folder must contain **exactly 2 files**:

| File | Description |
|------|-------------|
| `diffuse.png` | The main color/texture image |
| `normal.png` | The normal map for lighting effects |

### Step 3: Image Requirements

- **Format:** PNG only
- **Size:** Recommended 512x512 or 1024x1024 pixels
- **Naming:** Must be exactly `diffuse.png` and `normal.png` (lowercase)

---

## What Are These Files?

### Diffuse Map (`diffuse.png`)
This is the main texture that shows the color and pattern of your surface (wood, tile, concrete, etc.).

### Normal Map (`normal.png`)
This adds depth and detail to your texture by simulating bumps and grooves without adding extra geometry.

> **Tip:** If you don't have a normal map, you can use a flat purple image (#8080FF) as a placeholder.

---

## Example

To add a wooden floor texture:

1. Create folder: `textures/floors/3/`
2. Add your files:
   - `textures/floors/3/diffuse.png` (your wood texture)
   - `textures/floors/3/normal.png` (your wood normal map)
3. Restart the resource

---

## Troubleshooting

| Problem | Solution |
|---------|----------|
| Texture not showing | Check if filenames are exactly `diffuse.png` and `normal.png` |
| Texture looks wrong | Ensure images are PNG format |
| Texture is blurry | Use higher resolution images (512x512 or 1024x1024) |

---

## Resources

Need normal maps? Try these free tools:
- [NormalMap Online](https://cpetry.github.io/NormalMap-Online/)
- [Materialize](http://boundingboxsoftware.com/materialize/)
