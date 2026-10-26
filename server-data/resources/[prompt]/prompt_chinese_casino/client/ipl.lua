CreateThread(function()
    InteriorID = GetInteriorAtCoords(320.5892, 264.133545, 85.25568)
    RemoveIpl("hei_hw1_02_interior_v_cinema_milo_")

    DisableInterior(InteriorID, true)
    RefreshInterior(InteriorID)
end)
