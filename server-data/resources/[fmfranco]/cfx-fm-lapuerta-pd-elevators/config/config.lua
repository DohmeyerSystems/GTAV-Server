-- //////////////////////////////////////////////////
-- /////////////// Done By Project X ////////////////
-- ///////////////// Our Discord ////////////////////
-- //////// https://discord.gg/bJNxYDAm5u ///////////
-- //////////////////////////////////////////////////

Config = Config or {}
Loc = {}

Config = {
    debug = false,

    Interaction = "ox_target", -- ox_target, qb-target, drawtext

    -- Drawtext
    Button = "[E] - ", -- For translation only
    DrawtextButton = 38, -- [E] by default
    Drawtext = "OX", -- OLDQB for old qb-drawtext, QB for new qbcore drawtext, OX for ox_lib
    DrawTextZoneSize = vec3(3, 3, 2), -- Size of the drawtext zone
    DrawTextRotation = 90.0, -- Rotation of the drawtext zone

    Labels = {
        ["GoUp"] = "Use the elevator",
        ["GoDown"] = "Use the elevator",
    },

    Distance = 1.0, -- Distance to interact with the object
    Radius = 1.0, -- Radius of the target
}