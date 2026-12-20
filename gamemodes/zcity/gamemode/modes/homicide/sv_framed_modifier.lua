-- Chudmorse: "Framed" is now a modifier that can roll on top of any homicide round
-- (standard, State of Emergency, Gun-Free Zone). When it rolls, a share of the bystanders
-- spawn as police officers with the old Framed cop kit. They still count as innocents for
-- the win check, so the murderer has to deal with them like everyone else.
--
--   zb_hmcd_framed_chance  chance a homicide round gets the modifier (0-1, default 0.15)
--   zb_hmcd_framed_cops    share of bystanders that become cops     (0-1, default 0.15)
--   zb_hmcd_framed_minplayers  fewest players for it to roll         (default 5)
--   hmcd_next_framed       (superadmin) force it on the next homicide round
local MODE = MODE

local framedChance = CreateConVar("zb_hmcd_framed_chance", "0.15", FCVAR_ARCHIVE, "Chance a homicide round rolls the Framed modifier", 0, 1)
local framedRatio = CreateConVar("zb_hmcd_framed_cops", "0.15", FCVAR_ARCHIVE, "Share of bystanders that spawn as cops in a Framed homicide round", 0, 1)
local framedMin = CreateConVar("zb_hmcd_framed_minplayers", "5", FCVAR_ARCHIVE, "Fewest players needed for the Framed modifier to roll", 2, 64)

local COP_COLOR = Color(15, 15, 255)

MODE.FramedForced = MODE.FramedForced or false

