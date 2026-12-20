-- Chudmorse COIN gun skins: ownership, buying, equipping and putting skins on guns.
if not ChudSkins then include("autorun/sh_chud_skins.lua") end

resource.AddFile("materials/chudmorse/skins/p22_red_dragon.vmt")
resource.AddFile("materials/chudmorse/skins/p22_gold_finish.vmt")
-- Gofitc5's skins (each .vmt sends its matching .vtf; extra textures listed separately)
for _, vmt in ipairs({"m1911/weapon_m1911_dm", "m1911/weapon_w_m45_dm", "usp/usp_weapon", "usp/usp_match",
    "usp/usp_suppressor", "m7/m7_bay"}) do
    resource.AddFile("materials/chudmorse/skins/gofit/" .. vmt .. ".vmt")
end
for _, vtf in ipairs({"m1911/weapon_m1911_dm", "m1911/weapon_m1911_nm", "m1911/weapon_w_m45_dm", "m1911/weapon_w_m45_nm",
    "usp/usp_d", "usp/usp_n", "usp/usp_g", "usp/usp_si", "usp/match_d", "usp/match_n", "usp/match_g",
    "usp/suppressor_d", "usp/suppressor_n", "m7/m7_bay_c", "m7/m7_bay_n", "m7/m7_bay_m", "p22/walther1_black"}) do
    resource.AddSingleFile("materials/chudmorse/skins/gofit/" .. vtf .. ".vtf")
end
resource.AddFile("materials/chudmorse/skins/didi/sog_held_didi.vmt")
resource.AddFile("materials/chudmorse/skins/didi/sog_dropped_didi.vmt")
resource.AddFile("materials/chudmorse/skins/didi/tungsten_didi.vmt")

util.AddNetworkString("ChudSkins.Sync")
util.AddNetworkString("ChudSkins.Action")

-- Chud Shop Token + fakeouts
for _, png in ipairs({"realshop", "didicamel", "fort", "chuddy", "skelle", "car", "jerry"}) do
    resource.AddSingleFile("materials/chud/" .. png .. ".png")
end
resource.AddFile("sound/rem_chudtoken.mp3")
util.AddNetworkString("ChudSkins.JackpotNotice")
util.AddNetworkString("ChudSkins.JackpotTimer")
util.AddNetworkString("ChudSkins.JackpotHuntTimer")

local JACKPOT_TIME = 30

------------------------------------------------------------------------
-- Token / fakeout chances. "1 in X" per container opened.
-- Set with the ulx commands; saved to data/chudmorse/token_chances.json so
-- they stay after map changes and restarts.
-- Any player can get their own chances (by SteamID); anything not set for
-- them follows the normal chance.
------------------------------------------------------------------------
ChudSkins.SpecialSteamID = "STEAM_0:0:565787271"
ChudSkins.MaxChance = 1000000
local CHANCE_FILE = "chudmorse/token_chances.json"
local chances = {normal = {}, players = {}}

