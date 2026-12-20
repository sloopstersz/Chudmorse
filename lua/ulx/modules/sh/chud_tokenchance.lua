-- Chudmorse: Chud Shop Token + fakeout chances as ULX commands (superadmin and up).
-- Lives in ulx/modules/sh so ULX itself loads it. Every change is saved to
-- data/chudmorse/token_chances.json, so it stays after map changes and restarts.
--
--   ulx chudchance <item> <X>                  normal chance, 1 in X per container (0 = back to default)
--   ulx chudchance_player <player> <item> <X>  one player's own chance (0 = same as normal)
--   ulx chudchance_playerreset <player>        clears all of a player's own chances
--   ulx chudchance_special <item> <X>          shortcut for STEAM_0:0:565787271 (0 = same as normal)
--   ulx chudchances                            shows every chance
-- <item>: token, didicamel, piratetoken, chuddy, poop, jerry, skelle, car, or all
-- <player>: an online player's name, or any SteamID (STEAM_0:x:y or SteamID64) for offline players
if not ulx then return end

local CATEGORY = "Chud Shop Token"
local SPECIAL_ID = "STEAM_0:0:565787271"
local MAX = 1000000
local ITEMS = {"all", "token", "didicamel", "piratetoken", "chuddy", "poop", "jerry", "skelle", "car"}

local function Targets(name)
    if not ChudSkins or not ChudSkins.ChanceList then return nil end
    if string.lower(name) == "all" then return ChudSkins.ChanceList() end
    local _, item = ChudSkins.ResolveChanceItem(name)
    return item and {item} or nil
end

local function Describe(value) return "1 in " .. string.Comma(value) end

local function NameFor(steamid)
    local online = player.GetBySteamID(steamid)
    return IsValid(online) and (online:Nick() .. " (" .. steamid .. ")") or steamid
end

-- name / SteamID / SteamID64 -> steamid, label   (or nil, error)
local function ResolvePlayer(calling_ply, text)
    text = string.Trim(text or "")
    local upper = string.upper(text)
    if string.match(upper, "^STEAM_%d:%d:%d+$") then
        return upper, NameFor(upper)
    end
    if string.match(text, "^7656119%d+$") then
        local sid = util.SteamIDFrom64(text)
        if sid and sid ~= "STEAM_0:0:0" then return sid, NameFor(sid) end
    end
    local ply, err = ULib.getUser(text, true, calling_ply)
    if not IsValid(ply) then return nil, err or ("No player matches '" .. text .. "'.") end
    return ply:SteamID(), NameFor(ply:SteamID())
end

local function SetForPlayer(calling_ply, steamid, label, name, value)
    local targets = Targets(name)
    if not targets then ULib.tsayError(calling_ply, "Unknown item '" .. name .. "'.", true) return end
    for _, item in ipairs(targets) do ChudSkins.SetPlayerChance(steamid, item.class, value) end

    local what = #targets > 1 and "every token/fakeout" or targets[1].name
    local shown = value >= 1 and Describe(value) or "the same as normal"
    ulx.fancyLogAdmin(calling_ply, true, "#A set #s's chance of #s to #s", label, what, shown)
end

function ulx.chudchance(calling_ply, name, value)
    if CLIENT then return end
    local targets = Targets(name)
    if not targets then ULib.tsayError(calling_ply, "Unknown item '" .. name .. "'.", true) return end
    for _, item in ipairs(targets) do ChudSkins.SetChance(item.class, value) end

    local label = #targets > 1 and "every token/fakeout" or targets[1].name
    local shown = value >= 1 and Describe(value) or "default"
    ulx.fancyLogAdmin(calling_ply, true, "#A set the chance of #s to #s", label, shown)
end

function ulx.chudchance_player(calling_ply, who, name, value)
    if CLIENT then return end
    local steamid, label = ResolvePlayer(calling_ply, who)
    if not steamid then ULib.tsayError(calling_ply, label, true) return end
    SetForPlayer(calling_ply, steamid, label, name, value)
end

