
MODE.name = "coop"
MODE.PrintName = "CO-OP"
MODE.randomSpawns = false

MODE.ROUND_TIME = 9000
hg.NextMap = ""


local coop_rts = CreateConVar("zb_coop_rts", "1", FCVAR_PROTECTED, "Toggle NPC rebel possess in Half-Life 2 CO-OP mode", 0, 1)
local coop_rts_cmb = CreateConVar("zb_coop_rts_cmb", "0", FCVAR_PROTECTED, "Let dead players take over Combine in Half-Life 2 CO-OP. Off unless an admin turns it on with !combinepossess", 0, 1)
local coop_rts_zmb = CreateConVar("zb_coop_rts_zmb", "0", FCVAR_PROTECTED, "Toggle NPC zombie possess in Half-Life 2 CO-OP mode if zb_coop_rts is enabled", 0, 1) --!! WIP

MODE.LootSpawn = false


-- Containers can be searched from chapter 3 on. Map models come in mixed case, so compare in lower case.
local itemCrates = {
    ["models/items/item_item_crate.mdl"] = true,
    ["models/items/item_item_crate_dynamic.mdl"] = true,
}

MODE.Lootables = setmetatable({}, {__index = function(_, model)
    if not isstring(model) or zb.CoopCampaign.IsLootingOff() then return nil end
    model = string.lower(model)
    return ((hg.loot_boxes and hg.loot_boxes[model]) or itemCrates[model]) and true or nil
end})

local function LootingOff()
    return zb.CoopCampaign.IsLootingOff() and zb.CoopCampaign.IsActive()
end

hook.Add("ZB_CanLootInventory", "Coop_NoLootEarly", function(ply, ent)
    if not IsValid(ent) or ent == ply or not LootingOff() then return end
    if not ply.keypressed and (ent:IsPlayer() or ent:IsRagdoll() or ent:GetNetVar("Inventory") or hg.loot_boxes[string.lower(ent:GetModel() or "")]) then
        ply:ChatPrint("Looting is disabled until chapter 3.")
    end
    return ply, ent, false
end)

hook.Add("ZB_CanTakeItem", "Coop_NoLootEarly", function(ply, ent)
    if ent ~= ply and LootingOff() then return false end
end)

local friendlytable = {
    {"Rebel", "Refugee", "Gordon"},
    {"Metrocop", "Combine"},
    {"headcrabzombie"},
}

hg.FriendlyClasses = {}

for i, tbl in ipairs(friendlytable) do
    for j, class in ipairs(tbl) do
        hg.FriendlyClasses[class] = {}
        for k, class2 in ipairs(tbl) do
            hg.FriendlyClasses[class][class2] = true
        end
    end
end

function MODE.GuiltCheck(Attacker, Victim, add, harm, amt)
    if !hg.FriendlyClasses[Attacker.PlayerClassName] or !hg.FriendlyClasses[Attacker.PlayerClassName][Victim.PlayerClassName] then return 0, false end
	
    return 1.5, true
end

-- MODE:GetLootTable is in sv_coop_supplies.lua. This is the weapons, ammo and armor part of it.
MODE.LootTable = {
	[1] = {1, {
		{4,"ent_ammo_9x19mmparabellum"},
		{3,"ent_ammo_4.6x30mm"},
		{3,"weapon_bigconsumable"},
		{3,"weapon_painkillers"},
		{3,"weapon_antidepressants"},
		{3,"weapon_bigbandage_sh"},
		
        {2,"weapon_medkit_sh"},
		{2,"weapon_bloodbag"},
		
        {1,"weapon_mini14"},
        {1,"ent_ammo_5.56x45mm"},
        {1,"weapon_m16a2"},
    }},
	
	[2] = {1, {
		{9,"ent_ammo_pulse"},
		{9,"ent_ammo_9x19mmparabellum"},
		{9,"ent_ammo_4.6x30mm"},
		{9,"ent_ammo_12/70gauge"},
		{9,"ent_ammo_12/70slug"},
		{9,"ent_ammo_.357magnum"},
        {5,"ent_ammo_12.7x108mm"},
        {7,"ent_ammo_7.62x39mm"},
        {7,"ent_ammo_5.45x39mm"},
        {6,"ent_ammo_rpg-7projectile"},
        
        {8,"weapon_bigconsumable"},
		{7,"weapon_painkillers"},
		{7,"weapon_antidepressants"},
		{6,"weapon_bigbandage_sh"},
        {5,"weapon_morphine"},
        {5,"weapon_naloxone"},
        {4,"weapon_mannitol"},
        
        {9,"weapon_hk_usp"},
        {8,"weapon_revolver357"},
		{6,"weapon_spas12"},
		{5,"weapon_mp7"},
		{5,"weapon_osipr"},
        {2,"weapon_ash12"},
        {4,"weapon_akm"},
        {3,"weapon_rpk"},
        {1,"weapon_ptrd"},
        {6,"ent_ammo_14.5x114mmb32"},
        {2,"weapon_hg_rpg"},
        {6,"ent_ammo_rpg-7projectile"},
        
        


		{6,"ent_armor_vest3"},
		{5,"ent_armor_helmet1"},
		{5,"ent_armor_vest4"},

		{5,"weapon_hg_molotov_tpik"},
		{5,"weapon_hg_pipebomb_tpik"},
		{5,"weapon_hg_hl2nade_tpik"},
		{5,"weapon_hg_slam"},
	}},
}

