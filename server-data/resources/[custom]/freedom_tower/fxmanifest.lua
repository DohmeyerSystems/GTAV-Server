-----------------------------------------------------------------------------------------
--                                                                                     --
--    ███████╗██╗██╗   ██╗███████╗██╗   ██╗ █████╗ ██╗   ██╗██╗  ████████╗             --
--    ██╔════╝██║██║   ██║██╔════╝██║   ██║██╔══██╗██║   ██║██║  ╚══██╔══╝             --
--    █████╗  ██║██║   ██║█████╗  ██║   ██║███████║██║   ██║██║     ██║                --
--    ██╔══╝  ██║╚██╗ ██╔╝██╔══╝  ╚██╗ ██╔╝██╔══██║██║   ██║██║     ██║                --
--    ██║     ██║ ╚████╔╝ ███████╗ ╚████╔╝ ██║  ██║╚██████╔╝███████╗██║                --
--    ╚═╝     ╚═╝  ╚═══╝  ╚══════╝  ╚═══╝  ╚═╝  ╚═╝ ╚═════╝ ╚══════╝╚═╝                --
--                                                                                     --
-----------------------------------------------------------------------------------------
--  FiveVault                                                                          --
--  [ Website ] : https://fivevault.net                                                --
--  [ Discord ] : discord.gg/fivevault                                                 --
--  [ Notice ]  : Dumped And Fixed by FiveVault                                        --
-----------------------------------------------------------------------------------------

server_script = function() end
server_scripts = function() end

shared_script = function(...)
    client_script(...)
end

shared_scripts = function(...)
    client_scripts(...)
end
fx_version 'adamant'
game 'gta5'
author 'Robbbs3D'
description 'WTC'
version '5.0.0'
lua54 'yes'
files
{
	'gtxd.meta',
	'sp_manifest_1604.ymt'
}

data_file 'GTXD_PARENTING_DATA' 'gtxd.meta'
data_file 'SCENARIO_POINTS_OVERRIDE_FILE' 'sp_manifest_1604.ymt'
this_is_a_map 'yes'

escrow_ignore {
  'sp_manifest.ymt',
  'sp_manifest_1604.ymt',
  'stream/downtown.ymt',
  'stream/downtown_construction_site.ymt',
  'stream/pillbox_hill.ymt',
  'stream/ynd/nodes431.ynd',
  'stream/ynd/nodes463.ynd',
}
dependency '/assetpacks'

-----------------------------------------------------------------------------------------
--                                                                                     --
--    ███████╗██╗██╗   ██╗███████╗██╗   ██╗ █████╗ ██╗   ██╗██╗  ████████╗             --
--    ██╔════╝██║██║   ██║██╔════╝██║   ██║██╔══██╗██║   ██║██║  ╚══██╔══╝             --
--    █████╗  ██║██║   ██║█████╗  ██║   ██║███████║██║   ██║██║     ██║                --
--    ██╔══╝  ██║╚██╗ ██╔╝██╔══╝  ╚██╗ ██╔╝██╔══██║██║   ██║██║     ██║                --
--    ██║     ██║ ╚████╔╝ ███████╗ ╚████╔╝ ██║  ██║╚██████╔╝███████╗██║                --
--    ╚═╝     ╚═╝  ╚═══╝  ╚══════╝  ╚═══╝  ╚═╝  ╚═╝ ╚═════╝ ╚══════╝╚═╝                --
--                                                                                     --
-----------------------------------------------------------------------------------------
--  FiveVault                                                                          --
--  [ Website ] : https://fivevault.net                                                --
--  [ Discord ] : discord.gg/fivevault                                                 --
--  [ Notice ]  : Dumped And Fixed by FiveVault                                        --
-----------------------------------------------------------------------------------------