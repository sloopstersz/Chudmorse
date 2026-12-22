-- Professional, server side: ALT + E, the choke hold, unarmed takedowns and which execution is played.
-- See lua/autorun/sh_chud_professional.lua for what it does as a whole.
if not SERVER then return end

AddCSLuaFile("autorun/sh_chud_professional.lua")
AddCSLuaFile("autorun/client/cl_chud_professional.lua")
AddCSLuaFile("autorun/client/cl_chud_professional_weapon.lua")

local P = ChudPro
local FLAGS = bit.bor(FCVAR_ARCHIVE, FCVAR_REPLICATED)
local cooldown = CreateConVar("chud_prof_cooldown", "20", FLAGS, "Professional: seconds between two executions", 0, 300)
local grabcd = CreateConVar("chud_prof_grab_cooldown", "3", FLAGS, "Professional: seconds until he can grab somebody again after letting go", 0, 60)
local old = CreateConVar("chud_prof_manhunt1", "1", FLAGS, "Professional: also play the Manhunt 1 executions", 0, 1)

util.AddNetworkString("ChudPro_Shot")
util.PrecacheModel(P.Rigs.a)
util.PrecacheModel(P.Rigs.v)

-- choking, the same as it was for the Brawler
local O2_DRAIN = 2.5 -- the victim's air per second (full is about 30)
local STAMINA_DRAIN = 7
local PAIN = 3
local ESCAPE, ESCAPE_BACK, FREE = 40, 60, 100 -- mashing E or SPACE: per second, lost per second without, needed to break free
local DOWN_MUL, TAPED_MUL = 0.5, 0.4 -- harder when he was lying down or has his hands or legs taped
local VOICE = { "painSounds/fiberWire1.mp3", "painSounds/fiberWire2.mp3" }

local grabs = {} -- [attacker] = grab
P.Grabs = grabs

local function hands(ply)
	local wep = hg.GetHandsWeapon and hg.GetHandsWeapon(ply)
	return IsValid(wep) and wep or ply:GetWeapon("weapon_hands_sh")
end

local function emptyHands(ply)
	local wep, active = hands(ply), ply:GetActiveWeapon()
	if IsValid(active) and active ~= wep and active.RemoveFake then active:RemoveFake() end
	if IsValid(wep) then
		ply:SetActiveWeapon(wep)
		ply.ActiveWeapon = wep
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Death by hand, credited to the killer
------------------------------------------------------------------------------------------------------------------------
local function floppyNeck(rag)
	if not IsValid(rag) then return end
	local hb, sb = rag:LookupBone("ValveBiped.Bip01_Head1"), rag:LookupBone("ValveBiped.Bip01_Spine2")
	if not hb or not sb then return end
	local head, spine = rag:TranslateBoneToPhysBone(hb), rag:TranslateBoneToPhysBone(sb)
	if head < 0 or spine < 0 or head == spine then return end
	local ph, ps = rag:GetPhysicsObjectNum(head), rag:GetPhysicsObjectNum(spine)
	if not IsValid(ph) or not IsValid(ps) then return end

	rag:RemoveInternalConstraint(head)
	local at = WorldToLocal(ph:GetPos() + ph:GetAngles():Forward() * -2 + ph:GetAngles():Up() * -1.5, angle_zero, ps:GetPos(), ps:GetAngles())
	constraint.AdvBallsocket(rag, rag, spine, head, at, nil, 0, 0, -55, -90, -50, 55, 35, 50, 0, 0, 0, 0, 0)
end

-- Z-City keeps who hurt whom in its harm record: that is where the round summary and the points get the killer from
local function credit(g, harm, group)
	local ply, victim, rag = g.ply, g.victim, g.rag
	if not IsValid(ply) or not IsValid(victim) then return end

	local wep = ply:GetActiveWeapon()
	local dmg = DamageInfo()
	dmg:SetAttacker(ply)
	dmg:SetInflictor(IsValid(wep) and wep or ply)
	dmg:SetDamage(harm)
	dmg:SetDamageType(DMG_CLUB)
	dmg:SetDamagePosition(IsValid(rag) and rag:GetPos() or victim:GetPos())

	local ok, err = pcall(hook.Run, "HomigradDamage", victim, dmg, group, IsValid(rag) and rag or victim, harm)
	if not ok then ErrorNoHalt("[Professional] the harm could not be recorded: " .. tostring(err) .. "\n") end
