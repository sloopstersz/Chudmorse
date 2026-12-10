-- Rebel loadouts: players pick their class, guns, medical items and armor in the main menu (Loadout > Rebel).
-- The choice is sent to the server as a client convar and checked against the lists below, nothing else gets through.
-- No loadout set (or cleared) = the old random gear. CO-OP only: lua/homigrad/playerclass/classes/sh_rebel.lua
-- gives it, modes/coop/sv_coop.lua picks the class. A second (backup) loadout is used when the first one's class is full.
if SERVER then AddCSLuaFile() end
hg = hg or {}
hg.RebelLoadout = hg.RebelLoadout or {}
local RL = hg.RebelLoadout

RL.Convar = "zb_rebel_loadout"
RL.Convars = {"zb_rebel_loadout", "zb_rebel_loadout2"} -- [1] main, [2] backup
RL.MaxMedical = 3    -- different medical items, one of each
RL.MaxExplosives = 3 -- explosives in total; each one also has its own limit (max below)

-- Tabs a class doesn't get to fill: it already spawns with that kind of gear (sh_rebel.lua CLASS_BUFFS).
RL.ClassSkips = {
    medic = {medical = true},        -- the whole medic bag
    grenadier = {explosives = true}, -- Combine grenades, a pipe bomb and a SLAM
}
function RL.Skips(class, tab)
    return RL.ClassSkips[class or ""] and RL.ClassSkips[class][tab] or false
end

-- Every class keeps the guns you chose. The class adds small buffs on top (sh_rebel.lua, giveChosenLoadout).
RL.Classes = {
    {id = "rifleman", name = "Rifleman", desc = "+2 magazines for your primary, 2 Combine grenades."},
    {id = "medic", name = "Medic", desc = "The full medic bag (so no MEDICAL picks), a revive syringe with 3 uses (the only class that gets one), medic clothes."},
    {id = "sniper", name = "Sniper", desc = "+3 magazines for your primary, +2 for your sidearm, 25% less fall damage."},
    {id = "grenadier", name = "Grenadier", desc = "2 Combine grenades, a pipe bomb and a SLAM (so no EXPLOSIVES picks), takes 30% less damage from explosions."},
}

RL.Primary = {
    {id = "weapon_akm", name = "AKM"},
    {id = "weapon_ak74", name = "AK-74"},
    {id = "weapon_m4a1", name = "M4A1"},
    {id = "weapon_ar15", name = "AR-15"},
    {id = "weapon_sks", name = "SKS"},
    {id = "weapon_asval", name = "AS Val"},
    {id = "weapon_mp7", name = "HK MP7"},
    {id = "weapon_mp5", name = "HK MP5"},
    {id = "weapon_uzi", name = "Uzi"},
    {id = "weapon_spas12", name = "Franchi SPAS-12"},
    {id = "weapon_xm1014", name = "XM-1014"},
    {id = "weapon_remington870", name = "Remington 870"},
    {id = "weapon_svd", name = "SVD (with scope)"},
    {id = "weapon_osipr", name = "O.S.I.P.R. (Pulse Rifle)"},
}

RL.Secondary = {
    {id = "weapon_glock17", name = "Glock 17"},
    {id = "weapon_hk_usp", name = "HK USP"},
    {id = "weapon_m9beretta", name = "Beretta M9"},
    {id = "weapon_px4beretta", name = "Beretta PX4"},
    {id = "weapon_browninghp", name = "Browning Hi-Power"},
    {id = "weapon_cz75", name = "CZ 75"},
    {id = "weapon_deagle", name = "Desert Eagle"},
    {id = "weapon_revolver357", name = "Colt King Cobra (.357)"},
    {id = "weapon_revolver2", name = "Manurhin MR-96"},
}