local RemoveGordonWeapons = {
    ["weapon_hg_crowbar"] = true,
	["weapon_pocketknife"] = true,
	["weapon_hk_usp"] = true,
	["weapon_revolver357"] = true,
	["weapon_spas12"] = true,
	["weapon_hg_crossbow"] = true,
	["weapon_osipr"] = true,
	["weapon_mp7"] = true,
	["weapon_hg_slam"] = true,
	["weapon_hg_rpg"] = true,
    ["weapon_hg_hl2nade_tpik"] = true,
    ["weapon_bugbait"] = true,
    ["weapon_physcannon"] = true,
    ["item_suit"] = true
}

hook.Add("EntityTakeDamage","dontfuckingdamagethem",function(ent,dmginfo)
    if CurrentRound().name == "coop" then
        local att = dmginfo:GetAttacker()
        if IsValid(ent) and IsValid(att) and att:IsPlayer() and ent:IsNPC() and ((ent:Disposition(att) == D_LI) or (ent:Disposition(att) == D_NU)) then
		end
    end
end)

MODE.ForBigMaps = true

MODE.Chance = 1

util.AddNetworkString("coop_start")

function hg.ClearMapsTable()
    sql.Query("DROP TABLE IF EXISTS coop_maps;")
end

local function ClearMaps(ply)
    if IsValid(ply) then ply:ChatPrint("Completed maps cleared!") end
    hg.ClearMapsTable()
end
zb.CoopCampaign.Commands.clearmaps = ClearMaps -- ULX: sh_ulxcommands.lua
COMMANDS.clearmaps = not ulx and {ClearMaps, 1} or nil

function hg.AddMapToTable(map)
    map = map or game.GetMap()

    local data = sql.Query("SELECT * FROM coop_maps WHERE map = " .. sql.SQLStr(map) .. ";")

    if not data then
        sql.Query("INSERT INTO coop_maps ( map, completed ) VALUES( " .. sql.SQLStr(map) .. ", TRUE );")
    end
end

function hg.CheckMapCompleted(map, shouldAdd)
    map = map or game.GetMap()
    sql.Query("CREATE TABLE IF NOT EXISTS coop_maps ( map TEXT, completed BOOL );")
    local data = sql.Query("SELECT * FROM coop_maps WHERE map = " .. sql.SQLStr(map) .. ";")

    if data then
        return true
    else
        if shouldAdd then
            hg.AddMapToTable(map)
        end
        return false
    end
end

function MODE:Intermission()
    self.LootTimer = CurTime() + 2
    zb.CoopCampaign.ResetRound()
    zb.CoopCampaign.RebuildMap()
    

    self.COOPPoints = zb.GetMapPoints("HMCD_COOP_SPAWN")

    for k, ply in player.Iterator() do
        if ply:Team() == TEAM_SPECTATOR then continue end
        ply:SetupTeam(0)
    end

    net.Start("coop_start")
    net.Broadcast()
end

function MODE:CheckAlivePlayers()
end

function MODE:ZB_OnEntCreated( ent )
end

