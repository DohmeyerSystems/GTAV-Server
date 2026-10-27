Config = {}

Config.Debug = false
Config.CheckInterval = 2500

Config.Commands = {
    entityset = 'cab_entityset',
    ipl = false,
    reapply = 'cab_entityset_reapply'
}

Config.EntitySetGroups = {
    {
        name = 'fs_downtown_cab',
        label = 'Downtown Cab Co.',
        interiorCoords = vector3(902.26, -170.54, 74.08),
        activationDistance = 175.0,
        defaultChoice = 'full',
        entitySets = {
            'fs_cab_full_col',
            'fs_cab_no_chair_col'
        },
        choices = {
            full = 'fs_cab_full_col',
            no_chair = 'fs_cab_no_chair_col'
        }
    }
}

Config.IplGroups = {}
