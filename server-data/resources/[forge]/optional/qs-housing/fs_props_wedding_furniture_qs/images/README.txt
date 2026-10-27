This folder is where Quasar Housing reads the furniture preview images from.

Copy the PNG files from the pack's fivem/assets folder into this folder. The
generated client.lua already points at:

    nui://fs_props_wedding_furniture_qs/images/<model name>.png

The images are not duplicated into this resource by default so the pack does not
carry the same 1080x1080 PNGs twice.