local mapchange = CreateConVar("zb_coop_autochangelevel", "1", FCVAR_PROTECTED, "Toggle auto changelevel in Half-Life 2 CO-OP mode", 0, 1)

function MODE:ShouldRoundEnd()

    local lives = 0

    for _,ply in player.Iterator() do
        if not ply:Alive() then continue end
        if ply.PlayerClassName == "Combine" or ply.PlayerClassName == "Metrocop" or ply.PlayerClassName == "headcrabzombie" then continue end
        lives = lives + 1
    end


    if (lives <= 0) and hg.MapCompleted then
        zb.CoopCampaign.Advance()
    end
    return (lives <= 0)
end

function MODE:RoundStart()
    for _, ply in player.Iterator() do
        if ply.PlayerClassName == "Gordon" then
            for k, ent in ipairs(ents.FindInSphere( ply:GetPos(), 512 )) do
                if RemoveGordonWeapons[ent:GetClass()] and not IsValid(ent:GetOwner()) then
                    if ent:GetClass() == "item_suit" and zb.CoopCampaign.IsCitizenMap() then continue end
                    hg.CoopStory.FirePickup(ent, ply) -- the story may be waiting for this to be picked up
                    SafeRemoveEntity(ent)
                end
            end
        else
            for k, v in ipairs(ply:GetWeapons()) do
                if v:GetClass() == "weapon_bugbait" then
                    ply:StripWeapon("weapon_bugbait")
                end

                if v:GetClass() == "weapon_physcannon" then 
                    ply:StripWeapon("weapon_physcannon")
                end
            end
        end
    end
end