RL.Medical = {
    {id = "weapon_bandage_sh", name = "Bandage"},
    {id = "weapon_tourniquet", name = "Tourniquet"},
    {id = "weapon_medkit_sh", name = "Medkit"},
    {id = "weapon_painkillers", name = "Painkillers"},
    {id = "weapon_morphine", name = "Morphine"},
    {id = "weapon_adrenaline", name = "Epinephrine"},
    {id = "weapon_splint", name = "Splint"},
    {id = "weapon_needle", name = "Decompression Needle"},
    {id = "weapon_betablock", name = "Beta-Blocker"},
    {id = "weapon_naloxone", name = "Naloxone"},
    {id = "weapon_mannitol", name = "Mannitol"},
}

-- Pick the same one again for another (up to max), up to RL.MaxExplosives in total.
RL.Explosives = {
    {id = "weapon_hg_hl2nade_tpik", name = "Combine Frag Grenade", max = 2},
    {id = "weapon_hg_grenade_tpik", name = "M67 Frag Grenade", max = 2},
    {id = "weapon_hg_grenade_incendiary_tpik", name = "AN M14 Incendiary", max = 1},
    {id = "weapon_hg_molotov_tpik", name = "Molotov Cocktail", max = 1},
    {id = "weapon_hg_flashbang_tpik", name = "Flashbang", max = 2},
    {id = "weapon_hg_smokenade_tpik", name = "Smoke Bomb", max = 2},
    {id = "weapon_hg_pipebomb_tpik", name = "Pipe-Bomb", max = 1},
    {id = "weapon_hg_slam", name = "SLAM", max = 1},
}

-- Body armor is always worn: there is no "none" for the vest.
-- Gordon's, the Combine's and the Metrocops' armor are not on these lists and are refused below even if they were.
RL.Vest = {
    {id = "vest4", name = "Assault Vest"},
    {id = "vest5", name = "6B13 Flora"},
    {id = "vest1", name = "Ballistic Vest"},
    {id = "vest3", name = "Kevlar IIIA Vest"},
    {id = "vest6", name = "PACA Soft Armor"},
    {id = "vest7", name = "UNTAR Vest"},
}
RL.Helmet = {
    {id = "", name = "None"},
    {id = "helmet1", name = "ACH Helmet III"},
    {id = "helmet7", name = "SSh-68 Helmet"},
}
RL.Face = {
    {id = "", name = "None"},
    {id = "mask1", name = "Ballistic Mask"},
    {id = "mask2", name = "M40 Gas Mask"},
    {id = "mask3", name = "Welding Mask"},
    {id = "nightvision1", name = "Night Vision"},
}

local FORBIDDEN = {"gordon", "hev", "cmb_", "metrocop", "ego_", "protovisor"}
function RL.Forbidden(id)
    id = string.lower(id or "")
    for _, word in ipairs(FORBIDDEN) do
        if string.find(id, word, 1, true) then return true end
    end
    return false
end

local function Index(list)
    local set = {}
    for _, item in ipairs(list) do set[item.id] = item end
    return set
end
for _, key in ipairs({"Classes", "Primary", "Secondary", "Medical", "Explosives", "Vest", "Helmet", "Face"}) do
    RL[key .. "Set"] = Index(RL[key])
end

-- Short text: c=medic;p=weapon_akm;s=weapon_glock17;m=a,b;e=a,a,b;v=vest4;h=helmet1;f=
function RL.Encode(lo)
    if not lo then return "" end
    return "c=" .. (lo.class or "rifleman") .. ";p=" .. (lo.primary or "") .. ";s=" .. (lo.secondary or "")
        .. ";m=" .. table.concat(lo.medical or {}, ",") .. ";e=" .. table.concat(lo.explosives or {}, ",") .. ";v=" .. (lo.vest or "") .. ";h=" .. (lo.helmet or "") .. ";f=" .. (lo.face or "")
end

local function Pick(set, id, fallback)
    if isstring(id) and set[id] and not RL.Forbidden(id) then return id end
    return fallback
end

