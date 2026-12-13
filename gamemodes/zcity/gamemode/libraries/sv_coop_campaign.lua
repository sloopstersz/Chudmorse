--;; ===================================
--;; Chudmorse CO-OP campaign controller (server)
--;; Knows the Half-Life 2 map order, decides where each map leads, runs the
--;; end-of-chapter vote and supplies the featured card in the map vote.
--;; ===================================
zb = zb or {}
hg = hg or {}
zb.CoopCampaign = zb.CoopCampaign or {}
local C = zb.CoopCampaign

util.AddNetworkString("coop_chapter_vote")
util.AddNetworkString("coop_chapter_tally")
util.AddNetworkString("coop_chapter_result")
util.AddNetworkString("coop_chapter_cast")

local CATCHUP_TIME = 60   -- zb_coop_wait_for_all 0: seconds the rest get once somebody reaches the end of a map
local VOTE_TIME    = 20   -- chapter vote length
local VOTE_DELAY   = 6    -- pause between the end of a map and the chapter vote
local NEXT_DELAY   = 10   -- countdown to the next map once everybody is through

C.Chapters = {
    {name = "Point Insertion",       maps = {"d1_trainstation_01", "d1_trainstation_02", "d1_trainstation_03", "d1_trainstation_04"}},
    {name = "\"A Red Letter Day\"",      maps = {"d1_trainstation_05", "d1_trainstation_06"}},
    {name = "Route Kanal",           maps = {"d1_canals_01", "d1_canals_01a", "d1_canals_02", "d1_canals_03", "d1_canals_05"}},
    {name = "Water Hazard",          maps = {"d1_canals_06", "d1_canals_07", "d1_canals_08", "d1_canals_09", "d1_canals_10", "d1_canals_11", "d1_canals_12", "d1_canals_13"}},
    {name = "Black Mesa East",       maps = {"d1_eli_01", "d1_eli_02"}},
    -- d1_town_02 and d2_coast_07 are each visited twice.
    {name = "\"We Don't Go To Ravenholm\"", maps = {"d1_town_01", "d1_town_01a", "d1_town_02", "d1_town_03", "d1_town_02", "d1_town_02a", "d1_town_04", "d1_town_05"}},
    {name = "Highway 17",            maps = {"d2_coast_01", "d2_coast_03", "d2_coast_04", "d2_coast_05", "d2_coast_07", "d2_coast_08", "d2_coast_07"}},
    {name = "Sandtraps",             maps = {"d2_coast_09", "d2_coast_10", "d2_coast_11", "d2_coast_12"}},
    {name = "Nova Prospekt",         maps = {"d2_prison_01", "d2_prison_02", "d2_prison_03", "d2_prison_04", "d2_prison_05"}},
    {name = "Entanglement",          maps = {"d2_prison_06", "d2_prison_07", "d2_prison_08", "d3_c17_01"}},
    {name = "Anticitizen One",       maps = {"d3_c17_02", "d3_c17_03", "d3_c17_04", "d3_c17_05", "d3_c17_06a", "d3_c17_06b", "d3_c17_07", "d3_c17_08"}},
    {name = "\"Follow Freeman!\"",   maps = {"d3_c17_09", "d3_c17_10a", "d3_c17_10b", "d3_c17_11", "d3_c17_12", "d3_c17_12b", "d3_c17_13"}},
    {name = "Our Benefactors",       maps = {"d3_citadel_01", "d3_citadel_02", "d3_citadel_03", "d3_citadel_04", "d3_citadel_05"}},
    {name = "Dark Energy",           maps = {"d3_breen_01"}},
}