-- Where the team starts: position and facing. Admin-placed points come first, then the map's own start.
local function getspawnpos(i)
    local arrival = zb.CoopCampaign.ArrivalPos()
    if arrival then return arrival end

    local tab = {}
    for _, v in pairs(zb.GetMapPoints("HMCD_COOP_SPAWN") or {}) do
        if v.pos then tab[#tab + 1] = v.pos end
    end
    if #tab > 0 then return tab[i % #tab + 1] end

    local start = zb.CoopCampaign.MapStart()
    if IsValid(start) then return start:GetPos(), start:GetAngles().y end
    return Vector(0, 0, 0)
end

function MODE:GetPlySpawn(ply)
    local slot = 0
    for _, other in player.Iterator() do
        if other ~= ply and other:Team() ~= TEAM_SPECTATOR and other:EntIndex() < ply:EntIndex() then slot = slot + 1 end
    end
    if hg.CoopStory.PlaceWaiting(ply, slot) then return ply:GetPos() end
    local pos, yaw = getspawnpos(slot)
    return zb.CoopCampaign.Place(ply, pos, slot, yaw)
end

-- Used by PLAYER:SetupTeam instead of the spread-out team spawns of the other modes.
MODE.PlaceAtSpawn = MODE.GetPlySpawn

function MODE:GetTeamSpawn()
    local pos = getspawnpos(0)
    return {pos}, {pos}
end

local clr_rebel, clr_medic, clr_grenadier = Color(255, 155, 0), Color(190, 0, 0), Color(190, 90, 0)
function MODE:GiveEquipment()
    self.COOPPoints = zb.GetMapPoints("HMCD_COOP_SPAWN")
    timer.Simple(0, function()
        local players = player.GetAll()
        local medicCount = 0
        local grenadierCount = 0

        local currentMap = zb.CoopCampaign.MapName()
        local mapData = self.Maps[currentMap] or {PlayerEqipment = "rebel"} 
        local playerClass = mapData.PlayerEqipment
        
        local maxMedics = math.max(1, math.min(3, math.floor(#players / 5)))
        local maxGrenadier = math.max(1, math.min(3, math.floor(#players / 5)))

        local gordon, newGordon = zb.CoopCampaign.PickGordon()
        hg.CoopStory.BeginWait(gordon) -- first map: everyone else starts on the platform

        -- Players with a rebel loadout go first, so their chosen class is still free (sh_chud_rebel_loadout.lua).
        self.SniperCount = 0
        local order = hg.RebelLoadout and hg.RebelLoadout.Order(players)
        if not order then
            order = table.Copy(players)
            table.Shuffle(order)
        end

        for _, ply in ipairs(order) do
            local pos = self:GetPlySpawn(ply)
            
            if not ply:Alive() then continue end

            ply:SetSuppressPickupNotices(true)
            ply.noSound = true

            zb.CoopCampaign.Spawned[ply:SteamID()] = true

            local hasSavedData = false
            local savedData = nil
            
            if hg.CoopPersistence and hg.CoopPersistence.GetPlayerData then
                savedData = hg.CoopPersistence.GetPlayerData(ply:SteamID())
                if savedData then
                    hasSavedData = true
                end
            end

            if savedData and savedData.Citizen then
                -- Coming from chapter 1 or 2: nothing to carry over except who Gordon is.
                hasSavedData = false
                hg.CoopPersistence.MarkPlayerRestored(ply:SteamID())
                if ply == gordon then
                    self:GiveBasics(ply, playerClass)
                    ply:SetPlayerClass("Gordon", {equipment = playerClass})
                    zb.GiveRole(ply, "Freeman", clr_rebel)
                else
                    local wasMedic, wasGrenadier = self:GiveDefaultEquipment(ply, playerClass, ply == gordon, medicCount, maxMedics, grenadierCount, maxGrenadier)
                    if wasMedic then medicCount = medicCount + 1 end
                    if wasGrenadier then grenadierCount = grenadierCount + 1 end
                end
            elseif hasSavedData and savedData then
                local restored, data = hg.CoopPersistence.RestorePlayerData(ply)
                
                if restored and data then
                    local savedPlayerClass = data.PlayerClass
                    local savedRole = data.Role
                    local savedRoleColor = data.RoleColor and Color(data.RoleColor[1], data.RoleColor[2], data.RoleColor[3]) or clr_rebel
                    local savedSubClass = data.SubClass
                    
                    
                    if ply ~= gordon and savedPlayerClass == "Gordon" then
                        savedPlayerClass, savedRole = "Rebel", "Rebel"
                        zb.CoopCampaign.DropSuitArmor(ply)
                    end

                    if ply == gordon then
                        if newGordon then ply.armors = {} end -- the suit replaces his old armor
                        ply:SetPlayerClass("Gordon", hg.CoopPersistence.GordonOptions(data))
                        zb.GiveRole(ply, "Freeman", clr_rebel)
                        if newGordon then
                            -- He keeps his own guns and takes over the tools the story needs.
                            if playerClass ~= "citizen" then ply:Give("weapon_hg_crowbar") end
                            if playerClass == "rebel" then ply:Give("weapon_physcannon") end
                        end
                    elseif savedSubClass == "medic" then
                        ply.subClass = "medic"
                        medicCount = medicCount + 1
                        
                        
                        if savedPlayerClass == "Refugee" then
                            ply:SetPlayerClass("Refugee", {bNoEquipment = true})
                        else
                            ply:SetPlayerClass(savedPlayerClass or "Rebel", {bNoEquipment = true})
                        end
                        zb.GiveRole(ply, "Medic", clr_medic)
                    elseif savedSubClass == "grenadier" then
                        ply.subClass = "grenadier"
                        grenadierCount = grenadierCount + 1
                        
                        
                        if savedPlayerClass == "Refugee" then
                            ply:SetPlayerClass("Refugee", {bNoEquipment = true})
                        else
                            ply:SetPlayerClass(savedPlayerClass or "Rebel", {bNoEquipment = true})
                            ply.RebelClass = "grenadier" -- class buffs (sh_rebel.lua) carry over with the gear
                        end
                        zb.GiveRole(ply, "Grenadier", clr_grenadier)
                    else
                        ply.subClass = nil
                        
                        
                        if savedPlayerClass == "Refugee" then
                            ply:SetPlayerClass("Refugee", {bNoEquipment = true})
                            zb.GiveRole(ply, savedRole or "Refugee", savedRoleColor)
                        else
                            ply:SetPlayerClass(savedPlayerClass or "Rebel", {bNoEquipment = true})
                            if savedRole == "Sniper" then ply.RebelClass = "sniper" end
                            zb.GiveRole(ply, savedRole or "Rebel", savedRoleColor)
                        end
                    end
                    
                    hg.CoopPersistence.MarkPlayerRestored(ply:SteamID())
                else
                    local wasMedic, wasGrenadier = self:GiveDefaultEquipment(ply, playerClass, ply == gordon, medicCount, maxMedics, grenadierCount, maxGrenadier)
                    if wasMedic then medicCount = medicCount + 1 end
                    if wasGrenadier then grenadierCount = grenadierCount + 1 end
                end
            else
                local wasMedic, wasGrenadier = self:GiveDefaultEquipment(ply, playerClass, ply == gordon, medicCount, maxMedics, grenadierCount, maxGrenadier)
                if wasMedic then medicCount = medicCount + 1 end
                if wasGrenadier then grenadierCount = grenadierCount + 1 end
            end

            local hands = ply:Give("weapon_hands_sh")
            ply:SelectWeapon("weapon_hands_sh")

            timer.Simple(0.1, function()
                ply.noSound = false
            end)

            ply:SetSuppressPickupNotices(false)
        end

        timer.Simple(1, function()
            if CurrentRound().name ~= "coop" then return end
            for _, ply in player.Iterator() do hg.CoopStory.FixRelations(ply) end
            hg.CoopStory.SpawnVehicles()
        end)
    end)
end

function MODE:GiveBasics(ply, playerClass)
    if playerClass == "citizen" then return end -- citizens own nothing
    local inv = ply:GetNetVar("Inventory") or {}
    inv["Weapons"] = inv["Weapons"] or {}
    inv["Weapons"]["hg_sling"] = true
    inv["Weapons"]["hg_flashlight"] = true
    ply:SetNetVar("Inventory", inv)
end

function MODE:GiveDefaultEquipment(ply, playerClass, isGordon, medicCount, maxMedics, grenadierCount, maxGrenadier)
    local wasMedic = false
    local wasGrenadier = false
    
    self:GiveBasics(ply, playerClass)

    if isGordon then
        ply:SetPlayerClass("Gordon", {equipment = playerClass})
        zb.GiveRole(ply, "Freeman", clr_rebel)
    elseif playerClass == "citizen" then
        ply.subClass = nil
        ply:SetPlayerClass("Refugee", {bNoEquipment = true, bCitizen = true})
        zb.GiveRole(ply, "Citizen", clr_rebel)
    elseif playerClass == "rebel" and hg.RebelLoadout and hg.RebelLoadout.WantedClass(ply, 1) then
        -- The class from their own loadout, as long as there is room for one more of it. If not, their backup loadout.
        local function Room(want)
            if want == "medic" then return medicCount < maxMedics end
            if want == "grenadier" then return grenadierCount < maxGrenadier end
            if want == "sniper" then return (self.SniperCount or 0) < maxGrenadier end
            return want == "rifleman"
        end
        local main, backup = hg.RebelLoadout.WantedClass(ply, 1), hg.RebelLoadout.WantedClass(ply, 2)
        local want, slot = main, 1
        if not Room(main) then
            if backup and Room(backup) then
                want, slot = backup, 2
                hg.ChudThought(ply, "No room for another " .. main .. ". I'll go with my backup loadout, " .. backup .. ".", "chud_rebel_class", 2)
            else
                want = "rifleman"
                hg.ChudThought(ply, "No room for another " .. main .. (backup and (" or " .. backup) or "") .. ". I'll go as a rifleman with my own gear.", "chud_rebel_class", 2)
            end
        end
        ply.RebelLoadoutSlot = slot -- read once by the Rebel class when it hands out the gear
        ply.subClass = nil
        if want == "medic" then
            ply.subClass, wasMedic = "medic", true
        elseif want == "grenadier" then
            ply.subClass, wasGrenadier = "grenadier", true
        elseif want == "sniper" then
            ply.subClass = "sniper"
            self.SniperCount = (self.SniperCount or 0) + 1
        end
        ply:SetPlayerClass("Rebel")
        if wasMedic then
            zb.GiveRole(ply, "Medic", clr_medic)
        elseif wasGrenadier then
            zb.GiveRole(ply, "Grenadier", clr_grenadier)
        elseif ply.subClass == "sniper" then
            zb.GiveRole(ply, "Sniper", clr_rebel)
        else
            zb.GiveRole(ply, "Rebel", clr_rebel)
        end
    else
        local isMedic = false
        if medicCount < maxMedics then
            ply.subClass = "medic"
            isMedic = true
            wasMedic = true
        else
            ply.subClass = nil
        end

        local isGrenadier = false
        if not isMedic and grenadierCount < maxGrenadier then
            ply.subClass = "grenadier"
            isGrenadier = true
            wasGrenadier = true
        end

        --[[if playerClass == "refugee" or playerClass == "citizen" then
            ply:SetPlayerClass("Refugee", {bNoEquipment = playerClass == "citizen"})
            zb.GiveRole(ply, isMedic and "Medic" or "Refugee", isMedic and clr_medic or clr_rebel)
        elseif playerClass == "rebel" then
            ply:SetPlayerClass("Rebel")
            zb.GiveRole(ply, isMedic and "Medic" or "Rebel", isMedic and clr_medic or clr_rebel)
        end]]

        if playerClass == "refugee" or playerClass == "citizen" then
            ply:SetPlayerClass("Refugee", {bNoEquipment = playerClass == "citizen"})
        elseif playerClass == "rebel" then
            ply:SetPlayerClass("Rebel")
        end

        if isMedic then
            zb.GiveRole(ply, "Medic", clr_medic)
        elseif isGrenadier then
            zb.GiveRole(ply, "Grenadier", clr_grenadier)
        elseif playerClass == "refugee" or playerClass == "citizen" then
            zb.GiveRole(ply, "Refugee", clr_rebel)
        elseif playerClass == "rebel" then
            zb.GiveRole(ply, "Rebel", clr_rebel)
        end
    end
    
    return wasMedic, wasGrenadier
end

function MODE:EndRound() -- no scoreboard in CO-OP
end

function MODE:RoundThink()
end

function MODE:CanSpawn()
end

function MODE:CanLaunch()
    if zb.CoopCampaign.IsCampaignMap() then return true end
	local triggers = ents.FindByClass( "trigger_changelevel" )
    return #triggers > 0 and IsValid(triggers[1])
end

local friendlyNPCClasses = {
    ["npc_citizen"] = true,
}

local combineNPCClasses = {
    ["npc_combine_s"] = true,
    ["npc_metropolice"] = true,
}

local zombieNPCClasses = {
    ["npc_zombie"] = true,
}

local zb_coop_maxpossesses = ConVarExists("zb_coop_maxpossesses") and GetConVar("zb_coop_maxpossesses") or CreateConVar("zb_coop_maxpossesses",3,FCVAR_SERVER_CAN_EXECUTE,"Max NPC possession amount in Half-Life 2 CO-OP round",1,100)

local function CanPossessNPC(ply, npc)
    if not IsValid(ply) or not IsValid(npc) then return false end
    if ply:Alive() then return false end
    if CurrentRound().name ~= "coop" then return false end
    if not coop_rts:GetBool() then return false end
    if (ply.RTSUses or 0) >= zb_coop_maxpossesses:GetInt() and not ply:IsAdmin() then return false end

    if zb.CoopCampaign.Finished[ply:SteamID()] then return false end -- already through the exit
    if npc:GetNoDraw() then return false end -- knocked out or hidden by the map
    if hg.CoopStory.IsStory(npc) then return false end -- taking these over removes them from the story

    local npcClass = npc:GetClass()
    if friendlyNPCClasses[npcClass] then return true end
    if coop_rts_cmb:GetBool() and combineNPCClasses[npcClass] then return true end
	if coop_rts_zmb:GetBool() and zombieNPCClasses[npcClass] then return true end

    return false
end

local function GetNPCWeapon(npc)
    if not IsValid(npc) then return nil end
    
    local weapon = npc:GetActiveWeapon()
    if IsValid(weapon) then
        return weapon:GetClass()
    end
    
    return nil
end

local clr_combine, clr_metrocop, clr_zombie = Color(0, 180, 180), Color(0, 100, 255), Color(100, 0, 0)
local function PossessNPC(ply, npc)
    if not CanPossessNPC(ply, npc) then return false end
    
    local npcPos = npc:GetPos()
    local npcAngles = npc:GetAngles()
    local npcWeapon = GetNPCWeapon(npc)
    local npcHealth = npc:Health()
    local npcClass = npc:GetClass()
    local isCombine = combineNPCClasses[npcClass]
	local isZombie = zombieNPCClasses[npcClass]
    
    local currentMap = zb.CoopCampaign.MapName()
    local mapData = CurrentRound().Maps[currentMap] or {PlayerEqipment = "rebel"}
    local playerClass = mapData.PlayerEqipment
    
    npc:Remove()
    
    ply.CoopPossessing = true
    ply:Spawn()
    ply.CoopPossessing = nil
    ply:SetPos(npcPos)
    ply:SetEyeAngles(Angle(0, npcAngles.y, 0))
    ply:SetHealth(math.max(npcHealth, 50))
    
    ply.RTSUses = (ply.RTSUses or 0) + 1
    
    timer.Simple(0, function()
        if not IsValid(ply) then return end
        
        ply:SetSuppressPickupNotices(true)
        ply.noSound = true
        
        local inv = ply:GetNetVar("Inventory")
        if inv then
            inv["Weapons"] = inv["Weapons"] or {}
            inv["Weapons"]["hg_sling"] = true
            inv["Weapons"]["hg_flashlight"] = true
            ply:SetNetVar("Inventory", inv)
        end
        
        if isCombine then --!! TODO: rewrite all of this elseif shit to beautiful table
            if npcClass == "npc_combine_s" then
                ply:SetPlayerClass("Combine")
                zb.GiveRole(ply, "Combine", clr_combine)
            else
                ply:SetPlayerClass("Metrocop")
                zb.GiveRole(ply, "Metrocop", clr_metrocop)
            end
        elseif playerClass == "refugee" or playerClass == "citizen" then
            ply:SetPlayerClass("Refugee", {bNoEquipment = playerClass == "citizen", bCitizen = playerClass == "citizen"})
            zb.GiveRole(ply, playerClass == "citizen" and "Citizen" or "Refugee", clr_rebel)
        elseif playerClass == "rebel" then
            ply:SetPlayerClass("Rebel")
            zb.GiveRole(ply, "Rebel", clr_rebel)
		elseif isZombie then
            ply:SetPlayerClass("headcrabzombie")
            zb.GiveRole(ply, "Zombie", clr_zombie)
        else
            ply:SetPlayerClass("Rebel")
            zb.GiveRole(ply, "Rebel", clr_rebel)
        end
        
        ply:Give("weapon_hands_sh")
        
        if npcWeapon then
            local wep = ply:Give(npcWeapon)
            if IsValid(wep) then
                ply:SelectWeapon(npcWeapon)
            end
        end
        
        timer.Simple(0.1, function()
            if IsValid(ply) then
                ply.noSound = false
                ply:SetSuppressPickupNotices(false)
            end
        end)
    end)
    
    return true
end

hook.Add("PlayerButtonDown", "checks", function(ply, button)
    if button ~= KEY_E then return end
    if CurrentRound().name ~= "coop" then return end
    if not coop_rts:GetBool() then return end
    if ply:Alive() then return end
    if (ply.RTSUses or 0) >= zb_coop_maxpossesses:GetInt() and not ply:IsAdmin() then return end
    
    local observeTarget = ply:GetObserverTarget()
    local searchPos
    
    if IsValid(observeTarget) then
        searchPos = observeTarget:GetPos()
    else
        searchPos = ply:GetPos()
    end
    
    local nearestNPC = nil
    local nearestDist = 300
    
    for _, ent in ipairs(ents.FindInSphere(searchPos, nearestDist)) do
        if IsValid(ent) and ent:IsNPC() then
            local npcClass = ent:GetClass()
            local canUse = not hg.CoopStory.IsStory(ent) and friendlyNPCClasses[npcClass] or (coop_rts_cmb:GetBool() and combineNPCClasses[npcClass])
            if canUse then
                local dist = ent:GetPos():Distance(searchPos)
                if dist < nearestDist then
                    nearestDist = dist
                    nearestNPC = ent
                end
            end
        end
    end
    
    if IsValid(nearestNPC) then
        PossessNPC(ply, nearestNPC)
    end
end)

hook.Add("ZB_RoundStart", "RTSoff", function()
    if CurrentRound().name ~= "coop" then return end
    
    for _, ply in player.Iterator() do
        ply.RTSUses = 0
    end
end)

hook.Add("PostCleanupMap", "RTScleanup", function()
    if CurrentRound().name ~= "coop" then return end
    
    for _, ply in player.Iterator() do
        ply.RTSUses = 0
    end
end)