-- Anything not on the lists is replaced by a safe choice. nil = no loadout.
function RL.Decode(str)
    if not isstring(str) or str == "" or #str > 600 then return nil end
    local raw = {}
    for key, value in string.gmatch(str, "(%a)=([^;]*)") do raw[key] = value end
    if not raw.c then return nil end

    local lo = {
        class = Pick(RL.ClassesSet, raw.c, "rifleman"),
        primary = Pick(RL.PrimarySet, raw.p, RL.Primary[1].id),
        secondary = Pick(RL.SecondarySet, raw.s, RL.Secondary[1].id),
        vest = Pick(RL.VestSet, raw.v, RL.Vest[1].id), -- always a vest
        helmet = Pick(RL.HelmetSet, raw.h, ""),
        face = Pick(RL.FaceSet, raw.f, ""),
        medical = {},
        explosives = {},
    }
    local seen = {}
    for id in string.gmatch(raw.m or "", "[^,]+") do
        if #lo.medical >= RL.MaxMedical then break end
        local item = RL.MedicalSet[id]
        if item and not seen[id] and (not item.class or item.class == lo.class) then
            seen[id] = true
            lo.medical[#lo.medical + 1] = id
        end
    end
    local counts = {}
    for id in string.gmatch(raw.e or "", "[^,]+") do
        if #lo.explosives >= RL.MaxExplosives then break end
        local item = RL.ExplosivesSet[id]
        if item and not RL.Forbidden(id) and (counts[id] or 0) < (item.max or 1) then
            counts[id] = (counts[id] or 0) + 1
            lo.explosives[#lo.explosives + 1] = id
        end
    end
    return lo
end

-- How many of this explosive the loadout carries.
function RL.Count(list, id)
    local n = 0
    for _, x in ipairs(list or {}) do if x == id then n = n + 1 end end
    return n
end

function RL.Default()
    return {class = "rifleman", primary = RL.Primary[1].id, secondary = RL.Secondary[1].id, medical = {"weapon_bandage_sh"}, explosives = {}, vest = RL.Vest[1].id, helmet = "", face = ""}
end

if SERVER then
    -- a short message as a thought, or a notification for players who turned thoughts off
    function hg.ChudThought(ply, msg, key, showTime)
        if not IsValid(ply) or not ply:IsPlayer() or ply:IsBot() then return end
        if ply:GetInfoNum("hg_newthoughts", 0) > 0 and ply.Thought then
            ply:Thought(msg, 1, key, showTime)
        elseif ply.Notify then
            ply:Notify(msg, 1, key, showTime)
        end
    end
end

if CLIENT then
    CreateClientConVar(RL.Convars[1], "", true, true, "Your CO-OP rebel loadout (main menu: Loadout > Rebel). Empty = random gear")
    CreateClientConVar(RL.Convars[2], "", true, true, "Your backup CO-OP rebel loadout, used when the first one's class is full")

    function RL.GetLocal(slot) return RL.Decode(GetConVar(RL.Convars[slot or 1]):GetString()) end
    function RL.SetLocal(lo, slot)
        local text = RL.Encode(lo)
        RunConsoleCommand(RL.Convars[slot or 1], text)
        if hg.LoadoutSync then hg.LoadoutSync.Send(RL.Convars[slot or 1], text) end
    end
    return
end

local function InCoop()
    return CurrentRound and CurrentRound() and CurrentRound().name == "coop"
end

-- slot 1 = main, 2 = backup. Without a slot: whichever one the class picking in sv_coop.lua settled on.
-- CO-OP only, nil anywhere else.
function RL.Get(ply, slot)
    if not IsValid(ply) or not ply:IsPlayer() or ply:IsBot() or not InCoop() then return nil end
    local name = RL.Convars[slot or ply.RebelLoadoutSlot or 1]
    return RL.Decode(hg.LoadoutSync and hg.LoadoutSync.Get(ply, name) or ply:GetInfo(name))
end

-- The class a player asked for, nil when they have no loadout.
function RL.WantedClass(ply, slot)
    local lo = RL.Get(ply, slot or 1)
    return lo and lo.class or nil
end

-- Shuffled, with the players who chose a class first, so a random pick cannot take their slot.
function RL.Order(players)
    local chose, rest = {}, {}
    for _, ply in RandomPairs(players) do
        if RL.WantedClass(ply) then chose[#chose + 1] = ply else rest[#rest + 1] = ply end
    end
    for _, ply in ipairs(rest) do chose[#chose + 1] = ply end
    return chose
end
