if Config.Inventory ~= 'ak47_inventory' then
    return
end

function SetItemMetaData(src, slot, info)
    exports['ak47_inventory']:SetItemInfo(src, slot, info)
end
