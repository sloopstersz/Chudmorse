if not ulx then return end

local CATEGORY_NAME = "Voting"

if SERVER then
    util.AddNetworkString("ulx_votemode")
end

local function voteModeDone(t)
    local results = t.results
    local winner
    local winnernum = 0
    for id, numvotes in pairs(results) do
        if numvotes > winnernum then
            winner = id
            winnernum = numvotes
        end
    end

    local str
    if not winner then
        str = "Vote results: No mode won because no one voted!"
    else
        local mode = zb.modes[t.options[winner]]
        if mode and mode.CanLaunch and mode:CanLaunch() then
            str = "Vote results: Mode '" .. t.options[winner] .. "' won. (" .. winnernum .. "/" .. t.voters .. ")"
            NextRound(t.options[winner])
        else
            str = "Vote results: Mode '" .. t.options[winner] .. "' cannot be launched."
        end
    end
    ULib.tsay(_, str)
    ulx.logString(str)
    Msg(str .. "\n")
end

function ulx.votemode(calling_ply, ...)
    calling_ply.CoolDownVote = calling_ply.CoolDownVote or 0
    if calling_ply.CoolDownVote > CurTime() then -- if calling_ply.CoolDownVote or 0 > CurTime() then Useless wtf
        ULib.tsayError(calling_ply, "Wait ".. ( math.Round( calling_ply.CoolDownVote - CurTime(), 1 ) ) .." before create a new vote", true)    
    return end
    calling_ply.CoolDownVote = CurTime() + 180

    local argv = {...}

    if ulx.voteInProgress then
        ULib.tsayError(calling_ply, "There is already a vote in progress. Please wait for the current one to end.", true)
        return
    end

    for i = 2, #argv do
        if ULib.findInTable(argv, argv[i], 1, i - 1) then
            ULib.tsayError(calling_ply, "Mode " .. argv[i] .. " was listed twice. Please try again")
            return
        end
    end

    for _, modeName in ipairs(argv) do
        local mode = zb.modes[modeName]
        if not (mode and mode.CanLaunch and mode:CanLaunch()) then
            ULib.tsayError(calling_ply, "Mode '" .. modeName .. "' cannot be launched.")
            return
        end
    end

    if #argv > 1 then
        ulx.doVote("Change mode to..", argv, voteModeDone, _, _, _, argv, calling_ply)
        ulx.fancyLogAdmin(calling_ply, "#A started a votemode with options" .. string.rep(" #s", #argv), ...)
    elseif #argv == 1 then
        ulx.doVote("Change mode to " .. argv[1] .. "?", {"Yes", "No"}, function(t)
            local yesVotes = t.results[1] or 0
            local noVotes = t.results[2] or 0
            if yesVotes > noVotes then
                voteModeDone({results = {[1] = yesVotes}, options = argv, voters = t.voters})
            else
                ULib.tsay(_, "Vote results: Mode change to '" .. argv[1] .. "' was rejected.")
                ulx.logString("Vote results: Mode change to '" .. argv[1] .. "' was rejected.")
                Msg("Vote results: Mode change to '" .. argv[1] .. "' was rejected.\n")
            end
        end, _, _, _, argv, calling_ply)
        ulx.fancyLogAdmin(calling_ply, "#A started a votemode for #s", argv[1])
    else
        ULib.tsayError(calling_ply, "You must provide at least one option for the vote.", true)
    end
end

local votemode = ulx.command(CATEGORY_NAME, "ulx votemode", ulx.votemode, "!votemode")
votemode:addParam{type = ULib.cmds.StringArg, completes = {"tdm", "gwars", "turfwars", "riot", "criresp", "defense", "hl2dm", "dm", "superfighters", "jailbird" }, hint = "mode", ULib.cmds.restrictToCompletes, ULib.cmds.takeRestOfLine, repeat_min = 1, repeat_max = 10}
votemode:defaultAccess(ULib.ACCESS_ADMIN)
votemode:help("Starts a public mode vote.")

-- Settings stay the way they were set, also after a restart (libraries/sv_settings_keep.lua)
local function Keep(var)
    if SERVER and zb.KeepSetting then zb.KeepSetting(var) end
end

-- Combine in CO-OP: full player-style organism on/off (modes/coop/sv_coop_combine.lua)
function ulx.combineorganism(calling_ply)
    local cvar = GetConVar("zb_coop_combine_organism")
    if not cvar then ULib.tsayError(calling_ply, "The CO-OP mode is not loaded.", true) return end
    local on = not cvar:GetBool()
    cvar:SetBool(on)
    Keep("zb_coop_combine_organism")
    ulx.fancyLogAdmin(calling_ply, "#A turned the NPC organism system #s", on and "on" or "off")
end

local combineorganism = ulx.command("CO-OP", "ulx combineorganism", ulx.combineorganism, "!combineorganism")
combineorganism:defaultAccess(ULib.ACCESS_ADMIN)
combineorganism:help("Toggles the player-style organism (bleeding, knockouts, broken limbs) for Combine and ordinary citizens in CO-OP.")

-- CO-OP: do story characters fight back against Gordon too? Off by default (modes/coop/sv_coop_story.lua)
function ulx.gordonselfdefense(calling_ply)
    local cvar = GetConVar("zb_coop_story_retaliate_gordon")
    if not cvar then ULib.tsayError(calling_ply, "The CO-OP mode is not loaded.", true) return end
    local on = not cvar:GetBool()
    cvar:SetBool(on)
    Keep("zb_coop_story_retaliate_gordon")
    ulx.fancyLogAdmin(calling_ply, "#A turned story character self-defense against Gordon #s", on and "on" or "off")
end

local gordonselfdefense = ulx.command("CO-OP", "ulx gordonselfdefense", ulx.gordonselfdefense, "!gordonselfdefense")
gordonselfdefense:defaultAccess(ULib.ACCESS_ADMIN)
gordonselfdefense:help("Toggles whether story characters defend themselves when Gordon attacks them in CO-OP.")

-- CO-OP: how much story characters put up with (modes/coop/sv_coop_story.lua)
function ulx.storyhits(calling_ply, hits)
    local cvar = GetConVar("zb_coop_story_hits")
    if not cvar then ULib.tsayError(calling_ply, "The CO-OP mode is not loaded.", true) return end
    cvar:SetInt(hits)
    Keep("zb_coop_story_hits")
    ulx.fancyLogAdmin(calling_ply, "#A set the hits it takes to anger a story character to #i", hits)
end

local storyhits = ulx.command("CO-OP", "ulx storyhits", ulx.storyhits, "!storyhits")
storyhits:addParam{type = ULib.cmds.NumArg, min = 1, max = 20, default = 3, hint = "hits", ULib.cmds.optional, ULib.cmds.round}
storyhits:defaultAccess(ULib.ACCESS_ADMIN)
storyhits:help("How many hits from one player it takes to anger a story character in CO-OP. Default 3.")

function ulx.storylaser(calling_ply, times)
    local cvar = GetConVar("zb_coop_story_laser_after")
    if not cvar then ULib.tsayError(calling_ply, "The CO-OP mode is not loaded.", true) return end
    cvar:SetInt(times)
    Keep("zb_coop_story_laser_after")
    if times == 0 then
        ulx.fancyLogAdmin(calling_ply, "#A turned the story character laser off")
    else
        ulx.fancyLogAdmin(calling_ply, "#A set story characters to use the laser on aggravation number #i", times)
    end
end

local storylaser = ulx.command("CO-OP", "ulx storylaser", ulx.storylaser, "!storylaser")
storylaser:addParam{type = ULib.cmds.NumArg, min = 0, max = 20, default = 3, hint = "aggravation number, 0 = off", ULib.cmds.optional, ULib.cmds.round}
storylaser:defaultAccess(ULib.ACCESS_ADMIN)
storylaser:help("Which aggravation of a story character gets the player lasered: 3 = the third, 1 = the first. 0 turns it off. Default 3.")

-- CO-OP, for everyone: move yourself on when you are stuck (modes/coop/sv_coop_story.lua)
function ulx.stuck(calling_ply)
    if not IsValid(calling_ply) then return end
    local unstick = hg and hg.CoopStory and hg.CoopStory.Unstick
    if not unstick then ULib.tsayError(calling_ply, "The CO-OP mode is not loaded.", true) return end
    local ok, text = unstick(calling_ply)
    if not ok then ULib.tsayError(calling_ply, text, true) return end
    ulx.fancyLogAdmin(calling_ply, "#A was stuck and skipped to #s", text)
end

local stuck = ulx.command("CO-OP", "ulx stuck", ulx.stuck, "!stuck")
stuck:defaultAccess(ULib.ACCESS_ALL)
stuck:help("Stuck or left behind in CO-OP? Takes you to the team, or to the next story point.")

-- The campaign itself (libraries/sv_coop_campaign.lua)
local function Campaign(name, help, access)
    ulx[name] = function(calling_ply, number)
        local commands = zb and zb.CoopCampaign and zb.CoopCampaign.Commands
        if not commands then ULib.tsayError(calling_ply, "The CO-OP mode is not loaded.", true) return end
        commands[name](calling_ply, number)
    end
    local cmd = ulx.command("CO-OP", "ulx " .. name, ulx[name], "!" .. name)
    cmd:defaultAccess(access)
    cmd:help(help)
    return cmd
end
Campaign("coopskip", "Vote to skip to the next CO-OP map. Needs half of the players.", ULib.ACCESS_ALL)
Campaign("coopnext", "Skips to the next CO-OP map right away.", ULib.ACCESS_ADMIN)
Campaign("coopreset", "Clears the saved CO-OP campaign. The next one starts from chapter 1.", ULib.ACCESS_ADMIN)
Campaign("freeman", "Makes a player Gordon Freeman in CO-OP. Dead, or no round running: on the next CO-OP map.", ULib.ACCESS_ADMIN)
    :addParam{type = ULib.cmds.PlayerArg}
Campaign("clearmaps", "Forgets which CO-OP maps were completed.", ULib.ACCESS_ADMIN)
Campaign("coopstart", "Starts the CO-OP campaign at a chapter.", ULib.ACCESS_ADMIN)
    :addParam{type = ULib.cmds.NumArg, min = 1, max = 20, default = 1, hint = "chapter", ULib.cmds.optional, ULib.cmds.round}

-- Every other CO-OP setting. {command, console variable, what it is, default, lowest, highest}; no default = on/off switch
local COOP_SETTINGS = {
    {"combineaccuracy", "zb_combine_accuracy", "Combine accuracy in percent (100 = never misses its aim, 0 = very bad)", 35, 0, 100},
    {"storypercent", "zb_coop_story_percent", "percent of living players needed at a story point", 50, 1, 100},
    {"storywait", "zb_coop_story_wait", "seconds a story point waits for more players before it goes on anyway (0 = no limit)", 20, 0, 300},
    {"exitpercent", "zb_coop_wait_percent", "percent of living players needed at the exit", 50, 1, 100},
    {"exittime", "zb_coop_exit_time", "seconds on the exit countdown", 30, 5, 300},
    {"coopwait", "zb_coop_wait_for_all", "waiting for the team (2 = story points and exits, 1 = exits, 0 = off)", 2, 0, 2},
    {"stuckcooldown", "zb_coop_stuck_cooldown", "seconds between uses of !stuck", 60, 0, 600},
    {"featuredchance", "zb_featured_chance", "percent chance of the featured CO-OP card in the map vote", 50, 0, 100},
    {"storygundamage", "zb_coop_story_shot_damage", "damage per bullet when a story character shoots back", 16, 0, 200},
    {"storymovedamage", "zb_coop_story_move_damage", "damage of a story character's martial arts move", 40, 0, 200},
    {"maxpossess", "zb_coop_maxpossesses", "NPCs a dead player may take over per round", 3, 1, 100},
    {"storydefense", "zb_coop_story_retaliate", "story characters fighting back"},
    {"combinegetup", "zb_combine_getup", "Combine soldiers and Metrocops getting back up after being knocked down"},
    {"npcorganism", "zb_npc_organism", "the organism system for human NPCs outside CO-OP"},
    {"gordonspeak", "hg_gordon_speak", "Gordon speaking (voice chat, text chat and phrases)"},
    {"holddoors", "zb_coop_hold_doors", "doors staying open until the team is through"},
    {"mapevents", "zb_coop_map_transition", "map events for arriving from the previous map"},
    {"npcpossess", "zb_coop_rts", "dead players taking over NPCs"},
    {"combinepossess", "zb_coop_rts_cmb", "dead players taking over Combine"},
    {"zombiepossess", "zb_coop_rts_zmb", "dead players taking over zombies (unfinished)"},
    {"autonextmap", "zb_coop_autochangelevel", "automatic change to the next map"},
}

for _, s in ipairs(COOP_SETTINGS) do
    local name, var, what, default, low, high = s[1], s[2], s[3], s[4], s[5], s[6]
    ulx[name] = function(calling_ply, value)
        local cvar = GetConVar(var)
        if not cvar then ULib.tsayError(calling_ply, "The CO-OP mode is not loaded.", true) return end
        if default then
            cvar:SetInt(value)
            Keep(var)
            ulx.fancyLogAdmin(calling_ply, "#A set " .. what .. " to #i", value)
        else
            local on = not cvar:GetBool()
            cvar:SetBool(on)
            Keep(var)
            ulx.fancyLogAdmin(calling_ply, "#A turned " .. what .. " #s", on and "on" or "off")
        end
    end
    local cmd = ulx.command("CO-OP", "ulx " .. name, ulx[name], "!" .. name)
    if default then
        cmd:addParam{type = ULib.cmds.NumArg, min = low, max = high, default = default, hint = "number", ULib.cmds.optional, ULib.cmds.round}
        cmd:help("Sets " .. what .. ". Without a number: " .. default .. ".")
    else
        cmd:help("Switches on or off: " .. what .. ".")
    end
    cmd:defaultAccess(ULib.ACCESS_ADMIN)
end

-- Changes made in the server console are kept too.
if SERVER then
    hook.Add("InitPostEntity", "Coop_KeepSettings", function()
        if not zb.WatchSetting then return end
        for _, s in ipairs(COOP_SETTINGS) do zb.WatchSetting(s[2]) end
        for _, var in ipairs({"zb_coop_story_hits", "zb_coop_story_laser_after", "zb_coop_combine_organism", "zb_coop_story_retaliate_gordon"}) do zb.WatchSetting(var) end
    end)
end

-- For finding out why a map stopped.
function ulx.coopreport(calling_ply)
    local S = hg and hg.CoopStory
    if not S or not S.Report or not zb.CoopCampaign.IsActive() then ULib.tsayError(calling_ply, "That only works during a CO-OP round.", true) return end
    local name = S.Report()
    ulx.fancyLogAdmin(calling_ply, true, "#A saved a CO-OP report to #s", name)
end

local coopreport = ulx.command("CO-OP", "ulx coopreport", ulx.coopreport, "!coopreport")
coopreport:defaultAccess(ULib.ACCESS_ADMIN)
coopreport:help("Use it when the story has stopped: saves what the map is waiting for to data/coop_report.txt on the server.")

-- Everyone may look.
function ulx.coopsettings(calling_ply)
    local list = {
        {"storyhits", "zb_coop_story_hits", "hits that anger a story character", 3},
        {"storylaser", "zb_coop_story_laser_after", "which aggravation is the laser (0 = off)", 3},
        {"combineorganism", "zb_coop_combine_organism", "NPC organisms"},
        {"gordonselfdefense", "zb_coop_story_retaliate_gordon", "story characters fighting back against Gordon"},
    }
    table.Add(list, COOP_SETTINGS)
    ULib.console(calling_ply, "CO-OP settings:")
    for _, s in ipairs(list) do
        local cvar = GetConVar(s[2])
        if cvar then
            ULib.console(calling_ply, "  !" .. s[1] .. " = " .. (s[4] and tostring(cvar:GetInt()) or cvar:GetBool() and "on" or "off") .. "   (" .. s[3] .. ")")
        end
    end
    if IsValid(calling_ply) then ULib.tsay(calling_ply, "The CO-OP settings are in your console.", true) end
end

local coopsettings = ulx.command("CO-OP", "ulx coopsettings", ulx.coopsettings, "!coopsettings")
coopsettings:defaultAccess(ULib.ACCESS_ALL)
coopsettings:help("Lists all CO-OP settings and their commands in your console.")

-- These belong to the "user" group. ULib only hands a command out the first time it sees it, and the rank copy from
-- the other server can take it away again, so make sure.
if SERVER then
    local FOR_USERS = {"ulx stuck", "ulx coopskip", "ulx coopsettings"}
    local function Grant()
        local ucl = ULib.ucl
        local group = ucl and ucl.groups and ucl.groups[ULib.ACCESS_ALL or "user"]
        if not group or not ucl.groupAllow then return end
        for _, access in ipairs(FOR_USERS) do
            if not table.HasValue(group.allow or {}, access) and not (group.allow or {})[access] then
                ucl.groupAllow(ULib.ACCESS_ALL or "user", access)
            end
        end
    end
    timer.Simple(5, Grant)
    timer.Create("Coop_UserCommands", 60, 0, Grant)
end

if SERVER then ulx.convar("votemodeSuccessratio", "0.5", _, ULib.ACCESS_ADMIN) end
if SERVER then ulx.convar("votemodeMinvotes", "3", _, ULib.ACCESS_ADMIN) end