function ulx.chudchance_playerreset(calling_ply, who)
    if CLIENT then return end
    local steamid, label = ResolvePlayer(calling_ply, who)
    if not steamid then ULib.tsayError(calling_ply, label, true) return end
    ChudSkins.ClearPlayerChances(steamid)
    ulx.fancyLogAdmin(calling_ply, true, "#A put #s back on the normal chances", label)
end

function ulx.chudchance_special(calling_ply, name, value)
    if CLIENT then return end
    SetForPlayer(calling_ply, SPECIAL_ID, NameFor(SPECIAL_ID), name, value)
end

function ulx.chudchances(calling_ply)
    if CLIENT then return end
    if not ChudSkins or not ChudSkins.ChanceList then ULib.tsayError(calling_ply, "Chud skins are not loaded.", true) return end
    local list = ChudSkins.ChanceList()
    ULib.tsay(calling_ply, "Chud Shop Token chances (normal):")
    for _, item in ipairs(list) do
        ULib.tsay(calling_ply, string.format("  %s (%s): %s", item.name, item.alias, Describe(ChudSkins.GetNormalChance(item.class))))
    end
    local any = false
    for steamid, own in SortedPairs(ChudSkins.GetPlayerChances()) do
        any = true
        local parts = {}
        for _, item in ipairs(list) do
            if own[item.class] then parts[#parts + 1] = item.alias .. " " .. Describe(own[item.class]) end
        end
        ULib.tsay(calling_ply, "  " .. NameFor(steamid) .. ": " .. table.concat(parts, ", ") .. " (rest normal)")
    end
    if not any then ULib.tsay(calling_ply, "No players have their own chances.") end
end

local chance = ulx.command(CATEGORY, "ulx chudchance", ulx.chudchance, "!chudchance")
chance:addParam{type = ULib.cmds.StringArg, completes = ITEMS, hint = "item", ULib.cmds.restrictToCompletes}
chance:addParam{type = ULib.cmds.NumArg, min = 0, max = MAX, hint = "1 in X (0 = default)", ULib.cmds.round}
chance:defaultAccess(ULib.ACCESS_SUPERADMIN)
chance:help("Sets the Chud Shop Token / fakeout chance (1 in X per container). Saved.")

local perPlayer = ulx.command(CATEGORY, "ulx chudchance_player", ulx.chudchance_player, "!chudchance_player")
perPlayer:addParam{type = ULib.cmds.StringArg, hint = "player name or SteamID"}
perPlayer:addParam{type = ULib.cmds.StringArg, completes = ITEMS, hint = "item", ULib.cmds.restrictToCompletes}
perPlayer:addParam{type = ULib.cmds.NumArg, min = 0, max = MAX, hint = "1 in X (0 = same as normal)", ULib.cmds.round}
perPlayer:defaultAccess(ULib.ACCESS_SUPERADMIN)
perPlayer:help("Sets one player's own Chud Shop Token / fakeout chance. Works with offline SteamIDs. Saved.")

local reset = ulx.command(CATEGORY, "ulx chudchance_playerreset", ulx.chudchance_playerreset, "!chudchance_playerreset")
reset:addParam{type = ULib.cmds.StringArg, hint = "player name or SteamID"}
reset:defaultAccess(ULib.ACCESS_SUPERADMIN)
reset:help("Puts a player back on the normal Chud Shop Token / fakeout chances.")

local special = ulx.command(CATEGORY, "ulx chudchance_special", ulx.chudchance_special, "!chudchance_special")
special:addParam{type = ULib.cmds.StringArg, completes = ITEMS, hint = "item", ULib.cmds.restrictToCompletes}
special:addParam{type = ULib.cmds.NumArg, min = 0, max = MAX, hint = "1 in X (0 = same as normal)", ULib.cmds.round}
special:defaultAccess(ULib.ACCESS_SUPERADMIN)
special:help("Sets the Chud Shop Token / fakeout chance for " .. SPECIAL_ID .. " only. 0 = same as normal. Saved.")

local list = ulx.command(CATEGORY, "ulx chudchances", ulx.chudchances, "!chudchances")
list:defaultAccess(ULib.ACCESS_SUPERADMIN)
list:help("Shows every Chud Shop Token / fakeout chance, including per-player ones.")