end

local function kill(g)
	if g.dead then return end
	g.dead = true

	local ply, victim, rag = g.ply, g.victim, g.rag
	if not IsValid(victim) or not victim:Alive() then return end

	local neck = g.clip ~= "kill_3" -- that one breaks the back
	local org = victim.organism
	if org then
		if neck then org.spine3 = 1 else org.spine2 = 1 end
	end

	credit(g, (zb and zb.MaximumHarm) or 10, neck and HITGROUP_HEAD or HITGROUP_CHEST)
	if neck and IsValid(ply) then hook.Run("ChudAchievementNeckSnap", ply, victim) end

	victim:Kill()

	if neck then
		timer.Simple(0.1, function()
			local body = IsValid(victim) and victim:GetNWEntity("RagdollDeath") or nil
			pcall(floppyNeck, IsValid(body) and body or rag)
		end)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- The hold
------------------------------------------------------------------------------------------------------------------------
local function release(g, getup)
	if g.over then return end
	g.over = true
	if grabs[g.ply] == g then grabs[g.ply] = nil end

	-- interrupted after the neck went: he does not survive that
	if g.broken then kill(g) end

	local ply, victim, rag, pair = g.ply, g.victim, g.rag, g.pair

	if IsValid(pair) then
		pair:LetGo()
		-- the clients ease out of the last pose, so they need the entity a moment longer
		pair:SetOver(true)
		SafeRemoveEntityDelayed(pair, 0.1)
	end

	if IsValid(ply) then
		ply:SetNWEntity("ChudProPair", NULL)
		ply.ChudProGrabCD = CurTime() + grabcd:GetFloat()
	end

	if IsValid(rag) then
		rag.StrangleLocked = nil
		rag.LootingDisabled = g.loot
		if g.voice then rag:StopSound(g.voice) end

		-- not back in the way before they are apart
		timer.Simple(1, function()
			if IsValid(rag) and not rag.ChudProHeld then rag:SetCollisionGroup(g.group or COLLISION_GROUP_WEAPON) end
		end)
		rag.ChudProHeld = nil
	end

	if not IsValid(victim) then return end
	victim:SetNWEntity("ChudProPair", NULL)
	victim.BeingVictimOfChoke = false

	if victim:Alive() then
		if hg.SetFreemove and IsValid(victim.FakeRagdoll) then hg.SetFreemove(victim, true) end
		if getup then
			timer.Simple(0.4, function()
				if IsValid(victim) and victim:Alive() and IsValid(victim.FakeRagdoll) and not victim.BeingVictimOfChoke
					and victim.organism and not victim.organism.otrub then hg.FakeUp(victim) end
			end)
		end
	end
end

function P.Release(ply)
	local g = grabs[ply]
	if g then release(g) end
end

