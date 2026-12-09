--;; ===================================
--;; CO-OP: what searching a container gives (server)
--;; Every item is rolled on its own: medical items for the organism, everyday things, or the weapons, ammo and armor
--;; from MODE.LootTable (sv_coop.lua). The first two lists are in lua/homigrad/sv_npcstuff.lua.
--;; ===================================
local MEDICAL, EVERYDAY = 45, 20 -- percent, the rest is gear

function MODE:GetLootTable()
    local roll = math.Rand(0, 100)
    if roll < MEDICAL then return hg.MedicalLoot end
    if roll < MEDICAL + EVERYDAY then return hg.EverydayLoot end

    local mapData = self.Maps[zb.CoopCampaign.MapName()] or {PlayerEqipment = "rebel"}
    return (mapData.PlayerEqipment == "rebel" and self.LootTable[2] or self.LootTable[1])[2]
end
