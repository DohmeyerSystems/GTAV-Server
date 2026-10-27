==================================================
Forge Studios - LS Park IPL Switcher 1.4
==================================================

Install this helper once as fs_ls_park_ipl_switcher and start it after fs_ls_park.
The park and Harmony Wedding READMEs document installation, commands and ACE grants.

Harmony Wedding integration:
    While fs_harmony_wedding is started, niirl_hw_close is unloaded.
    Stopping Harmony restores the closed exterior automatically.

Updating a customized configuration:
    Keep your existing config.lua settings and merge this entry into FixedIpls,
    replacing the unconditional niirl_hw_close entry:

    { name = 'niirl_hw_close', unlessResource = 'fs_harmony_wedding' },

    Update client.lua, server.lua and fxmanifest.lua from version 1.4 too.
    Keep the resource names unchanged and install only one copy of the helper.
    Summer and winter are park choices; Halloween requires its separate addon.

Support: https://discord.plebmasters.de/