-- Every chance item in a fixed order: {class, alias, name, default}
function ChudSkins.ChanceList()
    local list = {{class = ChudSkins.TokenClass, alias = "token", name = "Chud Shop Token", default = ChudSkins.TokenDefaultChance}}
    local fakes = {}
    for class, f in pairs(ChudSkins.CrateFakeouts) do
        fakes[#fakes + 1] = {class = class, alias = f.alias or class, name = f.name, default = f.chance}
    end
    table.sort(fakes, function(a, b) return a.alias < b.alias end)
    for _, f in ipairs(fakes) do list[#list + 1] = f end
    return list
end

-- "token", an alias ("poop") or the class itself -> class
function ChudSkins.ResolveChanceItem(name)
    name = string.lower(string.Trim(tostring(name or "")))
    for _, item in ipairs(ChudSkins.ChanceList()) do
        if name == item.alias or name == item.class then return item.class, item end
    end
end

local function DefaultChance(class)
    if class == ChudSkins.TokenClass then return ChudSkins.TokenDefaultChance end
    local f = ChudSkins.CrateFakeouts[class]
    return f and f.chance or ChudSkins.MaxChance
end

function ChudSkins.GetNormalChance(class)
    return chances.normal[class] or DefaultChance(class)
end

-- nil = follows the normal chance
function ChudSkins.GetPlayerChance(steamid, class)
    local own = chances.players[steamid]
    return own and own[class]
end

-- {steamid = {class = chance}} for every player with their own chances
function ChudSkins.GetPlayerChances()
    return chances.players
end

-- kept for older callers: the special player's own chance
function ChudSkins.GetSpecialChance(class)
    return ChudSkins.GetPlayerChance(ChudSkins.SpecialSteamID, class)
end

function ChudSkins.GetChance(class, ply)
    if IsValid(ply) and ply:IsPlayer() then
        local own = ChudSkins.GetPlayerChance(ply:SteamID(), class)
        if own then return own end
    end
    return ChudSkins.GetNormalChance(class)
end

local function SaveChances()
    file.CreateDir("chudmorse")
    file.Write(CHANCE_FILE, util.TableToJSON(chances, true))
end

local function LoadChances()
    local raw = file.Read(CHANCE_FILE, "DATA")
    local data = raw and util.JSONToTable(raw)
    if not istable(data) then return end

    local function CleanList(list)
        local out = {}
        for class, value in pairs(istable(list) and list or {}) do
            value = tonumber(value)
            if value and ChudSkins.ResolveChanceItem(class) then
                out[class] = math.Clamp(math.floor(value), 1, ChudSkins.MaxChance)
            end
        end
        return out
    end

    chances.normal = CleanList(data.normal)
    chances.players = {}
    for steamid, list in pairs(istable(data.players) and data.players or {}) do
        local clean = CleanList(list)
        if next(clean) then chances.players[steamid] = clean end
    end
    -- older saves had one "special" list for STEAM_0:0:565787271
    if istable(data.special) and not chances.players[ChudSkins.SpecialSteamID] then
        local clean = CleanList(data.special)
        if next(clean) then chances.players[ChudSkins.SpecialSteamID] = clean end
    end
end
LoadChances()

local function CleanValue(value)
    value = tonumber(value)
    if not value or value < 1 then return nil end
    return math.Clamp(math.floor(value), 1, ChudSkins.MaxChance)
end

-- value: 1..MaxChance. 0 / nil = back to the default chance.
-- (third arg true = the special player, for older callers)
function ChudSkins.SetChance(class, value, special)
    if special then return ChudSkins.SetPlayerChance(ChudSkins.SpecialSteamID, class, value) end
    chances.normal[class] = CleanValue(value)
    SaveChances()
end

-- One player's own chance. 0 / nil = back to the normal chance.
function ChudSkins.SetPlayerChance(steamid, class, value)
    local own = chances.players[steamid] or {}
    own[class] = CleanValue(value)
    chances.players[steamid] = next(own) and own or nil
    SaveChances()
end

-- Wipes every own chance a player has (back to normal for everything).
function ChudSkins.ClearPlayerChances(steamid)
    chances.players[steamid] = nil
    SaveChances()
end

------------------------------------------------------------------------
-- Fakeout pranks: some fakeouts drop something on the player who takes them.
------------------------------------------------------------------------
local FAKEOUT_CLEANUP = 30 -- seconds before the dropped thing is removed

local function FirstValidModel(list)
    for _, mdl in ipairs(list) do
        if util.IsValidModel(mdl) then return mdl end
    end
end

-- Spawns class/model above the player's head so it falls on them.
local function DropOnPlayer(ply, class, models, height)
    local mdl = FirstValidModel(models)
    if not mdl then return end
    local ent = ents.Create(class)
    if not IsValid(ent) then return end
    ent:SetModel(mdl)

    local pos = ply:GetPos() + Vector(0, 0, height)
    local tr = util.TraceLine({start = ply:EyePos(), endpos = pos, filter = ply, mask = MASK_SOLID_BRUSHONLY})
    if tr.Hit then pos = tr.HitPos - Vector(0, 0, 8) end -- low ceiling: as high as it fits

    ent:SetPos(pos)
    ent:SetAngles(Angle(0, ply:EyeAngles().y, 0))
    ent:Spawn()
    ent:Activate()
    for i = 0, ent:GetPhysicsObjectCount() - 1 do
        local phys = ent:GetPhysicsObjectNum(i)
        if IsValid(phys) then phys:Wake() phys:SetVelocity(Vector(0, 0, -200)) end
    end
    SafeRemoveEntityDelayed(ent, FAKEOUT_CLEANUP)
    return ent
end

local fakeoutPranks = {
    chud_fakeout_car = function(ply)
        DropOnPlayer(ply, "prop_physics", {
            "models/props_vehicles/car002b_physics.mdl",
            "models/props_vehicles/car002b.mdl",
        }, 140)
    end,
    chud_fakeout_skelle = function(ply)
        DropOnPlayer(ply, "prop_ragdoll", {
            "models/player/skeleton.mdl",
        }, 110)
    end,
}

-- Called when a player takes a fakeout out of any container.
function ChudSkins.OnFakeoutTaken(ply, class)
    if not IsValid(ply) or not ply:IsPlayer() or not ply:Alive() then return end
    local prank = fakeoutPranks[class]
    if prank then prank(ply) end
end

-- What extra things a container gets for this player: fakeouts + maybe the real token.
function ChudSkins.RollCrateExtras(ply)
    local found = {}
    for class in pairs(ChudSkins.CrateFakeouts) do
        if math.random(1, ChudSkins.GetChance(class, ply)) == 1 then found[#found + 1] = class end
    end
    if math.random(1, ChudSkins.GetChance(ChudSkins.TokenClass, ply)) == 1 then
        found[#found + 1] = ChudSkins.TokenClass
    end
    return found
end

local ready = sql.Query([[CREATE TABLE IF NOT EXISTS chud_skins (
    steamid TEXT NOT NULL, item TEXT NOT NULL, equipped INTEGER NOT NULL DEFAULT 0,
    PRIMARY KEY (steamid, item))]]) ~= false

local activeJackpots = setmetatable({}, {__mode = "k"})

local function Load(ply)
    if ply.ChudSkinData then return ply.ChudSkinData end
    local data = {owned = {}, equipped = {}, temporary = {}}
    if ready and not ply:IsBot() then
        local rows = sql.Query("SELECT item, equipped FROM chud_skins WHERE steamid = " .. sql.SQLStr(ply:SteamID64()))
        for _, row in ipairs(istable(rows) and rows or {}) do
            local item = ChudSkins.Get(row.item)
            if item then
                data.owned[item.id] = true
                if tonumber(row.equipped) == 1 then data.equipped[item.weapon] = item.id end
            end
        end
    end
    ply.ChudSkinData = data
    return data
end

local function Send(ply, message)
    local data = Load(ply)
    local owned, equipped = table.GetKeys(data.owned), {}
    for class, id in pairs(data.equipped) do equipped[#equipped + 1] = {class, id} end
    net.Start("ChudSkins.Sync")
    net.WriteUInt(#owned, 8)
    for _, id in ipairs(owned) do net.WriteString(id) end
    net.WriteUInt(#equipped, 8)
    for _, pair in ipairs(equipped) do net.WriteString(pair[1]) net.WriteString(pair[2]) end
    net.WriteString(message or "")
    net.Send(ply)
end

-- shared between both servers (sv_chud_shared_db.lua); the local SQLite table stays as backup
local function SharedOwn(ply, id)
    if not ChudShared then return end
    ChudShared.AddStatement("INSERT IGNORE INTO chud_shared_skins (steamid, item, equipped) VALUES ("
        .. ChudShared.Q(ply:SteamID64()) .. ", " .. ChudShared.Q(id) .. ", 0)")
end

local function SharedEquip(ply, class, id)
    if not ChudShared then return end
    local others = {}
    for otherId, item in pairs(ChudSkins.Items) do
        if item.weapon == class then others[#others + 1] = ChudShared.Q(otherId) end
    end
    local sid = ChudShared.Q(ply:SteamID64())
    if #others > 0 then
        ChudShared.AddStatement("UPDATE chud_shared_skins SET equipped = 0 WHERE steamid = " .. sid .. " AND item IN (" .. table.concat(others, ",") .. ")")
    end
    if id then
        ChudShared.AddStatement("INSERT INTO chud_shared_skins (steamid, item, equipped) VALUES (" .. sid .. ", " .. ChudShared.Q(id) .. ", 1) ON DUPLICATE KEY UPDATE equipped = 1")
    end
end

local function SetJackpotTimer(ply, running)
    net.Start("ChudSkins.JackpotTimer")
    net.WriteBool(running)
    if running then net.WriteFloat(JACKPOT_TIME) end
    net.Send(ply)

    net.Start("ChudSkins.JackpotHuntTimer")
    net.WriteBool(running)
    net.WriteString(ply:SteamID64())
    if running then
        net.WriteString(ply:Nick())
        net.WriteFloat(JACKPOT_TIME)
    end
    net.Broadcast()
end

local function SetEquipped(ply, class, id)
    -- skins only borrowed from the token stay in memory, never in the databases
    local data = Load(ply)
    local current = data.equipped[class]
    if (id and data.temporary[id]) or (not id and current and data.temporary[current]) then
        local jackpot = ply.ChudSkinJackpot
        if jackpot then jackpot.temporarySlots[class] = true end
        data.equipped[class] = id
        return
    end
    if ply.ChudSkinJackpot then ply.ChudSkinJackpot.temporarySlots[class] = nil end

    local sid = sql.SQLStr(ply:SteamID64())
    local others = {}
    for otherId, item in pairs(ChudSkins.Items) do
        if item.weapon == class then others[#others + 1] = sql.SQLStr(otherId) end
    end
    sql.Begin()
    sql.Query("UPDATE chud_skins SET equipped = 0 WHERE steamid = " .. sid .. " AND item IN (" .. table.concat(others, ",") .. ")")
    if id then sql.Query("UPDATE chud_skins SET equipped = 1 WHERE steamid = " .. sid .. " AND item = " .. sql.SQLStr(id)) end
    sql.Commit()
    Load(ply).equipped[class] = id
    SharedEquip(ply, class, id)
end

local handlers = {
    [0] = function(ply) Send(ply) end,
    [1] = function(ply, item) -- buy, then equip it
        local data = Load(ply)
        if data.owned[item.id] then Send(ply) return end
        if not (ChudCoin and ChudCoin.TrySpend and ChudCoin.TrySpend(ply, item.price)) then
            Send(ply, "Not enough COIN for " .. item.name .. ".")
            return
        end
        local saved = sql.Query("INSERT OR IGNORE INTO chud_skins (steamid, item, equipped) VALUES ("
            .. sql.SQLStr(ply:SteamID64()) .. ", " .. sql.SQLStr(item.id) .. ", 0)") ~= false
        if not saved then
            ChudCoin.Add(ply, item.price)
            Send(ply, "Purchase failed, your COIN was refunded.")
            return
        end
        data.owned[item.id] = true
        SharedOwn(ply, item.id)
        SetEquipped(ply, item.weapon, item.id)
        Send(ply, "Bought and equipped " .. item.name .. " for the " .. ChudSkins.WeaponName(item.weapon) .. ".")
    end,
    [2] = function(ply, item) -- equip
        if not Load(ply).owned[item.id] then Send(ply) return end
        SetEquipped(ply, item.weapon, item.id)
        Send(ply, item.name .. " equipped. It applies to guns you spawn with or take from containers.")
    end,
    [3] = function(ply, item) -- unequip
        if Load(ply).equipped[item.weapon] == item.id then SetEquipped(ply, item.weapon, nil) end
        Send(ply, item.name .. " unequipped.")
    end,
}

------------------------------------------------------------------------
-- Chud Shop Token: every shop skin is yours for 30 seconds; survive (and
-- don't let RTV start) and they are yours for good. Everyone else is told to kill you.
------------------------------------------------------------------------
local function IsRTVStarted()
    return zb and zb.votestarted == true
end

local function ClearJackpotWeaponSkins(ply, revert, data, temporary)
    for _, wep in ipairs(ents.GetAll()) do
        if wep.ChudSkinJackpotOwner ~= ply then continue end
        if revert then
            local slot = ChudSkins.ClassSlot[wep:GetClass()]
            local equipped = slot and data.equipped[slot]
            local skin = equipped and not temporary[equipped] and equipped or wep.ChudSkinJackpotPreviousSkin or ""
            wep:SetNWString("ChudSkin", skin)
        end
        wep.ChudSkinJackpotOwner = nil
        wep.ChudSkinJackpotPreviousSkin = nil
    end
end

local function ClearTemporaryJackpot(ply, message)
    if not IsValid(ply) then return end
    local data = Load(ply)
    local temporary = data.temporary or {}
    local jackpot = ply.ChudSkinJackpot
    for class in pairs(jackpot and jackpot.temporarySlots or {}) do
        data.equipped[class] = jackpot.originalEquipped[class]
    end
    ClearJackpotWeaponSkins(ply, true, data, temporary)
    for id in pairs(temporary) do data.owned[id] = nil end
    data.temporary = {}
    ply.ChudSkinJackpot = nil
    activeJackpots[ply] = nil
    SetJackpotTimer(ply, false)
    Send(ply, message or "The temporary Chud Shop Token has ended.")
end

local function MakeJackpotPermanent(ply)
    if not ready then
        ErrorNoHalt("[ChudSkins] Could not save the Chud Shop Token: skin database is unavailable.\n")
        return false
    end

    local data = Load(ply)
    local jackpot = ply.ChudSkinJackpot
    local temporaryEquipped = {}
    for class in pairs(jackpot and jackpot.temporarySlots or {}) do
        local id = data.equipped[class]
        if id and data.temporary[id] then temporaryEquipped[class] = id end
    end

    local sid = sql.SQLStr(ply:SteamID64())
    sql.Begin()
    for id in pairs(ChudSkins.Items) do
        local result = sql.Query("INSERT OR IGNORE INTO chud_skins (steamid, item, equipped) VALUES ("
            .. sid .. ", " .. sql.SQLStr(id) .. ", 0)")
        if result == false then
            sql.Query("ROLLBACK")
            ErrorNoHalt("[ChudSkins] Could not save every Chud Shop Token item for " .. ply:SteamID64() .. ".\n")
            return false
        end
    end
    sql.Commit()

    for id in pairs(ChudSkins.Items) do
        data.owned[id] = true
        SharedOwn(ply, id)
    end
    data.temporary = {}
    for class, id in pairs(temporaryEquipped) do
        SetEquipped(ply, class, id)
    end
    ClearJackpotWeaponSkins(ply, false, data, data.temporary)
    ply.ChudSkinJackpot = nil
    activeJackpots[ply] = nil
    SetJackpotTimer(ply, false)
    return true
end

function ChudSkins.StartJackpot(ply)
    if not IsValid(ply) or not ply:IsPlayer() or ply:IsBot() or not ply:Alive() or IsRTVStarted() then return false end
    if ply.ChudSkinJackpot then return false end

    local data = Load(ply)
    data.temporary = data.temporary or {}
    for id in pairs(ChudSkins.Items) do
        if not data.owned[id] then
            data.owned[id] = true
            data.temporary[id] = true
        end
    end

    local jackpot = {
        failed = false,
        startedAt = CurTime(),
        originalEquipped = table.Copy(data.equipped),
        temporarySlots = {},
    }
    ply.ChudSkinJackpot = jackpot
    activeJackpots[ply] = true
    Send(ply, "Every Chud Shop skin is temporarily yours. Stay alive for " .. JACKPOT_TIME .. " seconds before RTV to keep them.")
    SetJackpotTimer(ply, true)

    net.Start("ChudSkins.JackpotNotice")
    net.WriteString(ply:Nick())
    net.WriteString(ply:SteamID64())
    net.Broadcast()

    timer.Create("ChudSkins.Jackpot." .. ply:UserID(), JACKPOT_TIME, 1, function()
        if not IsValid(ply) or ply.ChudSkinJackpot ~= jackpot then return end
        if jackpot.failed or not ply:Alive() or IsRTVStarted() then return end
        if MakeJackpotPermanent(ply) then
            Send(ply, "You survived " .. JACKPOT_TIME .. " seconds. Every Chud Shop skin is now permanently yours.")
        end
    end)

    return true
end

hook.Add("PlayerDeath", "ChudSkins.JackpotDeath", function(victim)
    local jackpot = IsValid(victim) and victim.ChudSkinJackpot
    if jackpot then
        jackpot.failed = true
        timer.Remove("ChudSkins.Jackpot." .. victim:UserID())
        ClearTemporaryJackpot(victim, "You died and lost the temporary Chud Shop Token.")
    end
end)

hook.Add("PlayerDisconnected", "ChudSkins.JackpotDisconnect", function(ply)
    timer.Remove("ChudSkins.Jackpot." .. ply:UserID())
    if ply.ChudSkinJackpot then
        net.Start("ChudSkins.JackpotHuntTimer")
        net.WriteBool(false)
        net.WriteString(ply:SteamID64())
        net.Broadcast()
    end
    activeJackpots[ply] = nil
end)

local function EndAllJackpots()
    for ply in pairs(activeJackpots) do
        if not IsValid(ply) then continue end
        timer.Remove("ChudSkins.Jackpot." .. ply:UserID())
        ClearTemporaryJackpot(ply)
    end
end
hook.Add("ChudSkinsRTVStarted", "ChudSkins.JackpotRTV", EndAllJackpots)

-- RTV starting ends every running token (watches the vote flag, no RTV edits needed)
local rtvWasStarted = false
timer.Create("ChudSkins.JackpotRTVWatch", 0.5, 0, function()
    local started = IsRTVStarted()
    if started and not rtvWasStarted then EndAllJackpots() end
    rtvWasStarted = started
end)

net.Receive("ChudSkins.Action", function(_, ply)
    if not IsValid(ply) or (ply.ChudSkinNext or 0) > CurTime() then return end
    ply.ChudSkinNext = CurTime() + 0.4
    local action, id = net.ReadUInt(2), net.ReadString()
    local item = ChudSkins.Get(id)
    if action ~= 0 and not item then return end
    handlers[action](ply, item)
end)

hook.Add("PlayerInitialSpawn", "ChudSkins.Load", function(ply)
    Load(ply)
    -- late joiners still see who has the token
    for jackpotPly in pairs(activeJackpots) do
        if not IsValid(jackpotPly) or not jackpotPly.ChudSkinJackpot then continue end
        net.Start("ChudSkins.JackpotHuntTimer")
        net.WriteBool(true)
        net.WriteString(jackpotPly:SteamID64())
        net.WriteString(jackpotPly:Nick())
        net.WriteFloat(math.max(JACKPOT_TIME - (CurTime() - (jackpotPly.ChudSkinJackpot.startedAt or CurTime())), 0))
        net.Send(ply)
    end
end)

-- Shared skins arrived: owned = both servers combined, equipped = what the shared DB says.
hook.Add("ChudShared_PlayerLoaded", "ChudSkins.Shared", function(ply, shared)
    if not IsValid(ply) then return end
    local data = Load(ply)
    local sharedOwned, sharedEquipped = {}, {}
    for _, row in ipairs(shared.skins or {}) do
        local item = ChudSkins.Get(row.item)
        if item then
            sharedOwned[item.id] = true
            if tonumber(row.equipped) == 1 then sharedEquipped[item.weapon] = item.id end
        end
    end
    -- anything only this server knows about goes up to the shared DB
    for id in pairs(data.owned) do
        if not sharedOwned[id] and not data.temporary[id] then SharedOwn(ply, id) end
    end
    local sid = sql.SQLStr(ply:SteamID64())
    for id in pairs(sharedOwned) do
        if not data.owned[id] then
            data.owned[id] = true
            sql.Query("INSERT OR IGNORE INTO chud_skins (steamid, item, equipped) VALUES (" .. sid .. ", " .. sql.SQLStr(id) .. ", 0)")
        end
    end
    if ply.ChudSkinJackpot then
        -- token running: keep what they have on right now
    elseif next(sharedEquipped) or #(shared.skins or {}) > 0 then
        data.equipped = sharedEquipped
    else
        for class, id in pairs(data.equipped) do SharedEquip(ply, class, id) end
    end
    Send(ply)
end)

-- A gun gets its skin once, from the first player to receive it, and only when it
-- is new to the world: given on spawn (ply:Give) or taken out of a container.
-- Guns lying on the map and guns someone dropped keep whatever they already have.
hook.Add("WeaponEquip", "ChudSkins.Apply", function(wep, ply)
    local slot = IsValid(wep) and ChudSkins.ClassSlot[wep:GetClass()]
    if not slot or wep.ChudSkinDecided then return end
    wep.ChudSkinDecided = true
    if wep.IsSpawned and wep.init then return end -- loose ground loot / dropped gun
    if not IsValid(ply) or not ply:IsPlayer() then return end
    local data = Load(ply)
    local id = data.equipped[slot]
    if id and ChudSkins.Covers(ChudSkins.Get(id), wep:GetClass()) then
        if data.temporary[id] then
            wep.ChudSkinJackpotOwner = ply
            wep.ChudSkinJackpotPreviousSkin = wep:GetNWString("ChudSkin", "")
        end
        wep:SetNWString("ChudSkin", id)
    end
end)

-- File reload: refresh connected players.
for _, ply in ipairs(player.GetHumans()) do
    ply.ChudSkinData = nil
    Send(ply)
end