local function start(ply, victim)
	local org = victim.organism
	if not org or not ply.organism then return end

	local was = IsValid(victim.FakeRagdoll)
	if not was then hg.Fake(victim, nil, nil, true) end
	local rag = victim.FakeRagdoll
	if not IsValid(rag) then return end

	local set = P.SetOf(ply, victim)
	local a, v = P.Sides(set)

	local pair = ents.Create("chud_takedown")
	if not IsValid(pair) then return end
	pair.RigModel = P.Rigs[v]
	pair:SetPos(P.Origin(ply:GetPos(), ply:EyeAngles().y, "grab", set, true))
	pair:SetAngles(Angle(0, ply:EyeAngles().y, 0))
	pair:Spawn()
	pair:SetAttacker(ply)
	pair:SetVictim(victim)
	pair:SetSet(set)
	pair:Play("grab")
	pair:Hold(rag, was and 0.5 or 0.3)

	local g = {
		ply = ply, victim = victim, rag = rag, pair = pair, set = set, clip = "grab", t0 = CurTime(),
		group = rag:GetCollisionGroup(), loot = rag.LootingDisabled, fight = 0,
		mul = (was and DOWN_MUL or 1) * ((victim:GetNetVar("ducttaped_hands", false) or victim:GetNetVar("ducttaped_legs", false)) and TAPED_MUL or 1),
	}
	grabs[ply] = g

	rag.StrangleLocked = true
	rag.LootingDisabled = true
	rag.ChudProHeld = true
	rag:SetCollisionGroup(COLLISION_GROUP_WORLD)
	if hg.SetFreemove then hg.SetFreemove(victim, false) end
	emptyHands(victim)

	victim.BeingVictimOfChoke = true
	victim:SetNWEntity("ChudProPair", pair)
	ply:SetNWEntity("ChudProPair", pair)
	victim:ViewPunch(Angle(0, -10, -10))
	return true
end
P.StartGrab = start

