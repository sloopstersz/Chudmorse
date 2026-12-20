local MODE = MODE

MODE.name = "zzombies"
MODE.PrintName = "Zombie Survival"
MODE.Chance = 0.02

-- Pre-round time. The 7 second startup screen plays inside this.
local FIRST_PREROUND = 8
MODE.start_time = FIRST_PREROUND

-- Zombie Survival (reworked from the three-phase Z-Zombies):
--   * everyone starts as a survivor; NPC zombies keep coming out around the map, more and
--     faster the longer the round goes
--   * the National Guard arrives after MODE.GuardArrival seconds (3:30), picked from the dead
--   * then survivors get to the extraction (helicopter / ground points) within the window;
--     on maps with no extraction points, everyone still alive when the window ends is rescued
--   * no phases, no supply drops: guns are simply more common in the map's searchables

util.AddNetworkString("zzombies_start")
util.AddNetworkString("zzombies_popup")
util.AddNetworkString("zzombies_guard_intro")
util.AddNetworkString("zzombies_heli")
util.AddNetworkString("zzombies_zones")

resource.AddFile("sound/zzombies/theme.mp3")
resource.AddFile("sound/zzombies/guard_intro.mp3")
resource.AddFile("sound/zzombies/helicopter.mp3")

local POPUP_CENTER = 0
local POPUP_TOPRIGHT = 1
local POPUP_ALERT = 2

local zombieCapConVar = CreateConVar("zzombies_max_zombies", "36", FCVAR_ARCHIVE, "Most NPC zombies alive at once in Zombie Survival", 4, 120)

local function ModeActive()
	return zb.CROUND == MODE.name
end

-- target can be a player, a list of players, or nil for everyone.
local function SendPopup(text, duration, position, target)
	net.Start("zzombies_popup")
		net.WriteString(text)
		net.WriteFloat(duration)
		net.WriteUInt(position, 2)

	if target then net.Send(target) else net.Broadcast() end
end

local function GetPoints(group)
	local pts = zb.GetMapPoints(group)
	if not pts then return {} end

	return zb.TranslatePointsToVectors(pts)
end