local function Participants()
	local list = {}
	for _, ply in player.Iterator() do
		if ply:Team() ~= TEAM_SPECTATOR then list[#list + 1] = ply end
	end
	return list
end

local function ClearFramed(ply)
	ply.isFramedCop = nil
	ply:SetNWBool("HMCD_FramedCop", false)
end

-- Called from MODE:Intermission once the submode is known.
function MODE:RollFramed()
	for _, ply in player.Iterator() do ClearFramed(ply) end

	local forced = MODE.FramedForced
	MODE.FramedForced = false

	local active = forced or (#Participants() >= framedMin:GetInt() and math.Rand(0, 1) < framedChance:GetFloat())
	self.FramedActive = active and true or false
	self.FramedForcedThisRound = forced and true or false
	SetGlobalBool("HMCD_Framed", self.FramedActive)

	if self.FramedActive then
		timer.Simple(1.5, function()
			if MODE.FramedActive then PrintMessage(HUD_PRINTTALK, "Homicide: Framed - some of the bystanders are cops.") end
		end)
	end
end

-- Called from MODE.SpawnPlayers after the traitors and the gunner are known.
function MODE:AssignFramedCops()
	if not self.FramedActive then return end

	local bystanders = {}
	for _, ply in RandomPairs(Participants()) do
		if not ply.isTraitor and not ply.isGunner and (ply.afkTime2 or 0) <= 60 then
			bystanders[#bystanders + 1] = ply
		end
	end

	-- Keep at least two plain bystanders, otherwise it is not much of a crowd.
	-- When an admin forced Framed, one cop is enough even in a tiny lobby.
	local keep = self.FramedForcedThisRound and 0 or 2
	local count = math.min(math.max(1, math.ceil(#bystanders * framedRatio:GetFloat())), #bystanders - keep)
	if count <= 0 then
		self.FramedActive = false
		SetGlobalBool("HMCD_Framed", false)
		return
	end

	for i = 1, count do
		local ply = bystanders[i]
		ply.isFramedCop = true
		ply:SetNWBool("HMCD_FramedCop", true)
	end

	timer.Simple(2, function()
		if zb.ROUND_STATE ~= 1 or not MODE.FramedActive then return end
		PrintMessage(HUD_PRINTTALK, "FRAMED: " .. count .. (count == 1 and " cop is" or " cops are") .. " among the bystanders.")
	end)
end

-- Same kit the Framed cops had.
function MODE:EquipFramedCop(ply)
	ply:SetPlayerClass("police")

	local glock = ply:Give("weapon_glock17")
	if IsValid(glock) and glock:GetPrimaryAmmoType() >= 0 then
		ply:GiveAmmo(glock:GetMaxClip1() * 3, glock:GetPrimaryAmmoType(), true)
	end

	ply:Give("weapon_walkie_talkie")
	ply:Give("weapon_handcuffs")
	ply:Give("weapon_handcuffs_key")
	ply:Give("weapon_hg_tonfa")
	ply:Give("weapon_bandage_sh")

	local taser = ply:Give("weapon_taser")
	if IsValid(taser) and taser:GetPrimaryAmmoType() >= 0 then
		ply:GiveAmmo(taser:GetMaxClip1() * 2, taser:GetPrimaryAmmoType(), true)
	end

	if hg and hg.AddArmor then hg.AddArmor(ply, {"vest2"}) end

	local inv = ply:GetNetVar("Inventory")
	if istable(inv) then
		inv["Weapons"] = inv["Weapons"] or {}
		inv["Weapons"]["hg_flashlight"] = true
		ply:SetNetVar("Inventory", inv)
	end

	if ply.organism then ply.organism.recoilmul = 0.8 end
	ply:SetNetVar("CurPluv", "pluvberet")
end

function MODE:GiveFramedCopRole(ply)
	zb.GiveRole(ply, "Police Officer", COP_COLOR)
end

function MODE:ClearFramedState()
	self.FramedActive = false
	SetGlobalBool("HMCD_Framed", false)
	for _, ply in player.Iterator() do ClearFramed(ply) end
end

-- Cops who kill someone who wasn't a traitor lose a big chunk of karma, on top of the normal guilt.
local falseKillKarma = CreateConVar("zb_hmcd_framed_falsekill_karma", "45", FCVAR_ARCHIVE, "Karma a Framed cop loses for killing a non-traitor", 0, 200)

local function KillerOf(victim)
	local lastHit = victim.RSLastHit
	if lastHit and IsValid(lastHit.att) and (CurTime() - (lastHit.t or 0)) < 60 then return lastHit.att end

	local best, who = 0, nil
	for attacker, damage in pairs((zb.HarmDone and zb.HarmDone[victim]) or {}) do
		if IsValid(attacker) and attacker ~= victim and damage > best then best, who = damage, attacker end
	end
	return who
end

hook.Add("PlayerDeath", "HMCD_FramedFalseKill", function(victim, inflictor, attacker)
	if not MODE.FramedActive or zb.ROUND_STATE ~= 1 or (zb.CROUND_MAIN or zb.CROUND) ~= "hmcd" then return end
	if not IsValid(victim) or victim.isTraitor then return end

	-- Wait a moment so the harm tracking has the hit that did it.
	timer.Simple(0.1, function()
		if not IsValid(victim) then return end
		local killer = KillerOf(victim)
		if not IsValid(killer) and IsValid(attacker) and attacker:IsPlayer() then killer = attacker end
		if not IsValid(killer) or not killer:IsPlayer() or killer == victim then return end
		if not (killer.isFramedCop or killer.isPolice) or killer.isTraitor then return end

		local loss = falseKillKarma:GetFloat()
		killer.Karma = math.Clamp((killer.Karma or 100) - loss, -60, zb.MaxKarma or 120)
		killer:SetNetVar("Karma", killer.Karma)
		if zb.UpdateScoreboardKarma then zb.UpdateScoreboardKarma(killer) end
		killer:ChatPrint("You killed an innocent. -" .. math.Round(loss) .. " karma.")
	end)
end)

concommand.Add("hmcd_next_framed", function(ply)
	if IsValid(ply) and not ply:IsSuperAdmin() then return end
	MODE.FramedForced = true
	local msg = "The next homicide round will be Framed."
	if IsValid(ply) then ply:ChatPrint(msg) else print(msg) end
end)