local function choke(g, dt)
	local victim, rag, org = g.victim, g.rag, g.victim.organism
	if not org then return end
	local now = CurTime()

	org.choking = true
	org.beingchoked = now
	org.painadd = (org.painadd or 0) + dt * PAIN
	if istable(org.o2) and org.o2[1] then org.o2[1] = math.max(org.o2[1] - dt * O2_DRAIN, 0) end
	if istable(org.stamina) then org.stamina.subadd = (org.stamina.subadd or 0) + dt * STAMINA_DRAIN end

	if now >= (g.nextCredit or 0) then
		g.nextCredit = now + 5
		credit(g, 1, HITGROUP_HEAD)
	end

	if not org.otrub and now >= (g.nextVoice or 0) then
		g.voice = VOICE[math.random(#VOICE)]
		rag:EmitSound(g.voice, 72, math.Clamp(victim.VoicePitch or 100, 85, 115), 0.9, CHAN_VOICE)
		local dur = SoundDuration(g.voice)
		g.nextVoice = now + (dur > 0 and dur or 2) + 0.3
	end
end

local function takedown(g)
	local ply, pair = g.ply, g.pair
	local pool = {}
	for _, clip in ipairs(P.Kills) do
		if clip ~= ply.ChudProLastKill then pool[#pool + 1] = clip end
	end

	local clip = pool[math.random(#pool)]
	ply.ChudProLastKill = clip
	g.clip, g.t0 = clip, CurTime()

	-- from here on it stays in this spot, and he ends where the animation puts him
	local yaw = ply:EyeAngles().y
	pair:SetPos(P.Origin(ply:GetPos(), yaw, clip, g.set))
	pair:SetAngles(Angle(0, yaw, 0))
	g.stand = P.Feet(pair:GetPos(), yaw, clip, g.set, true)
	pair:SetFighting(false)
	pair:Play(clip)
	if g.voice then g.rag:StopSound(g.voice) end

	local org = ply.organism
	if org and org.stamina then org.stamina.subadd = (org.stamina.subadd or 0) + 20 end
end

local function finish(g)
	local ply, low, high = g.ply, g.ply:GetHull()
	local to = g.stand
	release(g)
	if not IsValid(ply) or not to then return end

	-- only as far as there is room, and not over an edge
	local t = util.TraceHull({ start = ply:GetPos() + Vector(0, 0, 2), endpos = to + Vector(0, 0, 2), mins = low, maxs = high, mask = MASK_PLAYERSOLID,
		filter = function(e) return not (e:IsPlayer() or e:IsNPC() or e:IsRagdoll()) end })
	if t.StartSolid then return end
	local down = util.TraceHull({ start = t.HitPos, endpos = t.HitPos - Vector(0, 0, 20), mins = low, maxs = high, mask = MASK_PLAYERSOLID,
		filter = function(e) return not (e:IsPlayer() or e:IsNPC() or e:IsRagdoll()) end })
	if down.Hit and not down.StartSolid then ply:SetPos(down.HitPos) end
end

local function broken(g)
	local ply, victim, rag = g.ply, g.victim, g.rag
	if not IsValid(ply) or not ply:Alive() or not IsValid(g.pair) or not IsValid(rag) or not IsValid(victim) then return true end
	if not g.dead and victim.FakeRagdoll ~= rag then return true end
	if IsValid(ply.FakeRagdoll) or not ply.organism or ply.organism.otrub or ply:InVehicle() then return true end
	return not P.HasHands(ply)
end

local function think(g)
	local ply, victim, rag, pair = g.ply, g.victim, g.rag, g.pair
	if broken(g) then release(g) return end
	if not g.dead and not victim:Alive() then release(g) return end -- choked to death, or killed by somebody else

	-- his player goes where his body goes
	if not g.dead then
		local hb = rag:LookupBone("ValveBiped.Bip01_Head1")
		local at = hb and rag:GetBonePosition(hb) or rag:GetPos()
		if util.IsInWorld(at) then victim:SetPos(at) end
		if victim:GetActiveWeapon() ~= hands(victim) then emptyHands(victim) end
	end

	local t, dt = CurTime() - g.t0, FrameTime()

	if g.clip == "grab" then
		choke(g, dt)
		if t >= P.Duration("grab") then
			g.clip, g.t0 = "hold", CurTime()
			pair:Play("hold")
		end
		return
	end

	if g.clip == "hold" then
		choke(g, dt)

		local conscious = victim.organism and not victim.organism.otrub
		local fighting = conscious and (victim:KeyDown(IN_USE) or victim:KeyDown(IN_JUMP))
		g.fight = fighting and g.fight + dt * ESCAPE * g.mul or math.max(g.fight - dt * ESCAPE_BACK, 0)
		if pair:GetFighting() ~= fighting then pair:SetFighting(fighting and true or false) end
		pair:SetStruggle(math.Round(math.Clamp(g.fight / FREE, 0, 1), 2))

		if g.fight >= FREE then
			release(g, true)
			ply:ViewPunch(Angle(-6, 8, 4))
			return
		end

		local key = g.key
		g.key = nil
		if key == IN_ATTACK2 then release(g, true) return end
		if key == IN_USE then takedown(g) end
		return
	end

	local clip, f = P.Clip(g.clip), t * P.FPS
	if f >= clip.snap then g.broken = true end
	if f >= clip.limp and not g.dead then
		kill(g)
		pair:LetGo()
	end
	if f >= clip.done then finish(g) end
end

-- one place for all of it, once per server tick
hook.Add("Think", "ChudProfessional", function()
	for _, ply in ipairs(table.GetKeys(grabs)) do
		local g = grabs[ply]
		if g then
			local ok, err = pcall(think, g)
			if not ok then
				ErrorNoHalt("[Professional] " .. tostring(err) .. "\n")
				pcall(release, g)
			end
		end
	end
end)

hook.Add("Should Fake Up", "ChudProfessional", function(ply)
	if ply.BeingVictimOfChoke then return false end
end)

hook.Add("CanControlFake", "ChudProfessional", function(ply)
	if ply.BeingVictimOfChoke then return false end
end)

hook.Add("PlayerSwitchWeapon", "ChudProfessional", function(ply, _, new)
	if ply.BeingVictimOfChoke and IsValid(new) and new ~= hands(ply) then return true end
end)

hook.Add("PlayerUse", "ChudProfessional", function(ply)
	if grabs[ply] or ply.BeingVictimOfChoke then return false end
end)

hook.Add("ZB_CanLootInventory", "ChudProfessional", function(ply, ent)
	local who = P.OwnerOf(ent)
	if grabs[ply] or ply.BeingVictimOfChoke or (who and who.BeingVictimOfChoke) then return ply, ent, false end
end)

hook.Add("PlayerDisconnected", "ChudProfessional", function(ply)
	for _, g in pairs(grabs) do
		if g.ply == ply or g.victim == ply then release(g) break end
	end
end)

local function letAllGo()
	for _, ply in ipairs(table.GetKeys(grabs)) do release(grabs[ply]) end
end
hook.Add("PreCleanupMap", "ChudProfessional", letAllGo)

-- nothing may follow him into his next life (getting up from a ragdoll also "spawns" him: that does not count)
hook.Add("PlayerSpawn", "ChudProfessional", function(ply)
	if OverrideSpawn then return end
	P.Release(ply)
	ply.BeingVictimOfChoke = nil
	ply.ChudProGrabCD, ply.MH_ExecCD, ply.MH_Doom = nil, nil, nil
	ply:SetNWFloat("ChudProCD", 0)
	if ply.BrawlerMeleeApplied then
		ply.MeleeDamageMul = nil
		ply.BrawlerMeleeApplied = nil
	end
end)

------------------------------------------------------------------------------------------------------------------------
-- Executions with a weapon. Charging, the animations and the gore are in miaushow_mh2z_server.lua and manhunt_kills.lua,
-- this decides who may do one and which one it is.
------------------------------------------------------------------------------------------------------------------------
MH2Z = MH2Z or {}
MH = MH or {}
local M = MH2Z

M.MayExecute = P.Is
MH.MayExecute = P.Is

local function coolingDown(ply)
	local left = (ply.MH_ExecCD or 0) - CurTime()
	if left > 0 then return "you need " .. math.ceil(left) .. " more seconds before the next execution" end
end

-- a gun has to have a round in it (none is used up)
local function empty(wep)
	if not wep.ishgweapon or not wep.Primary then return false end
	local size = wep.Primary.ClipSize or -1
	return size > 0 and wep:Clip1() <= 0 and not wep.drawBullet
end

function M.Ready(ply, wep)
	if not P.Is(ply) then return "only the Professional can do executions" end
	if not IsValid(wep) or not P.CanExecuteWith(wep:GetClass()) then return "there is no execution with this" end
	return coolingDown(ply) or (empty(wep) and "it is not loaded") or nil
end

-- Everything this weapon can do at this stage, both games: { name, true for Manhunt 1 }
local function choices(ply, cls, stage, tier)
	local out, tired = {}, false

	for _, key in ipairs(P.Keys(cls) or {}) do
		local k, breath = M.StageOf(ply, key, stage)
		if k then out[#out + 1] = { k.seq, false } end
		tired = tired or breath == true
	end

	if tier and old:GetBool() then
		for _, name in ipairs(P.OldKills(cls, tier)) do
			if MH.CanAfford and MH.CanAfford(ply, name) then out[#out + 1] = { name, true } else tired = true end
		end
	end

	return out, tired
end

-- name, stage, true for Manhunt 1; or nil and why not
function M.Choose(ply, cls, tier, midair)
	local order = {}
	if midair then order[1] = "jump" end
	for i = tier, 1, -1 do order[#order + 1] = i end
	for i = tier + 1, 3 do order[#order + 1] = i end

	local tired = false
	for _, i in ipairs(order) do
		local stage = i == "jump" and "jump" or P.Stages[i]
		local list, breath = choices(ply, cls, stage, i ~= "jump" and i or nil)
		tired = tired or breath

		if #list > 1 then -- not the same one twice in a row
			for n = #list, 1, -1 do
				if list[n][1] == ply.ChudProLastExec then table.remove(list, n) end
			end
		end
		if #list > 0 then
			local c = list[math.random(#list)]
			return c[1], stage, c[2]
		end
	end

	return nil, tired and "you are out of breath" or "there is no execution with this"
end

-- a Manhunt 1 victim who is somehow still breathing afterwards
function MH.FinishOff(killer, victim)
	local rag = victim.FakeRagdoll
	credit({ ply = killer, victim = victim, rag = rag }, (zb and zb.MaximumHarm) or 10, HITGROUP_CHEST)
	victim:Kill()
end

function M.OnExecuted(ply, target, name)
	ply.ChudProLastExec = name
	ply.MH_ExecCD = CurTime() + cooldown:GetFloat()
	ply:SetNWFloat("ChudProCD", ply.MH_ExecCD)
end

-- a shot goes off in the animation: everybody sees the flash at the muzzle of the gun he holds
function M.OnShot(ply, wep)
	if not IsValid(wep) or not wep.ishgweapon then return end
	net.Start("ChudPro_Shot")
	net.WriteEntity(ply)
	net.SendPVS(ply:GetPos())
end

------------------------------------------------------------------------------------------------------------------------
-- ALT + E
------------------------------------------------------------------------------------------------------------------------
local function free(ply)
	if not ply:Alive() or not ply.organism or ply.organism.otrub or ply:InVehicle() then return false end
	if IsValid(ply.FakeRagdoll) or ply.BeingVictimOfChoke or grabs[ply] then return false end
	return not M.Busy(ply)
end

hook.Add("KeyPress", "ChudProfessional", function(ply, key)
	local g = grabs[ply]
	if g then
		if g.clip == "hold" and (key == IN_USE or key == IN_ATTACK2) then g.key = key end
		return
	end

	if key == IN_ATTACK2 and M.Charging(ply) then M.StopCharge(ply) return end
	if key ~= IN_USE or not ply:KeyDown(IN_WALK) or not P.Is(ply) or not free(ply) then return end

	if P.HasHands(ply) then
		if (ply.ChudProGrabCD or 0) > CurTime() or not ply:OnGround() then return end
		local who, rag = P.Target(ply, P.REACH)
		if who and P.CanGrab(ply, who, rag) and not M.Busy(who) then start(ply, who) end
		return
	end

	M.HoldStart(ply)
end)

-- let go of either key: execute
hook.Add("PlayerPostThink", "ChudProfessional", function(ply)
	if not M.Charging(ply) then return end
	if not P.Is(ply) or IsValid(ply.FakeRagdoll) or not ply.organism or ply.organism.otrub then M.StopCharge(ply) return end
	if not ply:KeyDown(IN_USE) or not ply:KeyDown(IN_WALK) then M.HoldRelease(ply) end
end)

------------------------------------------------------------------------------------------------------------------------
-- Admin tools
------------------------------------------------------------------------------------------------------------------------
-- chud_prof_test: be the Professional in any mode, to try things out (again to stop)
concommand.Add("chud_prof_test", function(ply)
	if not IsValid(ply) or not ply:IsSuperAdmin() then return end
	local on = not ply:GetNWBool("ChudProTest", false)
	ply:SetNWBool("ChudProTest", on)
	ply:ChatPrint(on and "[Professional] test mode on: ALT + E works in every mode" or "[Professional] test mode off")
end)

-- chud_prof_weapons: which weapon plays which executions
concommand.Add("chud_prof_weapons", function(ply)
	if IsValid(ply) and not ply:IsAdmin() then return end
	local lines = {}
	for _, w in ipairs(weapons.GetList()) do
		local cls = w.ClassName
		if isstring(cls) and not string.EndsWith(cls, "_base") then
			local list = table.Copy(P.Keys(cls) or {})
			for tier = 1, 3 do
				for _, name in ipairs(P.OldKills(cls, tier)) do list[#list + 1] = name end
			end
			lines[#lines + 1] = string.format("%-34s %s", cls, #list > 0 and table.concat(list, ", ") or "-")
		end
	end
	table.sort(lines)
	for _, l in ipairs(lines) do
		if IsValid(ply) then ply:PrintMessage(HUD_PRINTCONSOLE, l) else print(l) end
	end
end)

hook.Add("Initialize", "ChudProfessional", function()
	for _, mdl in pairs(P.Rigs) do
		if not file.Exists(mdl, "GAME") then
			ErrorNoHalt("[Professional] " .. mdl .. " is missing: the choke hold has no animation. Is the content pack up to date?\n")
		end
	end
end)
