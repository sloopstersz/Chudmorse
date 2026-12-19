-- Chudmorse: Chud Shop Token + fakeout chances as ULX commands (superadmin and up).
-- Lives in ulx/modules/sh so ULX itself loads it. Every change is saved to
-- data/chudmorse/token_chances.json, so it stays after map changes and restarts.
--
--   ulx chudchance <item> <X>          normal chance, 1 in X per container (0 = back to default)
--   ulx chudchance_special <item> <X>  chance just for STEAM_0:0:565787271 (0 = same as normal)
--   ulx chudchances                    shows every chance
-- <item>: token, didicamel, piratetoken, chuddy, poop, jerry, skelle, car, or all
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

function ulx.chudchance(calling_ply, name, value)
    if CLIENT then return end
    local targets = Targets(name)
    if not targets then ULib.tsayError(calling_ply, "Unknown item '" .. name .. "'.", true) return end
    for _, item in ipairs(targets) do ChudSkins.SetChance(item.class, value, false) end

    local label = #targets > 1 and "every token/fakeout" or targets[1].name
    local shown = value >= 1 and Describe(value) or "default"
    ulx.fancyLogAdmin(calling_ply, true, "#A set the chance of #s to #s", label, shown)
end

function ulx.chudchance_special(calling_ply, name, value)
    if CLIENT then return end
    local targets = Targets(name)
    if not targets then ULib.tsayError(calling_ply, "Unknown item '" .. name .. "'.", true) return end
    for _, item in ipairs(targets) do ChudSkins.SetChance(item.class, value, true) end

    local label = #targets > 1 and "every token/fakeout" or targets[1].name
    local shown = value >= 1 and Describe(value) or "the same as normal"
    ulx.fancyLogAdmin(calling_ply, true, "#A set " .. SPECIAL_ID .. "'s chance of #s to #s", label, shown)
end

function ulx.chudchances(calling_ply)
    if CLIENT then return end
    if not ChudSkins or not ChudSkins.ChanceList then ULib.tsayError(calling_ply, "Chud skins are not loaded.", true) return end
    ULib.tsay(calling_ply, "Chud Shop Token chances (normal | " .. SPECIAL_ID .. "):")
    for _, item in ipairs(ChudSkins.ChanceList()) do
        local special = ChudSkins.GetSpecialChance(item.class)
        ULib.tsay(calling_ply, string.format("%s (%s): %s | %s", item.name, item.alias,
            Describe(ChudSkins.GetNormalChance(item.class)), special and Describe(special) or "same as normal"))
    end
end

local chance = ulx.command(CATEGORY, "ulx chudchance", ulx.chudchance, "!chudchance")
chance:addParam{type = ULib.cmds.StringArg, completes = ITEMS, hint = "item", ULib.cmds.restrictToCompletes}
chance:addParam{type = ULib.cmds.NumArg, min = 0, max = MAX, hint = "1 in X (0 = default)", ULib.cmds.round}
chance:defaultAccess(ULib.ACCESS_SUPERADMIN)
chance:help("Sets the Chud Shop Token / fakeout chance (1 in X per container). Saved.")

local special = ulx.command(CATEGORY, "ulx chudchance_special", ulx.chudchance_special, "!chudchance_special")
special:addParam{type = ULib.cmds.StringArg, completes = ITEMS, hint = "item", ULib.cmds.restrictToCompletes}
special:addParam{type = ULib.cmds.NumArg, min = 0, max = MAX, hint = "1 in X (0 = same as normal)", ULib.cmds.round}
special:defaultAccess(ULib.ACCESS_SUPERADMIN)
special:help("Sets the Chud Shop Token / fakeout chance for " .. SPECIAL_ID .. " only. 0 = same as normal. Saved.")

local list = ulx.command(CATEGORY, "ulx chudchances", ulx.chudchances, "!chudchances")
list:defaultAccess(ULib.ACCESS_SUPERADMIN)
list:help("Shows every Chud Shop Token / fakeout chance.")