-- Survivors are team 0. The National Guard are team 1.
local function AliveSurvivors()
	local list = {}

	for _, ply in player.Iterator() do
		if ply:Team() == 0 and ply:Alive() and not ply.ZZ_Extracted and not ZZIsZombie(ply) then
			list[#list + 1] = ply
		end
	end

	return list
end

-- Everyone the zombies go after: survivors and the guard.
local function ZombieTargets()
	local list = {}

	for _, ply in player.Iterator() do
		if ply:Alive() and ply:Team() ~= TEAM_SPECTATOR and not ply.ZZ_Extracted then
			list[#list + 1] = ply
		end
	end

	return list
end


--------------------------------------------------------------------------------
-- Loot
--
-- No loose items and no crates are spawned. Loot only comes out of the searchable containers
-- already on the map. Firearms and their ammo are a lot more common than in the old mode.
--------------------------------------------------------------------------------

MODE.LootSpawn = false -- turns off the periodic loot/crate spawner

-- Lets the map's searchable containers (the same models the normal loot system uses)
-- generate loot even though LootSpawn is off.
MODE.Lootables = setmetatable({}, {
	__index = function(_, model)
		if not isstring(model) or not hg or not hg.loot_boxes then return nil end

		return hg.loot_boxes[string.lower(model)] and true or nil
	end
})

local MAP_MELEE = {"weapon_pocketknife", "weapon_hg_shovel", "weapon_hg_sledgehammer", "weapon_hg_tonfa", "weapon_hg_machete", "weapon_pan", "weapon_hg_spear", "weapon_hammer", "weapon_hg_axe", "weapon_hg_extinguisher", "weapon_hg_crowbar", "weapon_buck200knife", "weapon_brick", "weapon_bat", "weapon_metalbat", "weapon_combatknife", "weapon_sogknife"}
local MAP_GUNS = {"weapon_px4beretta", "weapon_browninghp", "weapon_cz75", "weapon_p22", "weapon_makarov", "weapon_pm9", "weapon_revolver2", "weapon_tokarev", "weapon_dracovska", "weapon_doublebarrel", "weapon_remington870_long", "weapon_doublebarrel_short", "weapon_remington870_sawed_off", "weapon_kar98", "weapon_mosin", "weapon_skorpion", "weapon_mac11", "weapon_uzi", "weapon_mini14", "weapon_ruger", "weapon_hg_crossbow", "weapon_hg_bow", "weapon_sks", "weapon_akmwreked", "weapon_glock17", "weapon_m1911"}
local RARE_GUNS = {"weapon_sr25", "weapon_xm1014", "weapon_fn45", "weapon_m45", "weapon_mp5", "weapon_p90", "weapon_vector", "weapon_mp7", "weapon_ar15", "weapon_ak200", "weapon_hk416", "weapon_remington870"}
local SUPPLIES = {
    {0.3, "weapon_xdebarricade"},
    {2, "weapon_zz_recovery_pills"},
    {1.2, "ent_armor_vest1"}, {1.2, "ent_armor_mask2"},
    {0.6, "ent_armor_helmet6"}, {1.2, "ent_armor_mask3"}, {1.2, "ent_armor_helmet2"},
    {7, "weapon_bandage_sh"}, {7, "weapon_scpsl_018"}, {3.5, "weapon_bigbandage_sh"},
    {4, "weapon_tourniquet"}, {5, "weapon_ducttape"}, {2, "weapon_needle"},
    {1.2, "weapon_medkit_sh"}, {1.2, "weapon_morphine"},
    {1, "weapon_adrenaline"}, {1, "weapon_naloxone"},
    {0.6, "weapon_mannitol"}, {0.4, "weapon_fentanyl"}
}
local function Registered(class)
    return weapons.GetStored(class) or scripted_ents.GetStored(class)
end
local function AddGroup(pool, classes, weight)
    local available = {}
    for _, class in ipairs(classes) do
        if Registered(class) then available[#available + 1] = class end
    end
    for _, class in ipairs(available) do
        pool[#pool + 1] = {weight / #available, class}
    end
end
local function MatchingAmmo()
    local result, seen = {}, {}
    for _, group in ipairs({MAP_GUNS, RARE_GUNS}) do
        for _, class in ipairs(group) do
            local weapon = weapons.Get(class)
            if weapon then
                local ammo = weapon.Primary and weapon.Primary.Ammo
                if not ammo or ammo == "none" then ammo = weapon.Ammo end -- bow uses Arrow
                local data = hg.ammotypeshuy and hg.ammotypeshuy[ammo]
                local key = data and data.name
                if not key and isstring(ammo) then key = string.lower(string.Replace(ammo, " ", "")) end
                local entity = key and ("ent_ammo_" .. key)
                if entity and scripted_ents.GetStored(entity) and not seen[entity] then
                    seen[entity] = true
                    result[#result + 1] = entity
                end
            end
        end
    end
    return result
end

local lootPool
local function BuildLootPool()
    local pool = {}
    AddGroup(pool, MAP_MELEE, 28)
    AddGroup(pool, MAP_GUNS, 22)   -- was 6: guns are about four times as common
    AddGroup(pool, RARE_GUNS, 4)
    AddGroup(pool, MatchingAmmo(), 26)
    for _, entry in ipairs(SUPPLIES) do
        if Registered(entry[2]) then pool[#pool + 1] = {entry[1], entry[2]} end
    end
    local total = 0
    for _, entry in ipairs(pool) do total = total + entry[1] end
    pool[#pool + 1] = {total * 0.12, false} -- some searches come up empty
    return pool
end
function MODE:GetLootTable()
    lootPool = lootPool or BuildLootPool()
    return lootPool
end

--------------------------------------------------------------------------------
--------------------------------------------------------------------------------
-- Extraction and the National Guard
--
-- GuardArrival seconds into the round:
--   1. the helicopter is heard, everyone else gets "GET TO THE EXTRACTION!!!" and the
--      extraction zones (zzombiesextraction points) show up,
--   2. up to 5 spectators are picked as the National Guard and get their own intro
--      (black screen, typed text, their model spinning, their song) for 10 seconds,
--   3. when the intro is over the guard spawns like in homicide, and the survivors have
--      2 minutes to extract (timer in the top right).
-- To extract, stand inside a zone for 10 seconds. Extracted survivors spectate.
--------------------------------------------------------------------------------

-- Same rank odds the National Guard class uses for its names.
local RANKS = {
	{"PVT", 25}, {"PV2", 20}, {"PFC", 18}, {"SPC", 12}, {"CPL", 8}, {"SGT", 7}, {"SSG", 4},
	{"SFC", 2.5}, {"MSG", 1.2}, {"1SG", 0.8}, {"SGM", 0.5}, {"CSM", 0.3}, {"SMA", 0.1},
	{"2LT", 0.3}, {"1LT", 0.2}, {"CPT", 0.08}, {"MAJ", 0.02}
}

local function PickRank()
	local total = 0
	for _, r in ipairs(RANKS) do total = total + r[2] end

	local roll = math.Rand(0, total)

	for _, r in ipairs(RANKS) do
		roll = roll - r[2]
		if roll <= 0 then return r[1] end
	end

	return "PVT"
end

local function EquipGuard(ply, index)
	local hmcd = zb.modes and zb.modes["hmcd"]

	-- Same loadout the homicide National Guard gets.
	if hmcd and hmcd.EquipNationalGuard and pcall(hmcd.EquipNationalGuard, hmcd, ply, index) then
		return
	end

	ply:SetPlayerClass("nationalguard")

	local gun = ply:Give("weapon_m4a1")
	if IsValid(gun) then
		ply:GiveAmmo(gun:GetMaxClip1() * 3, gun:GetPrimaryAmmoType(), true)
	end

	ply:Give("weapon_hands_sh")
	zb.GiveRole(ply, "National Guard", Color(60, 90, 0))
end

-- Players who can be pulled in as guard: dead, not spectating on purpose, not AFK.
local function EligibleGuards()
	local list = {}

	for _, ply in player.Iterator() do
		if not ply:Alive() and not ZZIsZombie(ply) and ply:Team() ~= TEAM_SPECTATOR and (ply.afkTime2 or 0) <= 60 then
			list[#list + 1] = ply
		end
	end

	return list
end

-- Reserve before killing so death hooks cannot offer a zombie respawn.
local function ReserveGuard(ply)
    ply.ZZGuardReserved = true
    if ply:Alive() then ply:KillSilent() end
    ZZClearZombie(ply)
    ply:SetNWBool("ZZZombieCanChoose", false)
    ply:SetNWString("ZZZombieSelectedClass", "")
    ply.ZZZombieChoicePending = nil
end

-- Two seconds before the arrival: pick the guard and start their intro (music first).
local function PrepareGuards(mode, eta)
	local list = {}
	local forced = mode.TestCaller
	mode.TestCaller = nil

	-- The admin test always includes whoever ran it.
	if IsValid(forced) then
		ReserveGuard(forced)
		list[#list + 1] = forced
	end

	for _, ply in RandomPairs(EligibleGuards()) do
		if #list >= mode.GuardMax then break end
		if ply ~= forced then ReserveGuard(ply) list[#list + 1] = ply end
	end

    -- Use dead zombies first, then sacrifice only enough living zombies to fill vacancies.
    for _, alive in ipairs({false, true}) do
        local candidates = {}
        for _, ply in player.Iterator() do
            if ZZIsZombie(ply) and ply:Alive() == alive and not ply.ZZGuardReserved
                and ply:Team() ~= TEAM_SPECTATOR and not ply.ZZ_Extracted and not ply.ZZExfilBoarded
                and not ply:IsBot() and (ply.afkTime2 or 0) <= 60 then
                candidates[#candidates + 1] = ply
            end
        end
        for _, ply in RandomPairs(candidates) do
            if #list >= mode.GuardMax then break end
            ReserveGuard(ply)
            list[#list + 1] = ply
        end
    end

	mode.GuardList = list

	print(string.format("[Z-Zombies] National Guard picked: %d player(s)", #list))

	for _, ply in ipairs(list) do
		net.Start("zzombies_guard_intro")
			net.WriteFloat(eta)
			net.WriteFloat(mode.GuardIntroDuration)
			net.WriteString(PickRank())
			net.WriteUInt(math.random(1, 9), 4)
		net.Send(ply)
	end
end

-- Tells clients where the extraction zones are so they can draw them.
local function SendZones(target)
	local points = MODE.GroundExtraction and GetPoints("zzombiesgroundextraction")
        or (MODE.ExfilPoint and {MODE.ExfilPoint} or GetPoints("zzombiesextraction"))
	local count = math.min(#points, 255)

	net.Start("zzombies_zones")
		net.WriteFloat(MODE.ExtractionRadius)
		net.WriteUInt(count, 8)

		for i = 1, count do
			net.WriteVector(points[i])
		end

	if target then net.Send(target) else net.Broadcast() end
end

local function ExtractionOpen()
	local eta = GetGlobalFloat("ZZ_ExtractETA", 0)

	return eta > 0 and CurTime() >= eta
end

-- Someone who joins while extraction is open still needs to see the zones.
hook.Add("PlayerInitialSpawn", "ZZombies_SendZones", function(ply)
	timer.Simple(6, function()
		if IsValid(ply) and ModeActive() and ExtractionOpen() then
			SendZones(ply)
		end
	end)
end)

-- The helicopter arrives: everyone who isn't going to be guard hears it and is told to run.
local function AnnounceExtraction(mode)
	local guards = {}
	for _, ply in ipairs(mode.GuardList or {}) do
		guards[ply] = true
	end

	local targets = {}
	for _, ply in player.Iterator() do
		if not guards[ply] then
			targets[#targets + 1] = ply
		end
	end

	SendZones()

	if #targets == 0 then return end

	print(mode.GroundExtraction and "[Z-Zombies] Ground extraction available." or "[Z-Zombies] Helicopter extraction available.")

	-- Helicopter arrival is silent; no imported exfil audio.

	if mode.NoExtraction then
		SendPopup("THE NATIONAL GUARD IS HERE! HOLD ON!!!", 5, POPUP_ALERT, targets)
	else
		SendPopup("GET TO THE EXTRACTION!!!", 5, POPUP_ALERT, targets)
	end
end

-- The intro is over: spawn the guard the same way homicide does, then start the clock.
local function SpawnGuards(mode)
	local points = GetPoints("zzombiesguard")
	local basePos = (#points > 0) and points[math.random(#points)] or nil
	local spawned = 0

	for i, ply in ipairs(mode.GuardList or {}) do
		if not IsValid(ply) or ply:Alive() or ZZIsZombie(ply) or ply:Team() == TEAM_SPECTATOR then continue end

		ply.ZZ_Extracted = nil
		ply.isPolice = true
		ply.isTraitor = false
		ply.isGunner = false

		ply:Spawn()
		ply:SetTeam(1)

		if not basePos then
			basePos = zb:GetRandomSpawn()
			ply:SetPos(basePos)
		elseif spawned == 0 then
			ply:SetPos(basePos)
		else
			hg.tpPlayer(basePos, ply, i)
		end

		EquipGuard(ply, spawned + 1)
        ply.ZZGuardReserved = nil

		spawned = spawned + 1
	end

	print(string.format("[Z-Zombies] National Guard spawned: %d player(s)", spawned))

	PrintMessage(HUD_PRINTTALK, "National Guard have arrived.")
	SetGlobalFloat("ZZ_ExtractDeadline", CurTime() + mode.ExtractionWindow)
end

-- Runs the arrival in order: pick + intro, helicopter, spawn.
local function UpdateGuardSequence(mode)
	local eta = GetGlobalFloat("ZZ_ExtractETA", 0)
	if eta <= 0 then return end

	local now = CurTime()

	if not mode.GuardPrepared and now >= eta - mode.GuardPreroll then
		mode.GuardPrepared = true
		PrepareGuards(mode, eta)
	end

	if not mode.GuardAnnounced and now >= eta then
		mode.GuardAnnounced = true
		AnnounceExtraction(mode)
	end

	if not mode.GuardSpawned and now >= eta + mode.GuardIntroDuration then
		mode.GuardSpawned = true
		SpawnGuards(mode)
	end
end

-- Where someone's body is: their ragdoll if they are knocked down, otherwise the player.
local function BodyOf(ply)
	local body = hg.GetCurrentCharacter and hg.GetCurrentCharacter(ply)

	if IsValid(body) then return body end

	return ply
end

local function ExtractPlayer(mode, ply)
    if ply.ZZ_Extracted then return end
	mode.Extracted = (mode.Extracted or 0) + 1
	ply.ZZ_Extracted = true
	ply.ZZ_ExtractStart = nil
	ply:SetNetVar("ZZ_ExtractStart", 0)

	local body = BodyOf(ply)

    ply.ZZExfilPreviousTeam = ply:Team()
    ply:SetNWBool("ZZExfilSurvivor", true)
    ply.ZZZombieChoicePending = nil
    ply:SetNWBool("ZZZombieCanChoose", false)
    ply:SetNWString("ZZZombieSelectedClass", "")
    if ZZInfection and ZZInfection.Clear then ZZInfection.Clear(ply) end
    ply:Freeze(false)
    ply.chosenSpectEntity, ply.lastSpectTarget = nil, nil
    ply.viewmode = 3
    ply:SetNWEntity("spect", NULL)
    ply:SetNWInt("viewmode", 3)
    ply:SetTeam(TEAM_SPECTATOR)
    ply:StripWeapons()
    ply.ZZGuardReserved = true
    local deaths = ply:Deaths()
    ply:KillSilent()
    ply:SetDeaths(deaths)
    ply.ZZGuardReserved = nil
    local function RemoveExtractionBody()
        if not IsValid(ply) or ply:Alive() or not ply.ZZ_Extracted then return end
        local bodies = {body, ply.RagdollDeath, ply.FakeRagdoll,
            ply:GetNWEntity("RagdollDeath"), ply:GetNWEntity("FakeRagdoll")}
        for _, rag in pairs(bodies) do
            if IsValid(rag) and not rag:IsPlayer() then
                rag.hg_no_fullbody_remove_gib = true
                rag.override = true
                rag:SetNWEntity("ply", NULL)
                rag:Remove()
            end
        end
        ply.RagdollDeath, ply.FakeRagdoll = nil, nil
        ply:SetNWEntity("RagdollDeath", NULL)
        ply:SetNWEntity("FakeRagdoll", NULL)
        if hg.ragdollFake then hg.ragdollFake[ply] = nil end
    end
    RemoveExtractionBody()
    timer.Simple(0, RemoveExtractionBody)
    ply:SpectateEntity(NULL)
    ply:Spectate(OBS_MODE_ROAMING)
    ply:SetMoveType(MOVETYPE_NOCLIP)
    ply:SetNoDraw(true)
    ply:SetNotSolid(true)
    zb.GiveRole(ply, "Survivor", Color(90, 200, 110))

    if #AliveSurvivors() == 0 then
        mode.AllSurvivorsExtracted = true
        mode.OperationFailed = false
    end
	SendPopup(ply:Nick() .. " has extracted", 5, POPUP_CENTER)
end

function MODE:ExtractHelicopterPassenger(ply)
    if ZZExfil.IsSurvivor(ply) then ExtractPlayer(self, ply) end
end

local function UpdateGroundExtraction(mode)
    local points = GetPoints("zzombiesgroundextraction")
    local deadline = GetGlobalFloat("ZZ_ExtractDeadline", 0)
    local open = ExtractionOpen() and (deadline <= 0 or CurTime() < deadline)
    for _, ply in player.Iterator() do
        local zone
        if open and ply:Alive() and ply:Team() == 0 and not ply.ZZ_Extracted
            and not ZZIsZombie(ply) and not ply:InVehicle() then
            local body = BodyOf(ply)
            for index, point in ipairs(points) do
                local delta = body:GetPos() - point
                if delta:Length2DSqr() <= mode.ExtractionRadius ^ 2 and math.abs(delta.z) <= 72
                    and not util.TraceLine({start = body:WorldSpaceCenter(), endpos = point + Vector(0, 0, 32),
                        mask = MASK_SOLID_BRUSHONLY, filter = {ply, body}}).Hit then
                    zone = index
                    break
                end
            end
        end
        if not zone then
            ply.ZZ_ExtractStart, ply.ZZ_GroundZone = nil, nil
            ply:SetNetVar("ZZ_ExtractStart", 0)
        else
            if ply.ZZ_GroundZone ~= zone or not ply.ZZ_ExtractStart then
                ply.ZZ_GroundZone = zone
                ply.ZZ_ExtractStart = CurTime()
                ply:SetNetVar("ZZ_ExtractStart", ply.ZZ_ExtractStart)
            end
            if CurTime() - ply.ZZ_ExtractStart >= mode.ExtractionHold then
                ply.ZZ_GroundZone = nil
                ExtractPlayer(mode, ply)
            end
        end
    end
end

local function UpdateExtraction(mode)
    if mode.GroundExtraction then UpdateGroundExtraction(mode) return end
    if not ExtractionOpen() or IsValid(mode.ExfilHelicopter) then return end
    if (mode.NextExfilAttempt or 0) > CurTime() then return end
    mode.NextExfilAttempt = CurTime() + 5
    local deadline = GetGlobalFloat("ZZ_ExtractDeadline", 0)
    if deadline > 0 and CurTime() >= deadline then return end
    local survivors = AliveSurvivors()
    if #survivors == 0 then return end
    local points = GetPoints("zzombiesextraction")
    if #points == 0 then return end
    mode.ExfilPoint = mode.ExfilPoint or points[1]
    local heli = ZZExfil.Spawn(mode, mode.ExfilPoint, #survivors)
    if IsValid(heli) then SendZones() end
end


--------------------------------------------------------------------------------
-- NPC zombie director
--
-- Zombies come out of sight of the survivors, at zzombiesspawn points if the map has them,
-- otherwise at the map's random spawn points / navmesh. How many may be alive at once and how
-- fast they come grows over the round. Zombies always know where the nearest survivor is.
--------------------------------------------------------------------------------

local ZOMBIE_TYPES = {
	{class = "npc_zombie",       weight = 10, model = "models/zombie/classic.mdl"},
	{class = "npc_fastzombie",   weight = 3,  model = "models/zombie/fast.mdl"},
	{class = "npc_zombine",      weight = 2,  model = "models/zombie/zombie_soldier.mdl"},
	{class = "npc_poisonzombie", weight = 1,  model = "models/zombie/poison.mdl", lateOnly = true},
}

local HULL_MINS, HULL_MAXS = Vector(-16, -16, 0), Vector(16, 16, 72)
local UP = Vector(0, 0, 1)

MODE.Zombies = MODE.Zombies or {}

local function PickZombieType(progress)
	local total, list = 0, {}
	for _, data in ipairs(ZOMBIE_TYPES) do
		if (not data.lateOnly or progress >= 0.4) and util.IsValidModel(data.model) then
			list[#list + 1] = data
			total = total + data.weight
		end
	end
	if total <= 0 then return "npc_zombie" end
	local roll = math.Rand(0, total)
	for _, data in ipairs(list) do
		roll = roll - data.weight
		if roll <= 0 then return data.class end
	end
	return list[1].class
end

-- Every place a zombie may come out of. Built once a round.
local function BuildSpawnSpots()
	local spots = GetPoints("zzombiesspawn")
	if #spots > 0 then return spots end

	for _, pos in ipairs(GetPoints("RandomSpawns")) do spots[#spots + 1] = pos end

	if navmesh and navmesh.IsLoaded and navmesh.IsLoaded() then
		local areas = navmesh.GetAllNavAreas()
		local step = math.max(1, math.floor(#areas / 400))
		for i = 1, #areas, step do
			local area = areas[i]
			if IsValid(area) and not area:IsUnderwater() and area:GetSizeX() >= 32 and area:GetSizeY() >= 32 then
				spots[#spots + 1] = area:GetCenter()
			end
		end
	end

	if #spots == 0 then
		for _, class in ipairs({"info_player_start", "info_player_deathmatch", "info_player_combine", "info_player_rebel", "info_player_terrorist", "info_player_counterterrorist"}) do
			for _, ent in ipairs(ents.FindByClass(class)) do spots[#spots + 1] = ent:GetPos() end
		end
	end

	return spots
end

local function SpotFree(pos)
	local tr = util.TraceHull({start = pos + UP * 4, endpos = pos + UP * 4, mins = HULL_MINS, maxs = HULL_MAXS, mask = MASK_NPCSOLID})
	return not tr.StartSolid and not tr.AllSolid
end

local function SeenBy(pos, targets)
	local head = pos + UP * 48
	for _, ply in ipairs(targets) do
		local tr = util.TraceLine({start = ply:EyePos(), endpos = head, mask = MASK_OPAQUE, filter = ply})
		if not tr.Hit then return true end
	end
	return false
end

local function NearestDistSqr(pos, targets)
	local best = math.huge
	for _, ply in ipairs(targets) do
		local d = pos:DistToSqr(ply:GetPos())
		if d < best then best = d end
	end
	return best
end

local function FindZombieSpot(mode, targets)
	local spots = mode.ZombieSpots
	if not spots or #spots == 0 then return end

	local minD, maxD = mode.ZombieMinDistance ^ 2, mode.ZombieMaxDistance ^ 2
	local fallback

	for _ = 1, 16 do
		local pos = spots[math.random(#spots)]
		local d = NearestDistSqr(pos, targets)
		if d >= minD and SpotFree(pos) then
			if d <= maxD and not SeenBy(pos, targets) then return pos end
			if not fallback and d >= (minD * 2.25) and not SeenBy(pos, targets) then fallback = pos end
		end
	end

	return fallback
end

local function CountZombies(mode)
	local n = 0
	for npc in pairs(mode.Zombies) do
		if IsValid(npc) and npc:Health() > 0 then n = n + 1 else mode.Zombies[npc] = nil end
	end
	return n
end

local function SpawnZombie(mode, pos, progress, targets)
	local npc = ents.Create(PickZombieType(progress))
	if not IsValid(npc) then return end

	local nearest, best = nil, math.huge
	for _, ply in ipairs(targets) do
		local d = pos:DistToSqr(ply:GetPos())
		if d < best then nearest, best = ply, d end
	end

	npc:SetPos(pos + UP * 4)
	if IsValid(nearest) then npc:SetAngles(Angle(0, (nearest:GetPos() - pos):Angle().y, 0)) end
	npc:SetKeyValue("spawnflags", tostring(bit.bor(512, 8192))) -- fade corpse, don't drop weapons
	npc:Spawn()
	npc:Activate()
	npc:DropToFloor()
	npc.ZZHorde = true
	npc.ZZLastNear = CurTime()
	if npc.SetMaxLookDistance then npc:SetMaxLookDistance(6000) end

	mode.Zombies[npc] = true
	return npc
end

-- Doors: zombies that get stuck at one bash it until it gives. Doors the destructible-door
-- script knows (sdd_main_script.lua) break apart; any other door is forced open.
local DOOR_CLASSES = {prop_door_rotating = true, func_door = true, func_door_rotating = true}
local DOOR_HP = 300 -- for doors the destructible-door script doesn't handle
local BASH_DAMAGE = {npc_zombie = 90, npc_fastzombie = 45, npc_zombine = 110, npc_poisonzombie = 140}
local BASH_SOUNDS = {"npc/zombie/zombie_pound_door.wav", "physics/wood/wood_plank_impact_hard1.wav", "physics/wood/wood_plank_impact_hard4.wav"}

local function FindDoor(npc)
	local center = npc:WorldSpaceCenter()
	local best, bestDist
	for _, ent in ipairs(ents.FindInSphere(center, 80)) do
		if DOOR_CLASSES[ent:GetClass()] and not ent.breck and not ent:GetNoDraw() then
			local d = ent:NearestPoint(center):DistToSqr(center)
			if not bestDist or d < bestDist then best, bestDist = ent, d end
		end
	end
	return best
end

local function ForceDoorOpen(door, npc)
	door:Fire("Unlock")
	if door:GetClass() == "prop_door_rotating" then
		local name = "zz_doorbasher_" .. npc:EntIndex()
		npc:SetName(name)
		door:Fire("OpenAwayFrom", name)
	else
		door:Fire("Open")
	end
	door.ZZForcedOpen = CurTime()
end

local function BashDoor(npc, door)
	local now = CurTime()
	if (npc.ZZNextBash or 0) > now then return end
	npc.ZZNextBash = now + 1.2

	local yaw = (door:WorldSpaceCenter() - npc:GetPos()):Angle().y
	npc:SetAngles(Angle(0, yaw, 0))
	if npc.AddGesture and npc:SelectWeightedSequence(ACT_GESTURE_MELEE_ATTACK1) > 0 then
		npc:AddGesture(ACT_GESTURE_MELEE_ATTACK1)
	end
	door:EmitSound(BASH_SOUNDS[math.random(#BASH_SOUNDS)], 80, math.random(90, 110))
	util.ScreenShake(door:WorldSpaceCenter(), 2, 10, 0.3, 300)

	local damage = BASH_DAMAGE[npc:GetClass()] or 80
	local dmg = DamageInfo()
	dmg:SetDamage(damage)
	dmg:SetDamageType(DMG_CLUB)
	dmg:SetAttacker(npc)
	dmg:SetInflictor(npc)
	dmg:SetDamagePosition(door:NearestPoint(npc:WorldSpaceCenter()))
	dmg:SetDamageForce((door:WorldSpaceCenter() - npc:WorldSpaceCenter()):GetNormalized() * damage * 40)

	-- Destructible doors take the hit through their own system.
	if SDD_DamageDoor and door:GetClass() == "prop_door_rotating" and SDD_DamageDoor(door, damage, dmg) then
		return
	end

	door.ZZDoorHP = (door.ZZDoorHP or DOOR_HP) - damage
	if door.ZZDoorHP <= 0 then
		door.ZZDoorHP = DOOR_HP
		ForceDoorOpen(door, npc)
	end
end

-- Zombies always pick a fight with the nearest player and keep at it. Ones that stop moving
-- get re-ordered, bash doors in their way, and are recycled if they stay stuck out of sight.
local function DriveZombies(mode, targets)
	local now = CurTime()
	local despawn = mode.ZombieDespawnDistance ^ 2

	for npc in pairs(mode.Zombies) do
		if not IsValid(npc) or npc:Health() <= 0 then mode.Zombies[npc] = nil continue end

		local pos = npc:GetPos()
		local target, best, chase = nil, math.huge, nil
		for _, ply in ipairs(targets) do
			local body = hg.GetCurrentCharacter and hg.GetCurrentCharacter(ply) or ply
			if not IsValid(body) then body = ply end
			local d = pos:DistToSqr(body:GetPos())
			if d < best then target, best, chase = ply, d, body end
		end

		local seen = SeenBy(pos, targets)
		if best < despawn or seen then
			npc.ZZLastNear = now
		elseif now - (npc.ZZLastNear or now) > 25 then
			-- Too far away for too long: take it out so a new one can come out near the action.
			mode.Zombies[npc] = nil
			npc:Remove()
			continue
		end

		if not IsValid(target) then continue end

		-- Hate every player, always, and know where the target is.
		npc.ZZHated = npc.ZZHated or {}
		if not npc.ZZHated[target] then
			npc:AddEntityRelationship(target, D_HT, 99)
			npc.ZZHated[target] = true
		end
		npc:SetEnemy(target)
		npc:UpdateEnemyMemory(target, chase:GetPos())

		-- Stuck check: how far it moved since the last tick.
		local moved = npc.ZZLastPos and npc.ZZLastPos:DistToSqr(pos) or 0
		npc.ZZLastPos = pos
		local far = best > 80 * 80
		if far and moved < 16 * 16 then
			npc.ZZStuckTicks = (npc.ZZStuckTicks or 0) + 1
		else
			npc.ZZStuckTicks = 0
		end

		-- Players knocked down into a ragdoll: the engine's attack can't reach the body, so hit it here.
		if chase ~= target and best < 70 * 70 then
			if (npc.ZZNextBodyHit or 0) <= now then
				npc.ZZNextBodyHit = now + 1.3
				npc:SetAngles(Angle(0, (chase:GetPos() - pos):Angle().y, 0))
				if npc.AddGesture and npc:SelectWeightedSequence(ACT_GESTURE_MELEE_ATTACK1) > 0 then
					npc:AddGesture(ACT_GESTURE_MELEE_ATTACK1)
				end
				local dmg = DamageInfo()
				dmg:SetDamage(npc:GetClass() == "npc_fastzombie" and 8 or 15)
				dmg:SetDamageType(DMG_SLASH)
				dmg:SetAttacker(npc)
				dmg:SetInflictor(npc)
				dmg:SetDamagePosition(chase:WorldSpaceCenter())
				dmg:SetDamageForce((chase:WorldSpaceCenter() - npc:WorldSpaceCenter()):GetNormalized() * 300)
				chase:TakeDamageInfo(dmg)
				npc:EmitSound("npc/zombie/claw_strike" .. math.random(1, 3) .. ".wav", 75)
			end
			continue
		end

		if (npc.ZZStuckTicks or 0) >= 2 then
			local door = FindDoor(npc)
			if IsValid(door) then
				BashDoor(npc, door)
				continue
			end
		end

		-- Stuck for a long time somewhere nobody can see: recycle it.
		if (npc.ZZStuckTicks or 0) >= 15 and not seen then
			mode.Zombies[npc] = nil
			npc:Remove()
			continue
		end

		-- Idle, wandering or lost: send it after the target again.
		if far and (not npc:IsMoving() or (npc.ZZStuckTicks or 0) >= 2) then
			if npc:Visible(chase) then
				npc:SetSchedule(SCHED_CHASE_ENEMY)
			else
				npc:SetLastPosition(chase:GetPos())
				npc:SetSchedule(SCHED_FORCED_GO_RUN)
			end
		end
	end
end

local function UpdateDirector(mode)
	local now = CurTime()
	if (mode.NextDirectorThink or 0) > now then return end
	mode.NextDirectorThink = now + 1

	local targets = ZombieTargets()
	if #targets == 0 then return end

	if (mode.NextDrive or 0) <= now then
		mode.NextDrive = now + 1
		DriveZombies(mode, targets)
	end

	local start = GetGlobalFloat("ZZ_RoundStart", now)
	local progress = math.Clamp((now - start) / mode.GuardArrival, 0, 1)

	local survivors = #AliveSurvivors()
	local cap = (mode.ZombieBaseCap + mode.ZombieCapPerSurvivor * math.max(survivors, 1)) * (0.5 + 0.5 * progress)
	cap = math.min(math.floor(cap), zombieCapConVar:GetInt())

	if (mode.NextZombieSpawn or 0) > now then return end
	mode.NextZombieSpawn = now + Lerp(progress, mode.ZombieSpawnIntervalStart, mode.ZombieSpawnIntervalEnd)

	local alive = CountZombies(mode)
	local batch = math.min(cap - alive, progress >= 0.5 and 2 or 1)

	for _ = 1, batch do
		local pos = FindZombieSpot(mode, targets)
		if not pos then break end
		SpawnZombie(mode, pos, progress, targets)
	end
end

local function RemoveZombies(mode)
	for npc in pairs(mode.Zombies or {}) do
		if IsValid(npc) then npc:Remove() end
	end
	mode.Zombies = {}
end

--------------------------------------------------------------------------------
-- Round flow
--
-- One clock: the National Guard arrives GuardArrival seconds in, then the extraction window.
-- The round ends when no survivor is left in the field (all extracted or dead), or when the
-- extraction window runs out.
--------------------------------------------------------------------------------

function MODE:CheckAlivePlayers()
	return {AliveSurvivors()}
end

-- Hot reloads or switching modes mid-round can leave runtime fields unset.
local function EnsureState(mode)
	local function Positive(value, fallback)
		value = tonumber(value)
		if not value or value ~= value or value <= 0 or value == math.huge then return fallback end
		return value
	end
	mode.GuardArrival = Positive(mode.GuardArrival, 210)
	mode.GuardIntroDuration = Positive(mode.GuardIntroDuration, 10)
	mode.GuardPreroll = Positive(mode.GuardPreroll, 2)
	mode.ExtractionWindow = Positive(mode.ExtractionWindow, 120)
	mode.Zombies = mode.Zombies or {}
end

-- Tells admins when a point group the mode needs hasn't been set on this map.
local function WarnMissingPoints(mode)
	local missing = {}

	if mode.NoExtraction then
		missing[#missing + 1] = "zzombiesextraction (survivors are rescued where they stand)"
	end

	if #GetPoints("zzombiesguard") == 0 then
		missing[#missing + 1] = "zzombiesguard (the National Guard will use a random spawn)"
	end

	if #GetPoints("zzombiesspawn") == 0 then
		missing[#missing + 1] = "zzombiesspawn (zombies use random spawns / navmesh)"
	end

	if #missing == 0 then return end

	local msg = "[Zombie Survival] No points set for: " .. table.concat(missing, "; ") .. ". Use the zbattle toolgun."
	print(msg)

	for _, ply in player.Iterator() do
		if ply:IsAdmin() then ply:ChatPrint(msg) end
	end
end

function MODE:Intermission()
	EnsureState(self)
	lootPool = nil
	self.GroundExtraction = #GetPoints("zzombiesgroundextraction") > 0
	self.NoExtraction = not self.GroundExtraction and #GetPoints("zzombiesextraction") == 0
	SetGlobalBool("ZZ_GroundExtraction", self.GroundExtraction)
	SetGlobalBool("ZZ_NoExtraction", self.NoExtraction)
	if IsValid(self.ExfilHelicopter) then self.ExfilHelicopter:Remove() end
	self.ExfilHelicopter, self.ExfilPoint, self.NextExfilAttempt = nil, nil, nil
	SetGlobalEntity("ZZ_ExfilHelicopter", NULL)
	for _, ply in player.Iterator() do ply.ZZGuardReserved = nil ZZClearZombie(ply) end
	RemoveZombies(self)
	game.CleanUpMap()

	self.OperationFailed = false
	self.TimeUp = false
	self.Rescued = false
	self.GuardPrepared = false
	self.GuardAnnounced = false
	self.GuardSpawned = false
	self.GuardList = {}
	self.TestCaller = nil
	self.TestGuardUntil = nil
	self.Extracted = 0
	self.AllSurvivorsExtracted = false
	self.NextZombieSpawn = 0
	self.NextDirectorThink = 0
	self.NextDrive = 0
	self.ZombieSpots = nil

	for _, ply in player.Iterator() do
		ply.ZZ_Extracted = nil
		ply.ZZ_ExtractStart = nil
		ply:SetNetVar("ZZ_ExtractStart", 0)
	end

	self.ROUND_TIME = self.GuardArrival + self.GuardIntroDuration + self.ExtractionWindow + 30

	zb.START_TIME = CurTime() + FIRST_PREROUND
	hg.UpdateRoundTime(self.ROUND_TIME, CurTime(), zb.START_TIME)

	-- ZZ_Phase / ZZ_PhaseEnd / ZZ_CooldownEnd stay at 1 / 0 / 0: no phases, and with no phase
	-- running the old player-zombie respawn (sh_chud_zombie_classes.lua) never switches on.
	SetGlobalInt("ZZ_Phase", 1)
	SetGlobalFloat("ZZ_PhaseStart", CurTime())
	SetGlobalFloat("ZZ_RoundStart", 0)
	SetGlobalFloat("ZZ_PhaseEnd", 0)
	SetGlobalFloat("ZZ_CooldownEnd", 0)
	SetGlobalFloat("ZZ_ExtractETA", 0)
	SetGlobalFloat("ZZ_ExtractDeadline", 0)
end

-- Everybody is a survivor. A few start with the barricade tool.
function MODE:GiveEquipment()
	local builders = {}

	for _, ply in player.Iterator() do
		if ply:Team() == TEAM_SPECTATOR then continue end

		ply:SetupTeam(0)
		zb.GiveRole(ply, "Survivor", Color(90, 200, 110))
		if ply:Alive() then builders[#builders + 1] = ply end

		net.Start("zzombies_start")
			net.WriteBool(false)
		net.Send(ply)
	end

	for _ = 1, math.min(3, #builders) do
		local builder = table.remove(builders, math.random(#builders))
		builder:Give("weapon_xdebarricade")
	end
end

function MODE:RoundStart()
	EnsureState(self)
	local now = CurTime()

	self.ZombieSpots = BuildSpawnSpots()
	self.NextZombieSpawn = now + 5 -- a few seconds to get your bearings

	SetGlobalFloat("ZZ_RoundStart", now)
	SetGlobalFloat("ZZ_ExtractETA", now + self.GuardArrival)
	SetGlobalFloat("ZZ_ExtractDeadline", 0)

	WarnMissingPoints(self)
	if #self.ZombieSpots == 0 then
		print("[Zombie Survival] This map has no spawn points or navmesh to put zombies on.")
	end
end

-- No extraction points: everyone still standing when the window closes is rescued.
local function RescueRemaining(mode)
	for _, ply in ipairs(AliveSurvivors()) do
		mode.Extracted = (mode.Extracted or 0) + 1
		zb.GiveRole(ply, "Survivor", Color(90, 200, 110))
	end
	mode.Rescued = true
end

function MODE:RoundThink()
	EnsureState(self)
	UpdateDirector(self)
	UpdateGuardSequence(self)

	if not self.NoExtraction then UpdateExtraction(self) end

	if zb.ROUND_STATE == 1 and CurrentRound() == self and (self.Extracted or 0) > 0
		and #AliveSurvivors() == 0 then
		self.AllSurvivorsExtracted = true
		self.OperationFailed = false
		zb:EndRound()
	end
end

function MODE:ShouldRoundEnd()
	if IsValid(self.ExfilHelicopter) and (#self.ExfilHelicopter:Passengers() > 0
		or self.ExfilHelicopter.State == "departing") then return false end
	if self.AllSurvivorsExtracted or ((self.Extracted or 0) > 0 and #AliveSurvivors() == 0) then
		self.OperationFailed = false
		return true
	end
	-- The admin guard test must not be cut short by an empty field.
	if self.TestGuardUntil and CurTime() < self.TestGuardUntil then
		return false
	end

	if #AliveSurvivors() == 0 then
		self.OperationFailed = (self.Extracted or 0) == 0
		return true
	end

	local deadline = GetGlobalFloat("ZZ_ExtractDeadline", 0)
	if deadline > 0 and CurTime() >= deadline then
		if self.NoExtraction then RescueRemaining(self) end
		self.TimeUp = true
		self.OperationFailed = (self.Extracted or 0) == 0
		return true
	end

	return false
end

function MODE:EndRound()
	for _, ply in player.Iterator() do
		if ply.ZZExfilPreviousTeam ~= nil then ply:SetTeam(ply.ZZExfilPreviousTeam) end
	end
	if IsValid(self.ExfilHelicopter) then self.ExfilHelicopter:Remove() end
	self.ExfilHelicopter, self.ExfilPoint, self.NextExfilAttempt = nil, nil, nil
	SetGlobalEntity("ZZ_ExfilHelicopter", NULL)
	for _, ply in player.Iterator() do ply.ZZGuardReserved = nil ZZClearZombie(ply) end
	self.TestGuardUntil = nil

	-- Everything below is cleanup. A problem in it must never stop the round from ending,
	-- so it is guarded and reports to the console instead.
	local ok, err = pcall(function()
		RemoveZombies(self)

		for _, ply in player.Iterator() do
			ply.ZZ_ExtractStart = nil
			ply:SetNetVar("ZZ_ExtractStart", 0)
		end

		SetGlobalFloat("ZZ_RoundStart", 0)
		SetGlobalFloat("ZZ_ExtractETA", 0)
		SetGlobalFloat("ZZ_ExtractDeadline", 0)

		if self.OperationFailed then
			PrintMessage(HUD_PRINTTALK, self.TimeUp and "Zombie Survival failed. Nobody made it out." or "Zombie Survival failed. No survivors left.")
		elseif self.Rescued then
			PrintMessage(HUD_PRINTTALK, "Zombie Survival complete. The National Guard rescued " .. self.Extracted .. " survivor(s).")
		else
			PrintMessage(HUD_PRINTTALK, "Zombie Survival complete. " .. (self.Extracted or 0) .. " survivor(s) extracted.")
		end
	end)

	if not ok then
		print("[Zombie Survival] EndRound cleanup error: " .. tostring(err))
	end
end

function MODE:GetTeamSpawn()
	-- Survivors are team 0, the National Guard team 1. Both reuse the shared TDM spawn points
	-- when they spawn normally; the guard is moved to zzombiesguard when it arrives.
	return zb.TranslatePointsToVectors(zb.GetMapPoints("HMCD_TDM_T")), zb.TranslatePointsToVectors(zb.GetMapPoints("HMCD_TDM_CT"))
end

function MODE:CanLaunch()
	local activePlayers = 0

	for _, ply in player.Iterator() do
		if ply:Team() ~= TEAM_SPECTATOR then
			activePlayers = activePlayers + 1
		end
	end

	return activePlayers >= 2
end

-- Admin tools. These are ULX commands (libraries/sh_ulxcommands.lua):
--   !zzarrival     brings the National Guard in now
--   !zztestguard   runs the National Guard arrival with you in it
--   !zzspawn [n]   spawns n zombies around the players
--   !zzmaxzombies  sets the most zombies alive at once
MODE.Admin = {}

function MODE.Admin.Arrival(ply)
	if not ModeActive() or zb.ROUND_STATE ~= 1 then return false, "No Zombie Survival round is running." end
	if MODE.GuardPrepared then return false, "The National Guard is already on the way." end
	SetGlobalFloat("ZZ_ExtractETA", CurTime() + MODE.GuardPreroll + 3)
	return true
end

-- Runs the whole National Guard arrival right now, with the caller as one of the guard
-- (removed from play first if alive).
function MODE.Admin.TestGuard(ply)
	if not ModeActive() or zb.ROUND_STATE ~= 1 then return false, "Start a Zombie Survival round first." end

	MODE.GuardPrepared = false
	MODE.GuardAnnounced = false
	MODE.GuardSpawned = false
	MODE.GuardList = {}
	MODE.TestCaller = IsValid(ply) and ply or nil

	local eta = CurTime() + MODE.GuardPreroll + 0.5
	MODE.TestGuardUntil = eta + MODE.GuardIntroDuration + 20

	SetGlobalFloat("ZZ_ExtractDeadline", 0)
	SetGlobalFloat("ZZ_ExtractETA", eta)
	return true
end

function MODE.Admin.Spawn(ply, count)
	if not ModeActive() or zb.ROUND_STATE ~= 1 then return false, "No Zombie Survival round is running." end
	local targets = ZombieTargets()
	if #targets == 0 then return false, "Nobody is alive to spawn zombies around." end
	MODE.ZombieSpots = MODE.ZombieSpots or BuildSpawnSpots()
	local spawned = 0
	for _ = 1, math.Clamp(count or 1, 1, 30) do
		local pos = FindZombieSpot(MODE, targets)
		if not pos then break end
		if SpawnZombie(MODE, pos, 1, targets) then spawned = spawned + 1 end
	end
	if spawned == 0 then return false, "No free zombie spot right now." end
	return true, spawned
end

function MODE.Admin.SetMax(ply, amount)
	zombieCapConVar:SetInt(amount)
	return true
end
