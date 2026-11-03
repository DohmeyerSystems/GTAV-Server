function CreateQuests(source)
    if GetResourceState('qs-inventory') ~= 'started' then
        Debug('qs-inventory not started, skipping weed quest creation.')
        return 
    end

    local quest1 = exports['qs-inventory']:createQuest(source, {
        name = 'plant_weed_home',
        title = 'Grüne Anfänge',
        description = 'Pflanze deine erste Graspflanze in deinem Haus.',
        reward = 200,
        requiredLevel = 1
    })

    local quest2 = exports['qs-inventory']:createQuest(source, {
        name = 'feed_weed_home',
        title = 'Pflanzenpfleger',
        description = 'Gib einer Graspflanze in deinem Haus Nährstoffe.',
        reward = 150,
        requiredLevel = 1
    })

    local quest3 = exports['qs-inventory']:createQuest(source, {
        name = 'harvest_weed_home',
        title = 'Erste Ernte',
        description = 'Ernte deine erste Ladung selbst angebautes Gras.',
        reward = 300,
        requiredLevel = 2
    })

    local quest4 = exports['qs-inventory']:createQuest(source, {
        name = 'remove_dead_plant',
        title = 'Sauberer Züchter',
        description = 'Entferne eine abgestorbene Graspflanze aus deinem Haus.',
        reward = 150,
        requiredLevel = 1
    })

    local quest5 = exports['qs-inventory']:createQuest(source, {
        name = 'move_weed_plant',
        title = 'Natur umgestalten',
        description = 'Versetze eine Graspflanze an eine neue Stelle in deinem Haus.',
        reward = 150,
        requiredLevel = 1
    })

    Debug('Weed quests assigned to player:', source, {
        plant_weed_home = quest1,
        feed_weed_home = quest2,
        harvest_weed_home = quest3,
        remove_dead_plant = quest4,
        move_weed_plant = quest5
    })
end