-- Flat list: C.Sequence[i] = {map, chapter, last (of chapter), revisit}
C.Sequence = {}
C.FirstIndex = {}
for chapter, info in ipairs(C.Chapters) do
    info.first = #C.Sequence + 1
    for i, map in ipairs(info.maps) do
        local index = #C.Sequence + 1
        C.Sequence[index] = {map = map, chapter = chapter, last = i == #info.maps, revisit = C.FirstIndex[map] ~= nil}
        C.FirstIndex[map] = C.FirstIndex[map] or index
    end
end

-- TESTING: default is 100 so the card always shows. Put it back to "50" before going live.
local featuredChance = CreateConVar("zb_featured_chance", "100", FCVAR_ARCHIVE, "Percent chance for the featured gamemode card to show up in a map vote", 0, 100)

-- 2 = enough living survivors have to reach story points and exits, 1 = exits only,
-- 0 = the first one counts and the rest get a countdown at the exit
local waitForAll = CreateConVar("zb_coop_wait_for_all", "2", FCVAR_ARCHIVE + FCVAR_NOTIFY, "CO-OP: wait until enough players got there. 2 = story points and exits, 1 = exits only, 0 = off", 0, 2)
function C.WaitForAll(level) return waitForAll:GetFloat() >= level end

local exitTime = CreateConVar("zb_coop_exit_time", "30", FCVAR_ARCHIVE + FCVAR_NOTIFY, "CO-OP: seconds on the countdown that starts when enough players went through the exit", 5, 300)

-- How many are enough. The rest are brought along.
local waitPercent = CreateConVar("zb_coop_wait_percent", "50", FCVAR_ARCHIVE + FCVAR_NOTIFY, "CO-OP: percent of the living players that must go through the exit to start its countdown", 1, 100)
local storyPercent = CreateConVar("zb_coop_story_percent", "50", FCVAR_ARCHIVE + FCVAR_NOTIFY, "CO-OP: percent of the living players that must reach a story point", 1, 100)

-- The default was 70. A server may have saved that, so replace it once. Whatever an admin sets later stays.
hook.Add("InitPostEntity", "Coop_StoryPercent", function()
    timer.Simple(5, function()
        if file.Exists("coop_persistence/story50.txt", "DATA") then return end
        file.Write("coop_persistence/story50.txt", "done")
        if storyPercent:GetInt() == 70 then storyPercent:SetInt(50) end
    end)
end)

-- However few come: this long after the first one got there it goes on.
local storyWait = CreateConVar("zb_coop_story_wait", "20", FCVAR_ARCHIVE + FCVAR_NOTIFY, "CO-OP: seconds a story point waits for more players before it goes on anyway (0 = no limit)", 0, 300)
function C.StoryWait() return storyWait:GetFloat() end
function C.StoryNeeds(total) return math.max(math.ceil(total * storyPercent:GetFloat() / 100 - 0.001), 1) end

-- The wait above only starts counting once this many are there. Below it, the point just waits for the team.
local storyTimerPercent = CreateConVar("zb_coop_story_timer_percent", "35", FCVAR_ARCHIVE + FCVAR_NOTIFY, "CO-OP: percent of the living players that must be at a story point before its timer starts", 1, 100)
function C.StoryTimerNeeds(total) return math.max(math.ceil(total * storyTimerPercent:GetFloat() / 100 - 0.001), 1) end

function C.Enough(here, total, story)
    return here > 0 and here * 100 >= total * (story and storyPercent or waitPercent):GetFloat()
end

--;; ---------- saved progress ----------
local PROGRESS_FILE = "coop_persistence/progress.json"
file.CreateDir("coop_persistence")

local function ReadProgress()
    return util.JSONToTable(file.Read(PROGRESS_FILE, "DATA") or "") or {}
end

local function WriteProgress(tbl)
    tbl.time = os.time()
    file.Write(PROGRESS_FILE, util.TableToJSON(tbl, true))
end

-- Some servers carry edited copies of the campaign with a "d" on the end (d1_trainstation_01d or
-- d1_trainstation_01_d). Those are used whenever they exist; everything else in the CO-OP code
-- keeps working with the original name.
local VARIANTS = {"d", "_d"}

-- d1_canals_01d -> d1_canals_01. Names that are not campaign maps come back unchanged.
local function BaseName(map)
    map = string.lower(map or "")
    if C.FirstIndex[map] then return map end
    for _, suffix in ipairs(VARIANTS) do
        local base = string.sub(map, 1, -#suffix - 1)
        if string.sub(map, -#suffix) == suffix and C.FirstIndex[base] then return base end
    end
    return map
end

-- The file to actually load: the "d" copy first, then the original.
local function FileName(map)
    map = BaseName(map)
    if C.FirstIndex[map] then
        for _, suffix in ipairs(VARIANTS) do
            if file.Exists("maps/" .. map .. suffix .. ".bsp", "GAME") then return map .. suffix end
        end
    end
    return map
end
C.FileName = FileName

local function ChapterTitle(n)
    return "Chapter " .. n .. ": " .. C.Chapters[n].name
end

-- "Save & quit": everyone's gear is kept apart from the session file, which normal maps wipe.
local GEAR_FILE = "coop_persistence/campaign_save.json"
local SESSION_FILE = "coop_persistence/session_data.json"

local function SaveGear(index)
    local gear = hg.CoopPersistence and hg.CoopPersistence.PendingSave or {}
    file.Write(GEAR_FILE, util.TableToJSON({index = index, players = gear}, true))
end

local function ReadGear(index)
    local save = util.JSONToTable(file.Read(GEAR_FILE, "DATA") or "")
    if istable(save) and tonumber(save.index) == index and istable(save.players) and next(save.players) then return save.players end
end

local function MapInstalled(map)
    return isstring(map) and map ~= "" and file.Exists("maps/" .. FileName(map) .. ".bsp", "GAME")
end
C.MapInstalled = MapInstalled

local function CurrentMap()
    return BaseName(game.GetMap())
end
C.MapName = CurrentMap

function C.IsCampaignMap(map)
    return C.FirstIndex[BaseName(map or game.GetMap())] ~= nil
end

-- Where in the campaign this map load is. Saved progress tells the two visits of a map apart.
do
    local cur, saved = CurrentMap(), ReadProgress()
    local entry = C.Sequence[tonumber(saved.index) or 0]
    C.LastGordon = saved.lastGordon -- the Gordon who died on the map before: somebody else's turn
    if entry and entry.map == cur and os.time() - (tonumber(saved.time) or 0) < 1800 then
        C.Index = tonumber(saved.index)
        C.Arrival = saved.arrival
        -- Loading a saved campaign: hand the stored gear to the persistence code before it reads its file.
        local gear = saved.restore and ReadGear(C.Index)
        if gear then file.Write(SESSION_FILE, util.TableToJSON(gear, true)) end
    else
        C.Index = C.FirstIndex[cur]
        C.Arrival = nil
    end
end

function C.Entry() return C.Index and C.Sequence[C.Index] end
function C.IsRevisit() local e = C.Entry() return e and e.revisit or false end

-- Plain citizens without gear, until the last map of chapter 2 hands out the loadouts.
local FIRST_GEAR = C.FirstIndex["d1_trainstation_06"]
function C.IsCitizenMap()
    return C.Index ~= nil and C.Index < FIRST_GEAR
end

-- No looting in all of chapters 1 and 2.
function C.IsLootingOff()
    local e = C.Entry()
    return e ~= nil and e.chapter <= 2
end

function C.NextMap()
    if C.Index then
        local nextEntry = C.Sequence[C.Index + 1]
        return nextEntry and nextEntry.map or nil
    end
    return hg.NextMap ~= "" and hg.NextMap or nil
end

-- Maps outside the Half-Life 2 list count as one chapter each.
function C.IsChapterEnd()
    local e = C.Entry()
    return not e or e.last
end

--;; ---------- who counts as a survivor ----------
local ENEMY = {Combine = true, Metrocop = true, headcrabzombie = true}

function C.IsFriendly(ply)
    return IsValid(ply) and ply:IsPlayer() and ply:Alive() and ply:Team() ~= TEAM_SPECTATOR and not ENEMY[ply.PlayerClassName or ""]
end

function C.IsActive()
    local round = CurrentRound and CurrentRound()
    return round and round.name == "coop" or false
end

local function Say(text)
    PrintMessage(HUD_PRINTTALK, "[CO-OP] " .. text)
end

--;; ---------- reaching the end of a map ----------
-- The countdown on everybody's screen (cl_coop.lua). 0 takes it away.
local function ShowCountdown(seconds)
    SetGlobalFloat("coop_exit_at", seconds > 0 and CurTime() + seconds or 0)
end

local function ShowThrough(through, total)
    SetGlobalInt("coop_exit_through", through)
    SetGlobalInt("coop_exit_total", total)
end

local function StartExitTimer(seconds)
    if timer.Exists("Coop_Catchup") then return end
    ShowCountdown(seconds)
    timer.Create("Coop_Catchup", seconds, 1, C.FinishAll)
    Say("The next level starts in " .. math.Round(seconds) .. " seconds. Anyone not at the exit by then is brought along.")
end

C.Spawned = C.Spawned or {}
C.Finished = C.Finished or {} -- through the exit on this map

function C.ResetRound()
    hg.MapCompleted = false
    C.Spawned = {}
    C.Finished = {}
    for _, ply in player.Iterator() do ply.CoopThrough = nil end
    C.SkipVotes = {}
    C.ArrivalNext = nil
    timer.Remove("Coop_Catchup")
    ShowCountdown(0)
    ShowThrough(0, 0)
end

local function TakeOut(ply)
    if ply:InVehicle() then ply:ExitVehicle() end
    if hg.CoopPersistence and hg.CoopPersistence.SavePlayerData then
        hg.CoopPersistence.SavePlayerData(ply)
    end
    C.Spawned[ply:SteamID()] = true
    C.Finished[ply:SteamID()] = true
    ply.CoopThrough = true
    ply:KillSilent()
end

-- Through the exit on this map. The flag on the player keeps bots apart (they all share the SteamID "BOT");
-- C.Finished covers a human who rejoined after going through.
function C.IsThrough(ply)
    if ply.CoopThrough then return true end
    return not ply:IsBot() and C.Finished[ply:SteamID()] == true
end

-- Everyone still alive is carried along with their gear.
function C.FinishAll()
    timer.Remove("Coop_Catchup")
    if not C.IsActive() or zb.ROUND_STATE ~= 1 or C.Advancing then return end
    hg.MapCompleted = true
    for _, ply in player.Iterator() do
        if C.IsFriendly(ply) then TakeOut(ply) end
    end
end

-- Enough players through the exit: start the countdown. Whoever is left when it ends is taken along,
-- gear included. Also asked once a second, because someone dying or leaving changes the numbers.
function C.CheckExit()
    if not hg.MapCompleted or not C.WaitForAll(1) or not C.IsActive() or zb.ROUND_STATE ~= 1 or C.Advancing then return false end
    local through, left = 0, 0
    for _, ply in player.Iterator() do
        -- Through first: KillSilent does not always read as dead on the same tick, so the one who just
        -- went through would otherwise still count as left behind and the count is always one short.
        if C.IsThrough(ply) then
            through = through + 1
        elseif C.IsFriendly(ply) then
            left = left + 1
        end
    end
    ShowThrough(through, through + left)
    if left == 0 or not C.Enough(through, through + left) then return false end
    StartExitTimer(exitTime:GetFloat())
    return true
end

-- The once-a-second check promised above: a death, a disconnect or a possession changes the numbers
-- without anyone touching the exit.
timer.Create("Coop_CheckExit", 1, 0, function()
    if hg.MapCompleted and not timer.Exists("Coop_Catchup") then C.CheckExit() end
end)

-- ent = the coop_mapend brush that was touched
function C.PlayerFinished(ply, ent)
    if not C.IsActive() or zb.ROUND_STATE ~= 1 or C.Advancing or not C.IsFriendly(ply) then return end
    if C.IsThrough(ply) then return end -- Touch fires again before the death has registered

    if not C.ArrivalNext and isstring(ent.landmark) and ent.landmark ~= "" then
        for _, mark in ipairs(ents.FindByClass("info_landmark")) do
            if string.lower(mark:GetName()) == string.lower(ent.landmark) then
                local off = ply:GetPos() - mark:GetPos()
                C.ArrivalNext = {landmark = ent.landmark, x = off.x, y = off.y, z = off.z}
                break
            end
        end
    end

    local first = not hg.MapCompleted
    hg.MapCompleted = true
    if not C.Index then hg.NextMap = ent.map or "" end
    local name = ply:Nick()
    TakeOut(ply)

    local left = {}
    for _, other in player.Iterator() do
        if C.IsFriendly(other) and not C.IsThrough(other) then left[#left + 1] = other:Nick() end
    end
    if #left == 0 then return end

    if C.WaitForAll(1) then
        if not C.CheckExit() then
            Say(name .. " reached the exit. Not there yet: " .. table.concat(left, ", ") .. ".")
        end
    elseif first then
        StartExitTimer(CATCHUP_TIME)
    end
end

--;; ---------- Gordon ----------
-- C.GordonID = who plays Gordon on this map. The map goes on without him when he dies.
function C.FallenGordon()
    local saved = hg.CoopPersistence and hg.CoopPersistence.PendingSave or {}
    local own = C.GordonID and saved[C.GordonID]
    if own and own.PlayerClass == "Gordon" then return end -- he made it
    return C.GordonID
end

-- An admin asked for somebody ("ulx freeman"). Kept in a file because it has to survive the map change.
local WANTED_FILE = "coop_persistence/next_gordon.json"
local function TakeWanted()
    local wanted = util.JSONToTable(file.Read(WANTED_FILE, "DATA") or "")
    if not wanted then return end
    if os.time() - (tonumber(wanted.time) or 0) > 7200 then file.Delete(WANTED_FILE) return end
    for _, ply in player.Iterator() do
        if ply:SteamID() == wanted.id and ply:Alive() and ply:Team() ~= TEAM_SPECTATOR then
            file.Delete(WANTED_FILE)
            return ply
        end
    end
end

-- Gordon died or the round was lost: the next Gordon is somebody else. In a file, so that a map change, a map
-- restart or old saved gear does not bring him back.
local FALLEN_FILE = "coop_persistence/fallen_gordon.txt"
local function SetFallen(id)
    if id then file.Write(FALLEN_FILE, id) else file.Delete(FALLEN_FILE) end
end

hook.Add("ZB_EndRound", "Coop_GordonLost", function()
    if C.IsActive() and C.GordonID and not hg.MapCompleted and not C.Advancing then SetFallen(C.GordonID) end
end)

-- Returns the player and whether he is new to the job.
function C.PickGordon()
    local survived, id = hg.CoopPersistence.HasSurvivedGordon()
    C.SwapTo = nil
    local fallen = file.Read(FALLEN_FILE, "DATA")
    if fallen == "" then fallen = nil end
    if survived and id == fallen then survived, id = false, nil end
    local wanted = TakeWanted()
    if wanted then
        SetFallen(nil)
        C.GordonID = wanted:SteamID()
        Say(wanted:Nick() .. " is Gordon Freeman.")
        return wanted, not (survived and id == C.GordonID)
    end
    local last = fallen or C.GordonID or C.LastGordon
    local everyone, others, fresh = {}, {}, {}
    for _, ply in player.Iterator() do
        if ply:Alive() and ply:Team() ~= TEAM_SPECTATOR and not ply:IsBot() then
            if survived and ply:SteamID() == id then
                C.GordonID = id
                return ply, false
            end
            everyone[#everyone + 1] = ply
            -- C.GordonID is still the one from the last try when the whole team died.
            local steamid = ply:SteamID()
            if steamid ~= last then
                others[#others + 1] = ply
                if steamid ~= C.GordonID and steamid ~= C.LastGordon then fresh[#fresh + 1] = ply end
            end
        end
    end
    local pool = #fresh > 0 and fresh or #others > 0 and others or everyone -- alone on the server: him again
    if last then C.LastGordon = last end
    local ply = pool[math.random(math.max(#pool, 1))]
    C.GordonID = ply and ply:SteamID() or nil
    if ply then SetFallen(nil) end
    if ply then Say(ply:Nick() .. " is Gordon Freeman.") end
    return ply, true
end

-- Somebody else takes over in the middle of a map. Both stay where they are and keep their own guns; the suit and
-- the gravity gun go to the new Gordon.
local ORANGE = Color(255, 155, 0)
function C.MakeGordon(ply)
    local old
    for _, other in player.Iterator() do
        if other ~= ply and other:Alive() and other.PlayerClassName == "Gordon" then old = other end
    end
    local mapData = CurrentRound().Maps[C.MapName()]
    local gear = mapData and mapData.PlayerEqipment or "rebel"
    local suit, hev, physgun = gear ~= "citizen", nil, gear == "rebel"
    for _, who in ipairs({ply, old}) do
        if IsValid(who.FakeRagdoll) and hg.FakeUp then hg.FakeUp(who, true, true) end
    end

    if old then
        suit = old:GetNetVar("HEVSuit") == true
        hev = suit and old.HEV and table.Copy(old.HEV) or nil
        physgun = old:HasWeapon("weapon_physcannon")
        if physgun then old:StripWeapon("weapon_physcannon") end
        old.subClass = nil
        if gear == "rebel" then
            old:SetPlayerClass("Rebel", {bNoEquipment = true})
            zb.GiveRole(old, "Rebel", ORANGE)
        else
            old:SetPlayerClass("Refugee", {bNoEquipment = true, bCitizen = gear == "citizen"})
            zb.GiveRole(old, gear == "citizen" and "Citizen" or "Refugee", ORANGE)
        end
        C.DropSuitArmor(old)
        if old.organism then
            old.organism.HEV, old.organism.meleespeed, old.organism.recoilmul = nil, 1, 1
            if old.organism.stamina then old.organism.stamina.regen = 1 end
        end
    end

    C.GordonID = ply:SteamID()
    ply.subClass = nil
    ply.HEV = hev
    if suit then ply.armors = {} end -- the suit replaces their own armor
    ply:SetPlayerClass("Gordon", {bRestored = true, bNoHEV = not suit})
    zb.GiveRole(ply, "Freeman", ORANGE)
    if gear ~= "citizen" and not ply:HasWeapon("weapon_hg_crowbar") then ply:Give("weapon_hg_crowbar") end
    if physgun and not ply:HasWeapon("weapon_physcannon") then ply:Give("weapon_physcannon") end
    timer.Simple(0.5, function()
        for _, who in ipairs({ply, old}) do
            if IsValid(who) and who:Alive() then hg.CoopStory.FixRelations(who) end
        end
    end)
    Say(ply:Nick() .. " is Gordon Freeman now.")
end

-- Only Gordon wears these.
function C.DropSuitArmor(ply)
    local had = false
    for place, name in pairs(ply.armors or {}) do
        if name == "gordon_armor" or name == "gordon_helmet" then ply.armors[place] = nil had = true end
    end
    if had then ply:SyncArmor() end
end

-- Asked for while Gordon still sits in the train: do it once he is there.
timer.Create("Coop_SwapGordon", 1, 0, function()
    if not C.SwapTo then return end
    if not C.IsActive() or zb.ROUND_STATE ~= 1 then C.SwapTo = nil return end
    if hg.CoopStory.Wait then return end
    local ply = C.SwapTo
    C.SwapTo = nil
    if IsValid(ply) and C.IsFriendly(ply) and ply.PlayerClassName ~= "Gordon" then C.MakeGordon(ply) end
end)

hook.Add("PlayerDeath", "Coop_GordonDown", function(ply)
    if not C.IsActive() or zb.ROUND_STATE ~= 1 or ply:SteamID() ~= C.GordonID or C.Finished[C.GordonID] then return end
    SetFallen(C.GordonID)
    timer.Simple(0, function()
        if not C.IsActive() or zb.ROUND_STATE ~= 1 then return end
        for _, other in player.Iterator() do
            if C.IsFriendly(other) then
                Say("Gordon is dead. Finish the map without him, a new Gordon is chosen on the next one.")
                return
            end
        end
    end)
end)

--;; ---------- moving on ----------
local function StartNormalVote()
    if hg.CoopPersistence and hg.CoopPersistence.ClearSavedData then hg.CoopPersistence.ClearSavedData() end
    zb.StartRTV(20, {noExtend = true, noFeatured = true})
end

local function GoToNext()
    local map = C.NextMap()
    if not MapInstalled(map) then
        Say("The next map (" .. tostring(map) .. ") is not on this server. Back to the normal map vote.")
        StartNormalVote()
        return
    end
    if hg.AddMapToTable then hg.AddMapToTable(game.GetMap()) end
    if hg.CoopPersistence and hg.CoopPersistence.SaveAllPlayers then hg.CoopPersistence.SaveAllPlayers() end
    if C.Index then WriteProgress({index = C.Index + 1, arrival = C.ArrivalNext, lastGordon = C.FallenGordon()}) end
    RunConsoleCommand("changelevel", FileName(map))
end

local vote

local function SendVote(target)
    if not vote then return end
    net.Start("coop_chapter_vote")
        net.WriteString(vote.done)
        net.WriteString(vote.upcoming)
        net.WriteString(vote.contText)
        net.WriteString(vote.quitText)
        net.WriteFloat(vote.endTime)
        net.WriteUInt(vote.ballots[target or NULL] or 0, 2)
    if target then net.Send(target) else net.Broadcast() end
end

local function Tally()
    local a, b = 0, 0
    for ply, choice in pairs(vote.ballots) do
        if IsValid(ply) then
            if choice == 1 then a = a + 1 else b = b + 1 end
        end
    end
    return a, b
end

local function SendTally()
    if not vote then return end
    local a, b = Tally()
    net.Start("coop_chapter_tally")
        net.WriteUInt(a, 8)
        net.WriteUInt(b, 8)
        net.WriteUInt(math.min(#player.GetHumans(), 255), 8)
    net.Broadcast()
end

local function ResolveVote()
    timer.Remove("Coop_ChapterVote")
    if not vote then return end
    local a, b = Tally()
    local stay = a >= b -- ties and empty votes continue the story
    vote = nil

    net.Start("coop_chapter_result")
        net.WriteBool(stay)
    net.Broadcast()

    timer.Simple(3, function()
        if not C.Advancing then return end
        if stay then
            GoToNext()
        else
            -- The featured card picks the story up from here next time.
            if C.Index then
                WriteProgress({resume = C.Index + 1, lastGordon = C.FallenGordon()})
                SaveGear(C.Index + 1)
            end
            StartNormalVote()
        end
    end)
end

local function StartChapterVote()
    if not C.Advancing or vote then return end
    local nextMap = C.NextMap()
    if not nextMap then
        Say("That was the last chapter. Thanks for playing!")
        WriteProgress({})
        file.Delete(GEAR_FILE)
        StartNormalVote()
        return
    end
    local entry = C.Entry()
    local upcoming = C.Index and C.Sequence[C.Index + 1]
    vote = {
        done = entry and ("Half-Life 2  ·  " .. ChapterTitle(entry.chapter)) or game.GetMap(),
        upcoming = upcoming and ChapterTitle(upcoming.chapter) or nextMap,
        contText = "Keep going straight into the next chapter (" .. FileName(nextMap) .. "). "
            .. (C.IsCitizenMap() and "Loadouts are handed out on the last map of chapter 2." or "Everyone keeps the gear they finished with."),
        quitText = entry and "The campaign and everyone's gear are saved. Pick it back up any time from the FEATURED row of the map vote."
            or "Open the map vote and go back to normal rounds.",
        endTime = CurTime() + VOTE_TIME,
        ballots = {},
    }
    SendVote()
    SendTally()
    timer.Create("Coop_ChapterVote", VOTE_TIME, 1, ResolveVote)
end

net.Receive("coop_chapter_cast", function(_, ply)
    if not vote or not IsValid(ply) then return end
    if (ply.CoopVoteCD or 0) > CurTime() then return end
    ply.CoopVoteCD = CurTime() + 0.3
    local choice = net.ReadUInt(2)
    if choice ~= 1 and choice ~= 2 then return end
    vote.ballots[ply] = choice
    SendTally()

    local a, b = Tally()
    if a + b >= #player.GetHumans() then timer.Create("Coop_ChapterVote", 1, 1, ResolveVote) end
end)

hook.Add("PlayerDisconnected", "Coop_ChapterVote", function(ply)
    if not vote then return end
    vote.ballots[ply] = nil
    timer.Simple(0, SendTally)
end)

hook.Add("PlayerInitialSpawn", "Coop_ChapterVote", function(ply)
    timer.Simple(5, function()
        if IsValid(ply) and vote then SendVote(ply) SendTally() end
    end)
end)

-- Called once when the last survivor is through. While C.Advancing is set the round system waits.
function C.Advance()
    if C.Advancing then return end
    C.Advancing = true
    timer.Remove("Coop_Catchup")

    -- Never leave the server hanging if a map change or vote fails.
    timer.Create("Coop_AdvanceFailsafe", 240, 1, function() C.Advancing = false end)

    if C.IsChapterEnd() then
        ShowCountdown(0)
        ShowThrough(0, 0)
        timer.Simple(VOTE_DELAY, StartChapterVote)
    else
        ShowThrough(0, 0)
        ShowCountdown(NEXT_DELAY)
        timer.Simple(NEXT_DELAY, GoToNext)
    end
end

--;; ---------- map end brushes ----------
hook.Add("EntityKeyValue", "Coop_ChangeLevelKeys", function(ent, key, value)
    if ent:GetClass() ~= "trigger_changelevel" then return end
    if string.lower(key) == "landmark" then ent.landmark = value end
end)

local function StartPos()
    local starts = ents.FindByClass("info_player_start")
    for _, ent in ipairs(starts) do
        if ent:HasSpawnFlags(1) then return ent:GetPos() end
    end
    return IsValid(starts[1]) and starts[1]:GetPos() or vector_origin
end

local function Bounds(trigger)
    local mins, maxs = trigger:WorldSpaceAABB()
    return mins, maxs, (mins + maxs) / 2
end

function C.CreateMapEnds()
    for _, old in ipairs(ents.FindByClass("coop_mapend")) do old:Remove() end

    local triggers = ents.FindByClass("trigger_changelevel")
    local wanted, chosen = C.Index and C.NextMap(), {}
    local previous = C.Index and C.Sequence[C.Index - 1]

    if wanted then
        for _, trigger in ipairs(triggers) do
            if BaseName(trigger.map) == wanted then chosen[#chosen + 1] = trigger end
        end
    end

    -- Not a Half-Life 2 map, or its exits are not what we expect: use the furthest exit.
    if #chosen == 0 then
        local from, best, bestDist = StartPos(), nil, -1
        for _, trigger in ipairs(triggers) do
            local target = BaseName(trigger.map)
            if target ~= "" and target ~= CurrentMap() and not (previous and previous.map == target) then
                local _, _, center = Bounds(trigger)
                local dist = center:DistToSqr(from)
                if dist > bestDist then best, bestDist = trigger, dist end
            end
        end
        chosen[1] = best
        if best and not C.Index then hg.NextMap = best.map end
    end

    for _, trigger in ipairs(chosen) do
        -- Spawnflag 2 = touch disabled. Those exits are fired by the story (see AcceptInput below).
        if not trigger:HasSpawnFlags(2) then
            local mins, maxs, center = Bounds(trigger)
            local mapend = ents.Create("coop_mapend")
            if IsValid(mapend) then
                mapend:SetPos(center)
                mapend.min, mapend.max = mins, maxs
                mapend.map, mapend.landmark = trigger.map, trigger.landmark
                mapend:Spawn()
                mapend:Activate()
            end
        end
    end

    -- The engine must not change level by itself: that would skip saving and the chapter vote.
    for _, trigger in ipairs(triggers) do trigger:SetTrigger(false) end

    print("[CO-OP] Next map: " .. tostring(C.NextMap() or "none (end of the campaign)"))
end

local EXIT_CLASSES = {trigger_changelevel = true, env_credits = true, player_loadsaved = true, game_end = true}

hook.Add("AcceptInput", "Coop_StoryExits", function(ent, input)
    if not IsValid(ent) or not EXIT_CLASSES[ent:GetClass()] or not C.IsActive() then return end
    local class, name = ent:GetClass(), string.lower(input or "")

    if class == "trigger_changelevel" and name == "changelevel" then
        local target, wanted = BaseName(ent.map), C.NextMap()
        if not C.Index then hg.NextMap = ent.map or hg.NextMap end
        if not C.Index or not wanted or target == wanted then timer.Simple(0, C.FinishAll) end
        return true
    end

    -- End of the last map. The stock logic would send everyone to the main menu.
    if class == "env_credits" and (name == "rolloutrocredits" or name == "rollcredits") then
        if C.Index == #C.Sequence then timer.Simple(0, C.FinishAll) end
        return true
    end

    -- "Mission failed" reload and game over: meaningless on a server.
    if (class == "player_loadsaved" and name == "reload") or class == "game_end" then return true end
end)

--;; ---------- arriving ----------
-- The one place this map starts from. Half-Life 2 maps can carry extra starts further in (left over
-- from testing), so take the one next to the doorway that leads back to the previous map.
function C.MapStart()
    local starts = ents.FindByClass("info_player_start")
    if #starts == 0 then return end
    local previous = C.Index and C.Sequence[C.Index - 1]
    if #starts > 1 and previous then
        for _, trigger in ipairs(ents.FindByClass("trigger_changelevel")) do
            if BaseName(trigger.map) == previous.map then
                local _, _, door = Bounds(trigger)
                local best, bestDist
                for _, ent in ipairs(starts) do
                    local dist = ent:GetPos():DistToSqr(door)
                    if not best or dist < bestDist then best, bestDist = ent, dist end
                end
                return best
            end
        end
    end
    for _, ent in ipairs(starts) do
        if ent:HasSpawnFlags(1) then return ent end
    end
    return starts[1]
end

local SMIN, SMAX = Vector(-16, -16, 0), Vector(16, 16, 72)
local function InHull(pos, mins, maxs) -- is a player standing at pos inside this box?
    return pos.x + SMAX.x > mins.x and pos.x + SMIN.x < maxs.x
        and pos.y + SMAX.y > mins.y and pos.y + SMIN.y < maxs.y
        and pos.z + SMAX.z > mins.z and pos.z + SMIN.z < maxs.z
end

C.InHull = InHull

local function NotCharacter(e) return not (e:IsPlayer() or e:IsRagdoll() or e:IsWeapon()) end

-- A standing spot right beside origin: clear path, level floor, and not inside any trigger that
-- origin itself is not in. Nil when there is none.
local function SpotNear(origin, offset, triggers)
    local lift = Vector(0, 0, 10)
    local across = util.TraceHull({start = origin + lift, endpos = origin + lift + offset, mins = SMIN, maxs = SMAX, mask = MASK_PLAYERSOLID, filter = NotCharacter})
    if across.Hit or across.StartSolid then return end
    local down = util.TraceHull({start = across.HitPos, endpos = across.HitPos - Vector(0, 0, 34), mins = SMIN, maxs = SMAX, mask = MASK_PLAYERSOLID, filter = NotCharacter})
    if not down.Hit or down.StartSolid or down.HitNormal.z < 0.7 then return end
    for _, trigger in ipairs(triggers) do
        local mins, maxs = trigger:WorldSpaceAABB()
        if InHull(down.HitPos, mins, maxs) and not InHull(origin, mins, maxs) then return end
    end
    return down.HitPos + Vector(0, 0, 1)
end

-- Puts a player at origin (slot 0) or at most two steps from it. When there is no safe room they share
-- the exact spot: team mates do not block each other in CO-OP (see below).
function C.Place(ply, origin, slot, yaw)
    local pos = origin
    slot = slot or 0
    if slot > 0 then
        local triggers = ents.FindByClass("trigger_*")
        for try = 0, 15 do
            local n = (slot - 1 + try) % 16
            local dist = n < 8 and 38 or 72
            local dir = Angle(0, (yaw or 0) + 180 + (n % 8) * 45 + (n >= 8 and 22.5 or 0), 0):Forward()
            local spot = SpotNear(origin, dir * dist, triggers)
            if spot then pos = spot break end
        end
    end
    ply:SetPos(pos)
    ply:SetLocalVelocity(vector_origin)
    if yaw then ply:SetEyeAngles(Angle(0, yaw, 0)) end
    return pos
end

hook.Add("PlayerSpawn", "Coop_TeamNoBlock", function(ply)
    ply:SetNoCollideWithTeammates(C.IsActive())
end)

-- Rebuilding the map while people stand deep inside it sets off the fresh triggers around them, and
-- those only fire once. Nobody can touch anything until the map has settled and everyone is at the start.
function C.RebuildMap()
    local ghosts = {}
    for _, ply in player.Iterator() do
        if ply:Alive() then
            ghosts[#ghosts + 1] = ply
            ply:SetNotSolid(true)
        end
    end
    timer.Simple(0.5, function()
        for _, ply in ipairs(ghosts) do
            if IsValid(ply) and ply:Alive() then ply:SetNotSolid(false) end
        end
    end)
    game.CleanUpMap()
end

-- Second visits start at the doorway you came through instead of the normal map start.
function C.ArrivalPos()
    local arrival = C.Arrival
    if not C.IsRevisit() then return end
    if istable(arrival) and isstring(arrival.landmark) then
        for _, mark in ipairs(ents.FindByClass("info_landmark")) do
            if string.lower(mark:GetName()) == string.lower(arrival.landmark) then
                return mark:GetPos() + Vector(arrival.x or 0, arrival.y or 0, arrival.z or 0)
            end
        end
    end
    local previous = C.Sequence[C.Index - 1]
    for _, trigger in ipairs(ents.FindByClass("trigger_changelevel")) do
        if previous and BaseName(trigger.map) == previous.map then
            local mins, _, center = Bounds(trigger)
            return Vector(center.x, center.y, mins.z + 8)
        end
    end
end

--;; ---------- featured card for the map vote ----------
local warned = false

function C.GetFeatured()
    local saved = ReadProgress()
    local index = tonumber(saved.resume)
    -- Left in the middle of a chapter (normal !rtv, crash): go back to the start of that chapter.
    local left = C.Sequence[tonumber(saved.index) or 0]
    if not index and left then index = C.Chapters[left.chapter].first end
    if not C.Sequence[index or 0] or not MapInstalled(C.Sequence[index].map) then index = 1 end
    local entry = C.Sequence[index]
    if not MapInstalled(entry.map) then
        if not warned then
            warned = true
            print("[CO-OP] maps/" .. entry.map .. ".bsp not found: mount Half-Life 2 on this server to get the featured CO-OP card.")
        end
        return
    end
    return {
        map = FileName(entry.map),
        mode = "coop",
        index = index,
        thumb = entry.map,
        label = "HL2 Co-op: " .. C.Chapters[entry.chapter].name,
        tag = index > 1 and "CONTINUE CAMPAIGN" or "NEW CAMPAIGN",
        desc = ChapterTitle(entry.chapter),
        about = "Play Half-Life 2 together, chapter by chapter. After each chapter you vote to keep going or save and come back to Z-City.",
    }
end

function C.RollFeatured()
    if math.Rand(0, 100) >= featuredChance:GetFloat() then return end
    if C.IsActive() then return end
    return C.GetFeatured()
end

function C.PrepareStart(index)
    local lastGordon = ReadProgress().lastGordon
    if hg.CoopPersistence and hg.CoopPersistence.ClearSavedData then hg.CoopPersistence.ClearSavedData() end
    WriteProgress({index = index, restore = true, lastGordon = lastGordon})
end

--;; ---------- commands ----------
-- The ULX commands are in sh_ulxcommands.lua. Without ULX they are plain chat commands, see below.
-- ply is not valid when it comes from the server console.
C.Commands = {}
local function Tell(ply, text)
    if IsValid(ply) then ply:ChatPrint(text) else print("[CO-OP] " .. text) end
end

-- !coopskip: players can vote past a broken story moment.
C.Commands.coopskip = function(ply)
    if not IsValid(ply) then Tell(ply, "Use coopnext from the server console.") return end
    if not C.IsActive() or zb.ROUND_STATE ~= 1 or C.Advancing then Tell(ply, "There is nothing to skip right now.") return end
    C.SkipVotes = C.SkipVotes or {}
    C.SkipVotes[ply:SteamID()] = true
    local have = 0
    for _, other in ipairs(player.GetHumans()) do
        if C.SkipVotes[other:SteamID()] then have = have + 1 end
    end
    local need = math.ceil(#player.GetHumans() * 0.5)
    if have >= need then
        Say("Skipping to the next map.")
        C.FinishAll()
    else
        Say(ply:Nick() .. " wants to skip this map (" .. have .. "/" .. need .. "). Type !coopskip to agree.")
    end
end

-- !freeman <player>
C.Commands.freeman = function(ply, target)
    if not IsValid(target) then Tell(ply, "Nobody by that name.") return end
    if target:IsBot() then Tell(ply, "Bots cannot be Gordon.") return end
    if C.IsActive() and zb.ROUND_STATE == 1 and not C.Advancing and C.IsFriendly(target) then
        if target.PlayerClassName == "Gordon" then Tell(ply, target:Nick() .. " already is Gordon.") return end
        if hg.CoopStory.Wait then
            C.SwapTo = target
            Say(target:Nick() .. " becomes Gordon when the train arrives.")
        else
            C.MakeGordon(target)
        end
        return
    end
    file.Write(WANTED_FILE, util.TableToJSON({id = target:SteamID(), time = os.time()}))
    Say(target:Nick() .. " will be Gordon on the next CO-OP map.")
end

C.Commands.coopnext = function(ply)
    if not C.IsActive() or zb.ROUND_STATE ~= 1 then Tell(ply, "A CO-OP round has to be running.") return end
    Say((IsValid(ply) and ply:Nick() or "The server") .. " skipped to the next map.")
    C.FinishAll()
end

-- !coopreset: the featured card starts a new campaign again
C.Commands.coopreset = function(ply)
    WriteProgress({})
    file.Delete(GEAR_FILE)
    Tell(ply, "Saved CO-OP campaign cleared. The next one starts from chapter 1.")
end

-- !coopstart [chapter number]
C.Commands.coopstart = function(ply, number)
    local chapter = C.Chapters[math.floor(tonumber(number) or 1)]
    if not chapter then Tell(ply, "Chapters go from 1 to " .. #C.Chapters .. ".") return end
    local map = chapter.maps[1]
    if not MapInstalled(map) then Tell(ply, map .. " is not on this server. Half-Life 2 has to be mounted.") return end
    C.PrepareStart(chapter.first)
    Say("Starting " .. chapter.name .. "...")
    timer.Simple(3, function() RunConsoleCommand("changelevel", FileName(map)) end)
end

if not ulx then
    for name, func in pairs(C.Commands) do
        COMMANDS[name] = {function(ply, args)
            if name ~= "coopskip" and not ply:IsAdmin() then ply:ChatPrint("You don't have access") return end
            local arg = args and args[1]
            if name == "freeman" then
                local part
                part, arg = string.lower(tostring(arg or "")), nil
                for _, other in player.Iterator() do
                    if part ~= "" and string.find(string.lower(other:Nick()), part, 1, true) then arg = other break end
                end
            end
            func(ply, arg)
        end, 0}
    end
end
