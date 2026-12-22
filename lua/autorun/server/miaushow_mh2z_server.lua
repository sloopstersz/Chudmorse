-- Manhunt 2 executions, made for Z-City by MiauShow (Workshop 3851877880). Built into Chudmorse for the
-- Professional traitor skillset (sh_chud_professional.lua decides who may use them and with which weapon).
-- Do not run the Workshop version next to this one.

if not SERVER then return end

MH2Z = MH2Z or {}
local M = MH2Z

AddCSLuaFile("autorun/miaushow_mh2z_data.lua")
AddCSLuaFile("autorun/miaushow_mh2z_gore.lua")
AddCSLuaFile("autorun/client/miaushow_mh2z_client.lua")
AddCSLuaFile("autorun/client/miaushow_mh2z_hold.lua")
AddCSLuaFile("autorun/client/miaushow_mh2z_raise.lua")
AddCSLuaFile("entities/mh2z_anim/shared.lua")
AddCSLuaFile("entities/mh2z_anim/cl_init.lua")

util.AddNetworkString("mh2z_black")
util.AddNetworkString("mh2z_cam")

local IsValid, CurTime, random = IsValid, CurTime, math.random

local FLAGS = bit.bor(FCVAR_ARCHIVE, FCVAR_REPLICATED)

local cv = {
	gore = CreateConVar("mh2z_gore", "1", FLAGS, "Blood, wounds and head hits in the executions (0 = nothing but the animation)"),
	decap = CreateConVar("mh2z_decap", "0", FLAGS, "Heads that go in an execution: 0 = Z-City's dismemberment with this addon's gore models (smashed head / cut-off head, mh2z_gore_*), 1 = Z-City's own head explosion (hg.ExplodeHead: kills at once, its own head model)"),
	npc = CreateConVar("mh2z_npc", "1", FLAGS, "Allow executions on NPCs"),
	quiet = CreateConVar("mh2z_npc_quiet", "1", FLAGS, "An NPC that is being executed makes no sound: no ouch lines, screams or death cry (0 = the game's own pain and death sounds)", 0, 1),
	debug = CreateConVar("mh2z_debug", "0", FLAGS, "Print which execution started"),
	blades = CreateConVar("mh2z_blades", "1", FLAGS, "Allow sharp executions"),
	blunt = CreateConVar("mh2z_blunt", "1", FLAGS, "Allow blunt executions"),
	guns = CreateConVar("mh2z_guns", "1", FLAGS, "Allow firearm executions"),
	white = CreateConVar("mh2z_stage_white", "1", FLAGS, "Allow white (hasty) executions"),
	yellow = CreateConVar("mh2z_stage_yellow", "1", FLAGS, "Allow yellow (violent) executions"),
	red = CreateConVar("mh2z_stage_red", "1", FLAGS, "Allow red (gruesome) executions"),
	jump = CreateConVar("chud_prof_jump", "1", FLAGS, "Allow jump executions (only while the killer is in the air)"),
	hold = CreateConVar("mh2z_hold", "1", FLAGS, "Hold ALT + E behind a victim to charge the execution, let go to execute. 0 = it starts at once (hasty)", 0, 1),
	hold_yellow = CreateConVar("chud_prof_violent_at", "1.25", FLAGS, "Seconds ALT + E has to be held for a violent (yellow) execution", 0.2, 30),
	hold_red = CreateConVar("chud_prof_gruesome_at", "2.5", FLAGS, "Seconds ALT + E has to be held for a gruesome (red) execution", 0.4, 60),
	hold_range = CreateConVar("chud_prof_range", "90", FLAGS, "How close (inches) to the victim an execution can be started", 60, 200),
	raise = CreateConVar("mh2z_hold_raise", "1", FLAGS, "While the execution key is held the killer slowly raises the weapon in his hand (until the red time; everybody sees it)", 0, 1),
	pulse = CreateConVar("mh2z_hold_pulse", "1", FLAGS, "While the execution key is held the killer's heartbeat slowly goes up (until the red time) and stays there until he lets go", 0, 1),
	pulse_max = CreateConVar("mh2z_hold_pulse_max", "240", FLAGS, "The heartbeat (beats per minute) the killer's heart has reached when the red time is up (a heart that beats faster already is left alone)", 80, 240),
	stamina = CreateConVar("mh2z_stamina", "1", FLAGS, "An execution costs Z-City stamina"),
	sack = CreateConVar("mh2z_sack", "1", FLAGS, "Plastic bag executions: the bag ends up over the victim's head"),
	sounds = CreateConVar("mh2z_sounds", "1", FLAGS, "Play the execution sounds"),
	volume = CreateConVar("mh2z_sound_volume", "1", FLAGS, "Execution sound volume (0-1)", 0, 1),
	hitsounds = CreateConVar("mh2z_hitsounds", "0", FLAGS, "Also play generic hit sounds on every hit (leave off when your own execution sounds are in)"),
	ghost = CreateConVar("mh2z_ghost", "5", FLAGS, "Seconds the ragdolls of the execution (the victim's and the killer's) stay out of everybody's way after it (0 = off)", 0, 30),
	credit = CreateConVar("mh2z_die_credit", "1", FLAGS, "The victim's death after the execution is a real kill by the killer (he gets the kill, points and frag); 0 = a plain Kill() command like before", 0, 1),
	die = CreateConVar("chud_prof_die", "1", FLAGS, "Seconds after an execution until the victim (a player) really dies (0 = off: he stays however Z-City leaves him, knocked out)", 0, 60),
	weaponblood = CreateConVar("mh2z_weaponblood", "1", FLAGS, "The weapon turns red with every hit"),
	black = CreateConVar("mh2z_black", "1", FLAGS, "The victim's screen goes black near the end"),
	force = CreateConVar("mh2z_force", "", 0, "Force one sequence for testing, for example mh_bat2 (empty = off)"),
	place_fwd = CreateConVar("mh2z_place_fwd", "0", FLAGS, "Move the whole execution forward (inches, negative = back), in the direction the victim faces", -60, 60),
	place_right = CreateConVar("mh2z_place_right", "0", FLAGS, "Move the whole execution to the victim's right (inches, negative = left)", -60, 60),
	place_up = CreateConVar("mh2z_place_up", "0", FLAGS, "Move the whole execution up (inches, negative = down)", -20, 20),
	place_yaw = CreateConVar("mh2z_place_yaw", "0", FLAGS, "Turn the whole execution around the victim (degrees)", -45, 45),
	place_align = CreateConVar("mh2z_place_align", "0", FLAGS, "The victim's first frame of the animation stands exactly where he stood (0 = the origin of the animation is the victim's position, like the BSMod version)"),
	place_report = CreateConVar("mh2z_place_report", "0", FLAGS, "Print into the console how every execution is placed (where the victim stood, where the animation starts, how far the bodies are from the animation)"),
	fingers = CreateConVar("mh2z_fingers", "1", FLAGS, "During an execution the fingers Z-City bends around the weapon in the hand are straightened (the Manhunt 2 weapon is held by the animation's hand)", 0, 1),
	rig_report = CreateConVar("mh2z_rig_report", "0", FLAGS, "Write data/mh2z_rig.txt in every execution: how the playermodels' skeletons sit against the animation skeleton (for twisted arms / hands)"),
}

local function rangeNow()
	return math.Clamp(cv.hold_range:GetFloat(), 60, 200)
end

local function bodyPos(ent)
	local rag = ent.FakeRagdoll

	if not IsValid(rag) and isfunction(ent.GetNWEntity) then
		rag = ent:GetNWEntity("FakeRagdoll")
	end

	if IsValid(rag) then
		return rag:GetPos()
	end
end

local function distanceTo(ply, target)
	local here = ply:GetPos()
	local d = target:GetPos():Distance(here)
	local body = bodyPos(target)

	if body then
		d = math.max(d, body:Distance(here))
	end

	return d
end
local BEHIND = -0.4
local live = {}
local scenes = {}

local seqSets = {}
local missingTold = {}

local function sequencesOf(mdl)
	if seqSets[mdl] ~= nil then
		return seqSets[mdl] or nil
	end

	seqSets[mdl] = false

	if not util.IsValidModel(mdl) then
		return nil
	end

	local e = ents.Create("prop_dynamic")

	if not IsValid(e) then
		return nil
	end

	e:SetModel(mdl)

	local list = e.GetSequenceList and e:GetSequenceList()

	e:Remove()

	if type(list) ~= "table" then
		return nil
	end

	local set = {}

	for _, name in pairs(list) do
		if type(name) == "string" then
			set[string.lower(name)] = true
		end
	end

	if not next(set) then
		return nil
	end

	seqSets[mdl] = set

	return set
end

function M.HasSequence(seq)
	local lc = string.lower(seq)

	for _, mdl in ipairs({ M.KILLER, M.VICTIM }) do
		local ok, set = pcall(sequencesOf, mdl)

		if ok and set and not set[lc] then
			if not missingTold[seq] then
				missingTold[seq] = true
				print("[Manhunt 2 Z-City] " .. seq .. " is not in the compiled models (" .. mdl .. "): run compile_all.bat. Until then this execution is left out.")
			end

			return false
		end
	end

	return true
end

local HEAVY = 2
local STAGE_COST = { white = 1.0, yellow = 1.4, red = 1.8, jump = 1.2 }

local function costOf(ply, k)
	local wep = ply:GetActiveWeapon()
	local per = (IsValid(wep) and wep.StaminaPrimary) or 10
	local cost = per * HEAVY * (STAGE_COST[k.stage] or 1)

	local org = ply.organism
	local max = org and org.stamina and org.stamina.max

	return max and math.min(cost, max * 0.6) or cost
end

local function stamina(ply)
	local org = ply.organism

	return org and org.stamina and org.stamina[1]
end

local function drain(ply, cost)
	local org = ply.organism

	if not org or not org.stamina then
		return
	end

	org.stamina.subadd = (org.stamina.subadd or 0) + cost
end

local function held(ply)
	return IsValid(ply) and ((ply.MH2Z_HoldUntil or 0) > CurTime() or (ply.MH_HoldUntil or 0) > CurTime())
end

local function ownerOf(ent)
	if not IsValid(ent) then
		return nil
	end

	if ent:IsPlayer() then
		return ent
	end

	return (hg and isfunction(hg.RagdollOwner) and hg.RagdollOwner(ent)) or ent.ply or ent
end

local function busy(ent)
	local ply = ownerOf(ent)

	return IsValid(ply) and (held(ply) or live[ply] ~= nil or live[ent] ~= nil)
end

hook.Add("Should Fake Up", "mh2z_hold", function(ply)
	if (ply.MH2Z_HoldUntil or 0) > CurTime() then
		return false
	end
end)

hook.Add("CanControlFake", "mh2z_hold", function(ply)
	if (ply.MH2Z_HoldUntil or 0) > CurTime() then
		return false
	end
end)

hook.Add("StartCommand", "mh2z_lock", function(ply, cmd)
	if (ply.MH2Z_HoldUntil or 0) > CurTime() then
		cmd:ClearButtons()
	end
end)

hook.Add("ZB_CanLootInventory", "mh2z_noloot", function(ply, ent, canloot)
	if busy(ply) or busy(ent) then
		return ply, ent, false
	end
end)

hook.Add("PlayerUse", "mh2z_nouse", function(ply, ent)
	if busy(ply) or busy(ent) then
		return false
	end
end)

hook.Add("EntityTakeDamage", "mh2z_nodamage", function(target, dmginfo)
	if not IsValid(target) then
		return
	end

	local ply = target:IsPlayer() and target or (IsValid(target.ply) and target.ply) or target

	if IsValid(ply) and (ply.MH2Z_HoldUntil or 0) > CurTime() then
		local scene = live[ply] or live[target]

		if scene and scene.letpass then
			return
		end

		return true
	end
end)

local function bodyOf(scene)
	return (IsValid(scene.vbody) and scene.vbody) or scene.victim
end

local function boneAt(scene, name)
	local ent = bodyOf(scene)

	if not IsValid(ent) then
		return nil
	end

	local b = ent:LookupBone("ValveBiped.Bip01_" .. (name or "Spine2"))
	local pos = b and ent:GetBonePosition(b)

	return pos or (ent:GetPos() + Vector(0, 0, 50)), ent
end

local function orgOf(scene)
	return IsValid(scene.victim) and scene.victim.organism
end

local FLESH = {
	"physics/flesh/flesh_squishy_impact_hard1.wav",
	"physics/flesh/flesh_squishy_impact_hard2.wav",
	"physics/flesh/flesh_squishy_impact_hard3.wav",
	"physics/flesh/flesh_squishy_impact_hard4.wav",
}

local BLUNT = {
	"physics/body/body_medium_impact_hard1.wav",
	"physics/body/body_medium_impact_hard3.wav",
	"physics/body/body_medium_impact_hard5.wav",
	"physics/body/body_medium_impact_hard6.wav",
}

local function gore(scene, bone, scale)
	local at, ent = boneAt(scene, bone)

	if not at then
		return
	end

	local ed = EffectData()
	ed:SetOrigin(at)
	ed:SetScale(scale or 4)
	ed:SetFlags(3)
	util.Effect("BloodImpact", ed)
	util.Decal("Blood", at, at - Vector(random(-20, 20), random(-20, 20), 80), ent)
end

local function wound(scene, bone, amount)
	local v = scene.victim

	if not IsValid(v) or not v.organism or not hg or not hg.organism or not isfunction(hg.organism.AddWoundManual) then
		return
	end

	hg.organism.AddWoundManual(v, amount, vector_origin, angle_zero, "ValveBiped.Bip01_" .. bone, CurTime())
end

local function hurt(scene, amount, dtype, bone)
	local body, victim = scene.vbody, scene.victim

	if not IsValid(victim) or not victim:Alive() then
		return
	end

	local into = victim

	if victim:IsPlayer() and IsValid(body) then
		into = body
	end

	if not victim:IsPlayer() then
		amount = math.min(amount, math.max(victim:Health() - 1, 0))
	end

	local killer = scene.killer
	local dmg = DamageInfo()
	dmg:SetAttacker(IsValid(killer) and killer or game.GetWorld())
	dmg:SetInflictor(IsValid(killer) and killer or game.GetWorld())
	dmg:SetDamage(amount)
	dmg:SetDamageType(dtype or DMG_CLUB)
	dmg:SetDamagePosition(boneAt(scene, bone) or into:GetPos())

	scene.letpass = true
	into:TakeDamageInfo(dmg)
	scene.letpass = nil
end

local function knockout(scene)
	local org = orgOf(scene)

	if not org then
		return
	end

	org.otrub = true
	org.disorientation = math.max(org.disorientation or 0, 15)
end

local function snap(scene, bone, snd)
	local at, ent = boneAt(scene, bone)

	if not at or not IsValid(ent) then
		return
	end

	sound.Play(snd, at, 100, random(94, 102), 1)
end

local function boneNameOf(m)
	return (M.GoreBones and M.GoreBones[m.b]) or "Spine2"
end

local function kindOf(scene)
	local w = M.Weapons[scene.kill.wep]

	return w and w.kind or "blunt"
end

local function isHeadHit(m)
	return m.h == 1 and m.k ~= 2 and (m.b == 1 or m.b == 2)
end

local function headHitFollows(scene, m)
	for _, o in ipairs(scene.kill.blood or {}) do
		if o ~= m and isHeadHit(o) and o.t > m.t then
			return true
		end
	end

	return false
end

local function onBlood(scene, m)
	if not cv.gore:GetBool() then
		return
	end

	local kind = kindOf(scene)
	local bone = boneNameOf(m)
	local s = m.s or 1

	if m.k == 1 and IsValid(scene.prop) and cv.weaponblood:GetBool() then
		scene.tint = math.min(1, (scene.tint or 0) + 0.14)

		local t = scene.tint
		scene.prop:SetColor(Color(255 - 100 * t, 255 - 205 * t, 255 - 210 * t, 255))
	end

	if M.Gore then
		M.Gore.Hit(scene, m)
	elseif m.h == 1 or m.k == 2 then
		gore(scene, bone, (m.k == 2) and 3 * s or 2 + 2 * s)
	end

	if m.k == 2 or m.h ~= 1 then
		return
	end

	if cv.hitsounds:GetBool() then
		local at = boneAt(scene, bone)

		if at then
			local set = (kind == "blunt") and BLUNT or FLESH
			sound.Play(set[random(#set)], at, 85, random(92, 108), 1)
		end
	end

	local spare = IsValid(scene.victim) and scene.victim:IsPlayer() and isHeadHit(m) and headHitFollows(scene, m)

	if kind == "blade" then
		wound(scene, bone, random(30, 60) * s)

		if not spare then
			hurt(scene, scene.perHit.blade, DMG_SLASH, bone)
		end
	elseif kind == "gun" then
		wound(scene, bone, random(25, 50) * s)

		if not spare then
			hurt(scene, scene.perHit.gun, DMG_BULLET, bone)
		end
	else
		wound(scene, bone, random(4, 10))

		if not spare then
			hurt(scene, scene.perHit.blunt, DMG_CLUB, bone)
		end
	end
end

local function onGib(scene)
	if not cv.gore:GetBool() then
		knockout(scene)

		return
	end

	local k = scene.kill
	local v = scene.victim
	local G = M.Gore

	if (cv.decap:GetBool() or not G) and IsValid(v) and v:IsPlayer() and not v.noHead and hg and isfunction(hg.ExplodeHead) then
		hg.ExplodeHead(v)
		snap(scene, "Head1", "physics/flesh/flesh_bloody_break.wav")
		gore(scene, "Head1", 12)

		return
	end

	snap(scene, "Head1", "physics/flesh/flesh_bloody_break.wav")

	local smashed = k.gtype == "destroy" or (not k.gtype and kindOf(scene) ~= "blade")

	if G and G.Gib(scene) and smashed then
		wound(scene, "Head1", random(80, 120))
		knockout(scene)

		return
	end

	wound(scene, "Neck1", random(90, 130))

	if not (G and G.Gib(scene)) then
		gore(scene, "Neck1", 14)
	end

	local org = orgOf(scene)

	if org then
		org.spine1 = 1
	end

	knockout(scene)
end

local function onBurn(scene)
	if not cv.gore:GetBool() then
		return
	end

	if M.Gore then
		M.Gore.Burn(scene)

		return
	end

	local body = bodyOf(scene)

	if IsValid(body) then
		body:Ignite(8)
	end
end

local function onShock(scene, w)
	if M.Gore then
		M.Gore.Shock(scene, w)
	end

	knockout(scene)
end

local function onBag(scene)
	local k = scene.kill
	local prop = scene.prop

	if IsValid(prop) then
		prop:SetNoDraw(true)
	end

	if cv.sack:GetBool() and IsValid(scene.vbody) then
		local ent = scene.vbody
		local hb = ent:LookupBone("ValveBiped.Bip01_Head1")

		if hb and util.IsValidModel(M.SACK) then
			local sack = ents.Create("prop_dynamic")

			if IsValid(sack) then
				sack:SetModel(M.SACK)
				sack:SetCollisionGroup(COLLISION_GROUP_DEBRIS)
				sack:SetNotSolid(true)
				sack:DrawShadow(false)
				sack:Spawn()
				sack:FollowBone(ent, hb)
				sack:SetLocalPos(Vector(0, 0, 0))
				sack:SetLocalAngles(Angle(0, 0, 0))

				local function play(name)
					local id = sack:LookupSequence(name)

					if id and id >= 0 then
						sack:ResetSequence(id)
						sack:SetCycle(0)
						sack:SetPlaybackRate(1)
					end
				end

				play("drop")

				timer.Simple(0.25, function()
					if IsValid(sack) then
						play("idle")
					end
				end)

				ent:DeleteOnRemove(sack)
				scene.sack = sack
			end
		end
	end

	local org = orgOf(scene)

	if org and org.o2 then
		local from = org.o2[1] or 0
		local dur = math.max((k.vlen or 3) - (k.bag or 0), 1)
		local start = CurTime()
		local name = "mh2z_choke_" .. scene.killer:EntIndex()

		timer.Create(name, 0.1, math.ceil(dur / 0.1) + 1, function()
			local o = orgOf(scene)

			if not o or not o.o2 then
				timer.Remove(name)

				return
			end

			local f = math.Clamp((CurTime() - start) / dur, 0, 1)
			o.o2[1] = math.min(o.o2[1] or from, from * (1 - f))
			o.o2.regen = 0
			o.o2.curregen = 0
		end)

		scene.timers[#scene.timers + 1] = name
	end
end

local function onBlack(scene)
	local v = scene.victim

	if not cv.black:GetBool() or not IsValid(v) or not v:IsPlayer() or scene.blacked then
		return
	end

	scene.blacked = true

	net.Start("mh2z_black")
	net.WriteFloat(math.max((v.MH2Z_HoldUntil or 0) - CurTime(), 0) + 2)
	net.Send(v)
end

local function movable(e)
	if e:IsPlayer() or e:IsNPC() or e:IsRagdoll() or e:IsWeapon() or e:IsVehicle() or e:IsNextBot() then
		return true
	end

	return e:GetMoveType() == MOVETYPE_VPHYSICS
end

hook.Add("ShouldCollide", "mh2z_pass", function(a, b)
	if a == b or not IsValid(a) or not IsValid(b) then
		return
	end

	local pa, pb = a.MH2Z_Pass, b.MH2Z_Pass

	if ((pa and next(pa)) or (pb and next(pb))) and movable(a) and movable(b) then
		return false
	end
end)

local function pass(e, why, on)
	if not IsValid(e) then
		return
	end

	local list = e.MH2Z_Pass or {}
	local was = next(list) ~= nil

	e.MH2Z_Pass = list
	list[why] = on or nil

	local now = next(list) ~= nil

	if now and not was then
		if e.MH2Z_Custom == nil then
			e.MH2Z_Custom = e:GetCustomCollisionCheck()
		end

		e:SetCustomCollisionCheck(true)
	end

	if now ~= was then
		e:CollisionRulesChanged()
	end

	if not now and e.MH2Z_Custom ~= nil then
		if not e.MH2Z_Custom then
			e:SetCustomCollisionCheck(false)
		end

		e.MH2Z_Custom = nil
	end
end

local function loose(rag, on)
	if not IsValid(rag) then
		return
	end

	rag.LootingDisabled = on or nil

	if on then
		rag.MH2Z_Group = rag.MH2Z_Group or rag:GetCollisionGroup()
		rag:SetCollisionGroup(COLLISION_GROUP_WORLD)
	else
		rag:SetCollisionGroup(rag.MH2Z_Group or COLLISION_GROUP_WEAPON)
		rag.MH2Z_Group = nil
	end

	pass(rag, "held", on)
end

local function calm(rag)
	if not IsValid(rag) then
		return
	end

	for i = 0, rag:GetPhysicsObjectCount() - 1 do
		local ph = rag:GetPhysicsObjectNum(i)

		if ph and ph:IsValid() then
			ph:SetVelocity(Vector(0, 0, 0))
			ph:AddAngleVelocity(-ph:GetAngleVelocity())
		end
	end
end

local GUARD_UP, GUARD_ALL = 300, 450

local function guard(ply, secs)
	if not IsValid(ply) or not ply:IsPlayer() then
		return
	end

	local id = "mh2z_guard_" .. ply:EntIndex()
	local left = math.floor(secs / 0.05 + 0.5)

	timer.Create(id, 0.05, left, function()
		if not IsValid(ply) or not ply:Alive() then
			timer.Remove(id)

			return
		end

		local v = ply:GetVelocity()
		local fix = Vector(0, 0, 0)

		if v.z > GUARD_UP then
			fix.z = GUARD_UP - v.z
		end

		local h = Vector(v.x, v.y, 0)

		if h:Length() > GUARD_ALL then
			fix = fix - h + h:GetNormalized() * GUARD_ALL
		end

		if fix.x ~= 0 or fix.y ~= 0 or fix.z ~= 0 then
			ply:SetVelocity(fix)
		end
	end)
end

local function straighten(rag)
	if not IsValid(rag) or not rag.LookupBone or not rag.ManipulateBoneAngles then
		return
	end

	for _, side in ipairs({ "L", "R" }) do
		for i = 0, 4 do
			for _, tail in ipairs({ "", "1", "2" }) do
				local b = rag:LookupBone(string.format("ValveBiped.Bip01_%s_Finger%d%s", side, i, tail))

				if b then
					local cur = rag:GetManipulateBoneAngles(b)

					if cur and (cur.p ~= 0 or cur.y ~= 0 or cur.r ~= 0) then
						rag:ManipulateBoneAngles(b, Angle(0, 0, 0))
					end
				end
			end
		end
	end
end

local function straightenScene(scene)
	if not cv.fingers:GetBool() then
		return
	end

	local function go()
		straighten(scene.kbody)
		straighten(scene.vbody)
	end

	go()

	for _, t in ipairs({ 0.3, 1, 2.5, 5 }) do
		timer.Simple(t, function()
			if scene.killer and live[scene.killer] == scene then
				go()
			end
		end)
	end
end

local ghostN = 0
local GHOST_MORE = 5

local function inside(rag, skip)
	if not IsValid(rag) then
		return false
	end

	for _, p in ipairs(player.GetAll()) do
		if IsValid(p) and p ~= skip and p:Alive() then
			local own = p.FakeRagdoll
			local pp = IsValid(own) and own:GetPos() or p:GetPos()
			local height = IsValid(own) and 0 or 72
			local reach = IsValid(own) and 30 or 24

			for i = 0, rag:GetPhysicsObjectCount() - 1 do
				local ph = rag:GetPhysicsObjectNum(i)

				if ph and ph:IsValid() then
					local q = ph:GetPos()
					local dz = math.Clamp(q.z - pp.z, 0, height)

					if Vector(q.x - pp.x, q.y - pp.y, q.z - pp.z - dz):Length() < reach then
						return true
					end
				end
			end
		end
	end

	return false
end

local function ghostBodies(owner, body)
	local secs = cv.ghost:GetFloat()

	if secs <= 0 then
		return
	end

	local held, list = {}, {}

	ghostN = ghostN + 1

	local id = "mh2z_ghost_" .. ghostN
	local t0 = CurTime()

	local function grab(e)
		if IsValid(e) and not held[e] and not e:IsPlayer() and not e:IsNPC() then
			held[e] = e:GetCollisionGroup()
			list[#list + 1] = e
		end
	end

	local function sweep()
		grab(body)

		if IsValid(owner) and owner:IsPlayer() then
			grab(owner.FakeRagdoll)
			grab(owner.FakeRagdollOld)

			if isfunction(owner.GetRagdollEntity) then
				grab(owner:GetRagdollEntity())
			end
		end

		for _, e in ipairs(list) do
			if IsValid(e) then
				pass(e, id, true)

				if e:GetCollisionGroup() ~= COLLISION_GROUP_WORLD then
					e:SetCollisionGroup(COLLISION_GROUP_WORLD)
				end
			end
		end
	end

	local function give_back()
		for _, e in ipairs(list) do
			if IsValid(e) then
				local g = held[e]

				if g == nil or g == COLLISION_GROUP_WORLD then
					g = COLLISION_GROUP_WEAPON
				end

				e:SetCollisionGroup(g)
				pass(e, id, false)
			end
		end
	end

	sweep()

	timer.Create(id, 0.25, 0, function()
		sweep()

		local t = CurTime() - t0

		if t < secs then
			return
		end

		if t < secs + GHOST_MORE then
			for _, e in ipairs(list) do
				if inside(e, owner) then
					return
				end
			end
		end

		timer.Remove(id)
		give_back()
	end)
end

local function ghost(scene)
	ghostBodies(scene.victim, scene.vbody)
end

local function ghostKiller(scene)
	ghostBodies(scene.killer, scene.kbody)
end

local function down(ply, pos, ang, dur)
	ply:SetPos(pos)
	ply:SetEyeAngles(ang)
	ply.illbeback = ply.illbeback or 0

	if not IsValid(ply.FakeRagdoll) then
		hg.Fake(ply, nil, nil, true)
	end

	ply.MH2Z_HoldUntil = CurTime() + dur
	ply:SetNWFloat("MH2Z_Kill", CurTime() + dur)

	if isfunction(hg.SetFreemove) then
		hg.SetFreemove(ply, false)
	else
		ply:SetMoveType(MOVETYPE_NOCLIP)
	end

	loose(ply.FakeRagdoll, true)

	return ply.FakeRagdoll
end

local function humanoid(ent)
	return IsValid(ent) and ent:IsNPC() and ent:LookupBone("ValveBiped.Bip01_Spine") ~= nil
end

hook.Add("EntityEmitSound", "mh2z_quiet", function(data)
	local ent = data.Entity

	if not IsValid(ent) or not cv.quiet:GetBool() then
		return
	end

	local npc = ent

	if ent:GetClass() == "instanced_scripted_scene" then
		npc = ent:GetOwner()
	end

	if IsValid(npc) and (npc.MH2Z_Quiet or 0) > CurTime() then
		return false
	end
end)

local function hush(npc)
	for _, sc in ipairs(ents.FindByClass("instanced_scripted_scene")) do
		if IsValid(sc) and sc:GetOwner() == npc then
			sc:Remove()
		end
	end
end

local function quieten(npc, secs)
	if not IsValid(npc) or npc:IsPlayer() or not cv.quiet:GetBool() then
		return
	end

	npc.MH2Z_Quiet = math.max(npc.MH2Z_Quiet or 0, CurTime() + secs)

	local name = "mh2z_quiet_" .. npc:EntIndex()

	hush(npc)

	timer.Create(name, 0.1, 0, function()
		if not IsValid(npc) or (npc.MH2Z_Quiet or 0) <= CurTime() then
			timer.Remove(name)

			return
		end

		hush(npc)
	end)
end

local function npcBody(npc, pos, ang)
	local rag = ents.Create("prop_ragdoll")

	if not IsValid(rag) then
		return
	end

	rag:SetModel(npc:GetModel())
	rag:SetSkin(npc:GetSkin())
	rag:SetPos(pos)
	rag:SetAngles(ang)
	rag:Spawn()

	for i = 0, #rag:GetBodyGroups() - 1 do
		rag:SetBodygroup(i, npc:GetBodygroup(i))
	end

	return rag
end

local function downNPC(npc, pos, ang, dur)
	local rag = npcBody(npc, pos, ang)

	if not IsValid(rag) then
		return
	end

	npc.MH2Z_HoldUntil = CurTime() + dur
	npc:SetNoDraw(true)
	npc:SetSolid(SOLID_NONE)
	npc:SetMoveType(MOVETYPE_NONE)
	npc:AddFlags(FL_NOTARGET)

	if npc.SetSchedule then
		npc:SetSchedule(SCHED_NONE)
	end

	loose(rag, true)

	return rag
end

local function standUp(ent, body)
	if not IsValid(ent) then
		return
	end

	ent.MH2Z_HoldUntil = nil
	loose(body, false)

	if ent:IsPlayer() then
		ent:SetNWFloat("MH2Z_Kill", 0)

		if ent:Alive() and hg and isfunction(hg.FakeUp) then
			hg.FakeUp(ent)
		end
	else
		if IsValid(body) then
			body:Remove()
		end

		ent:SetNoDraw(false)
		ent:SetSolid(SOLID_BBOX)
		ent:SetMoveType(MOVETYPE_STEP)
		ent:RemoveFlags(FL_NOTARGET)
		ent.MH2Z_Quiet = nil
	end
end

local function animator(pos, ang, mdl, seq, rag)
	local e = ents.Create("mh2z_anim")

	if not IsValid(e) then
		return nil
	end

	e.MH2Model = mdl
	e:SetPos(pos)
	e:SetAngles(ang)
	e:Spawn()

	if not e:Play(seq) then
		e:Remove()

		return nil
	end

	e:Drive(rag)

	return e
end

local T = M.Tune
local HAND = "ValveBiped.Bip01_R_Hand"

local function grip()
	return T
end

local function holdProp(kill, w, prop)
	local animName = kill.seq
	local g = grip()
	local st = M.Straight[animName]
	local gun = w.kind == "gun" and g.gun_game_grip == 1
	local pre = gun and "gun" or "tools"
	local own = M.OwnTune[kill.wep]

	if w.hold then
		gun = true
		pre = "bag"
		own = nil
	end

	if own and not gun then
		pre = own
	end

	local o = g[pre]
	local off = Vector(o[1], o[2], o[3])
	local tweak = Angle(o[4], o[5], o[6])

	if gun and M.GunRoll[kill.wep] then
		tweak = Angle(tweak.p, tweak.y, M.GunRoll[kill.wep])
	end

	local rv = M.Reverse[animName]
	local extraOff, extraAng = vector_origin, nil

	if rv and (g.rev_style == 1 or g.rev_style == 2) then
		st = (g.rev_style == 1) and rv.back or rv.pick

		if not own then
			extraOff = Vector(g.rev[1], g.rev[2], g.rev[3])
			extraAng = Angle(g.rev[4], g.rev[5], g.rev[6])
		end
	end

	if st and not gun and g.wep_straight == 1 then
		local seqTune = M.SeqTune[animName]

		if seqTune then
			off = Vector(seqTune.pos[1], seqTune.pos[2], seqTune.pos[3])
			tweak = Angle(seqTune.ang[1], seqTune.ang[2], seqTune.ang[3])
		end

		local _, a = LocalToWorld(vector_origin, tweak, vector_origin, Angle(st.ang[1], st.ang[2], st.ang[3]))

		if extraAng then
			_, a = LocalToWorld(vector_origin, extraAng, vector_origin, a)
		end

		prop:SetLocalPos(Vector(st.pos[1], st.pos[2], st.pos[3]) + off + extraOff)
		prop:SetLocalAngles(a)

		return
	end

	local at = off

	if gun then
		at = off + Vector(0, 3, 0) + (M.GunNudge[kill.wep] or Vector(0, 0, 0))
	end

	prop:SetLocalPos(at)
	prop:SetLocalAngles(tweak)

	local id = prop:LookupSequence((gun and M.HoldSeq[animName]) or animName)

	if id and id >= 0 then
		prop:ResetSequence(id)
		prop:SetCycle(0)
		prop:SetPlaybackRate(1)
	end
end

local function weaponProp(scene, ka)
	local kill = scene.kill
	local w = M.Weapons[kill.wep]

	if not w or not IsValid(ka) then
		return
	end

	if not util.IsValidModel(w.mdl) then
		print("[Manhunt 2 Z-City] weapon model missing: " .. w.mdl .. " (run compile_all.bat)")

		return
	end

	local prop = ents.Create("prop_dynamic")

	if not IsValid(prop) then
		return
	end

	prop:SetModel(w.mdl)
	prop:SetOwner(scene.killer)
	prop:Spawn()

	local body = scene.kbody
	local hb = IsValid(body) and body:LookupBone(HAND)

	if hb and hb >= 0 then
		prop:FollowBone(body, hb)
		scene.propHand = true

		body:CallOnRemove("mh2z_rm_wep", function()
			if IsValid(prop) then
				prop:Remove()
			end
		end)
	else
		local att = ka:LookupAttachment(M.ATTACH)

		if att and att > 0 then
			prop:SetParent(ka, att)
		else
			prop:SetParent(ka)
			prop:Fire("SetParentAttachment", M.ATTACH)
		end
	end

	holdProp(kill, w, prop)

	ka:CallOnRemove("mh2z_rm_wep", function()
		if IsValid(prop) then
			prop:Remove()
		end
	end)

	scene.prop = prop
end

local function stopSound(scene)
	if scene.snd then
		scene.snd:Stop()
		scene.snd = nil
	end
end

local function playSound(scene)
	if not cv.sounds:GetBool() then
		return
	end

	local path = M.Sounds[scene.name]
	local ent = IsValid(scene.kbody) and scene.kbody or scene.killer

	if not path or not IsValid(ent) then
		return
	end

	local snd = CreateSound(ent, path)

	if not snd then
		return
	end

	scene.snd = snd
	snd:PlayEx(cv.volume:GetFloat(), 100)
end

-- The victim's hands are empty while it plays. His weapons stay on him, so the body can still be looted.
local function disarm(scene)
	local victim = scene.victim

	if not IsValid(victim) or not victim:IsPlayer() then
		return
	end

	local hands = hg.GetHandsWeapon and hg.GetHandsWeapon(victim) or victim:GetWeapon("weapon_hands_sh")
	local active = victim:GetActiveWeapon()

	if IsValid(active) and active ~= hands and active.RemoveFake then
		active:RemoveFake()
	end

	if IsValid(hands) then
		victim:SetActiveWeapon(hands)
		victim.ActiveWeapon = hands
	end
end

local function faceAfter(killer, want, was)
	local t = "mh2z_face_" .. killer:EntIndex()

	timer.Create(t, 0.05, 40, function()
		if not IsValid(killer) then
			timer.Remove(t)

			return
		end

		if killer.LastFakeUp ~= was then
			killer:SetEyeAngles(want)
			timer.Remove(t)
		end
	end)
end

local function endKiller(scene)
	if scene.kdone then
		return
	end

	scene.kdone = true

	if IsValid(scene.ka) then
		scene.ka:Remove()
	end

	stopSound(scene)

	local killer = scene.killer

	if IsValid(scene.nocollide) and scene.vdone then
		scene.nocollide:Remove()
	end

	if not IsValid(killer) then
		return
	end

	killer.MH2Z_HoldUntil = nil
	killer:SetNWFloat("MH2Z_Kill", 0)
	loose(scene.kbody, false)

	ghostKiller(scene)

	killer:SetNWEntity("ChudProProp", NULL)
	killer:SetNWString("ChudProSeq", "")

	if killer:Alive() then
		local was = killer.LastFakeUp

		calm(killer.FakeRagdoll)

		hg.FakeUp(killer)
		guard(killer, 1.5)
		faceAfter(killer, scene.ang, was)
	end
end

local function finisher(scene, into, blade, gun)
	local victim, killer = scene.victim, scene.killer

	if not IsValid(victim) or not victim:Alive() or not IsValid(into) then
		return
	end

	local wep = IsValid(killer) and killer:GetActiveWeapon()
	local dmg = DamageInfo()
	dmg:SetAttacker(IsValid(killer) and killer or game.GetWorld())
	dmg:SetInflictor(IsValid(wep) and wep or (IsValid(killer) and killer or game.GetWorld()))
	dmg:SetDamage((blade and 60) or 90)
	dmg:SetDamageType(gun and DMG_BULLET or (blade and DMG_SLASH or DMG_CLUB))

	local last = scene.kill.gib and "Head1" or "Spine2"
	local b = into:LookupBone("ValveBiped.Bip01_" .. last)
	dmg:SetDamagePosition(b and into:GetBonePosition(b) or into:GetPos())

	scene.letpass = true
	into:TakeDamageInfo(dmg)
	scene.letpass = nil
end

local function settleLater(scene, times)
	local G = M.Gore

	if not G then
		return
	end

	for _, t in ipairs(times) do
		timer.Simple(t, function()
			local v = scene.victim

			if IsValid(v) and v.MH2Z_Scene ~= scene then
				return
			end

			G.Settle(scene)
		end)
	end
end

local function afterKill(scene)
	settleLater(scene, { 0.3, 0.6, 1, 2, 4, 8 })
end

local DOOM_WAIT = 30

local function doomOf(ply)
	ply.MH2Z_Doom = (ply.MH2Z_Doom or 0) + 1

	return ply.MH2Z_Doom
end

hook.Add("PlayerSpawn", "mh2z_doom", function(ply)
	doomOf(ply)
	ply.MH2Z_Scene = nil

	if M.Gore and M.Gore.Fresh then
		M.Gore.Fresh(ply)
	end
end)

hook.Add("PlayerDeath", "mh2z_doom", function(ply)
	doomOf(ply)
end)

local function realDeath(scene)
	local victim, killer = scene.victim, scene.killer

	if not IsValid(victim) or not victim:Alive() then
		return
	end

	local kind = kindOf(scene)
	local blade, gun = kind == "blade", kind == "gun"
	local credit = cv.credit:GetBool() and IsValid(killer) and killer ~= victim

	if not credit then
		victim:Kill()

		return
	end

	local wep = killer:GetActiveWeapon()
	local into = hg.GetCurrentCharacter(victim)
	local dmg = DamageInfo()

	dmg:SetAttacker(killer)
	dmg:SetInflictor(IsValid(wep) and wep or killer)
	dmg:SetDamage(math.max(victim:Health(), 100) * 10)
	dmg:SetDamageType((gun and DMG_BULLET or (blade and DMG_SLASH or DMG_CLUB)) + DMG_NEVERGIB)
	dmg:SetDamagePosition(IsValid(into) and into:GetPos() or victim:GetPos())

	local ok, err = pcall(hook.Run, "HomigradDamage", victim, dmg, HITGROUP_CHEST, into, (zb and zb.MaximumHarm) or 10)

	if not ok then
		ErrorNoHalt("[Manhunt 2 Z-City] the kill could not be written to Z-City's harm record: " .. tostring(err) .. "\n")
	end

	if IsValid(victim) and victim:Alive() then
		local before = victim:Frags()

		victim:Kill()

		local lost = victim:Frags() - before

		if lost < 0 then
			victim:AddFrags(-lost)
		end

		killer:AddFrags(1)
	end
end

local function dieLater(scene)
	local secs = cv.die:GetFloat()
	local victim = scene.victim

	if secs <= 0 or not IsValid(victim) or not victim:IsPlayer() then
		return
	end

	local token = doomOf(victim)
	local waited = 0

	local function die()
		if not IsValid(victim) or victim.MH2Z_Doom ~= token or not victim:Alive() then
			return
		end

		if live[victim] and waited < DOOM_WAIT then
			waited = waited + 0.5
			timer.Simple(0.5, die)

			return
		end

		realDeath(scene)

		settleLater(scene, { 0.1, 0.5, 1.5 })
	end

	timer.Simple(secs, die)
end

local function endVictim(scene, kill)
	if scene.vdone then
		return
	end

	scene.vdone = true

	if IsValid(scene.va) then
		scene.va:Remove()
	end

	if IsValid(scene.nocollide) and scene.kdone then
		scene.nocollide:Remove()
	end

	for _, t in ipairs(scene.timers) do
		timer.Remove(t)
	end

	local victim, killer = scene.victim, scene.killer

	if not IsValid(victim) then
		return
	end

	victim.MH2Z_HoldUntil = nil

	local kind = kindOf(scene)
	local blade, gun = kind == "blade", kind == "gun"

	if not victim:IsPlayer() then
		loose(scene.vbody, false)

		if not kill then
			if IsValid(scene.vbody) then
				scene.vbody:Remove()
			end

			victim:SetNoDraw(false)
			victim:SetSolid(SOLID_BBOX)
			victim:SetMoveType(MOVETYPE_STEP)
			victim:RemoveFlags(FL_NOTARGET)
			victim.MH2Z_Quiet = nil

			return
		end

		quieten(victim, 5)

		ghost(scene)
		afterKill(scene)

		local wep = IsValid(killer) and killer:GetActiveWeapon()
		local dmg = DamageInfo()
		dmg:SetAttacker(IsValid(killer) and killer or game.GetWorld())
		dmg:SetInflictor(IsValid(wep) and wep or (IsValid(killer) and killer or game.GetWorld()))
		dmg:SetDamage(1000)
		dmg:SetDamageType(gun and DMG_BULLET or (blade and DMG_SLASH or DMG_CLUB))
		dmg:SetDamagePosition(IsValid(scene.vbody) and scene.vbody:GetPos() or victim:GetPos())

		scene.letpass = true
		victim:TakeDamageInfo(dmg)
		scene.letpass = nil

		local own = victim.GetRagdollEntity and victim:GetRagdollEntity()

		if IsValid(own) then
			own:Remove()
		end

		if IsValid(victim) then
			victim:Remove()
		end

		return
	end

	victim:SetNWFloat("MH2Z_Kill", 0)
	loose(scene.vbody, false)
	ghost(scene)

	if not kill then
		if victim:Alive() then
			calm(victim.FakeRagdoll)

			hg.FakeUp(victim)
			guard(victim, 1.5)
		end

		return
	end

	afterKill(scene)
	dieLater(scene)

	local body = scene.vbody

	local function bleedout()
		if not IsValid(victim) or not victim:Alive() then
			return
		end

		local org = victim.organism

		if not org then
			finisher(scene, victim, blade, gun)

			return
		end

		org.blood = 0

		if org.o2 then
			org.o2[1] = 0
		end

		org.otrub = true
	end

	timer.Simple(0.1, function()
		finisher(scene, IsValid(body) and body or victim, blade, gun)
	end)

	timer.Simple(0.4, bleedout)
	timer.Simple(1.5, bleedout)
end

local function drop(scene)
	for i = #scenes, 1, -1 do
		if scenes[i] == scene then
			table.remove(scenes, i)
		end
	end

	for who, s in pairs(live) do
		if s == scene then
			live[who] = nil
		end
	end
end

local function abort(scene)
	if scene.over then
		return
	end

	scene.over = true
	endKiller(scene)
	endVictim(scene, false)
	drop(scene)
end

local function complete(scene)
	if scene.over or not (scene.kdone and scene.vdone) then
		return
	end

	scene.over = true
	drop(scene)
end

hook.Add("PlayerDeath", "mh2z_dead", function(ply)
	local scene = live[ply]

	if not scene then
		return
	end

	timer.Simple(0.05, function()
		if live[ply] ~= scene then
			return
		end

		local ours = (scene.victim == ply) and scene.vbody or scene.kbody
		local now = hg and isfunction(hg.GetCurrentCharacter) and hg.GetCurrentCharacter(ply)

		if IsValid(now) and IsValid(ours) and now ~= ours then
			abort(scene)
		end
	end)
end)

hook.Add("PlayerDisconnected", "mh2z_cleanup", function(ply)
	for _, scene in ipairs({ unpack(scenes) }) do
		if scene.victim == ply or scene.killer == ply then
			abort(scene)
		end
	end
end)

local function watchNPC(scene)
	local victim = scene.victim

	if scene.vdone or not IsValid(victim) or victim:IsPlayer() then
		return
	end

	if not victim:GetNoDraw() then
		victim:SetNoDraw(true)

		if not scene.toldDraw then
			scene.toldDraw = true
			print("[Manhunt 2 Z-City] an NPC (" .. tostring(victim:GetClass()) .. ") showed itself again during his execution: hidden again")
		end
	end

	if not IsValid(scene.vbody) and not scene.rebuilt and IsValid(scene.va) then
		scene.rebuilt = true

		local rag = npcBody(victim, scene.va:GetPos(), scene.va:GetAngles())

		if IsValid(rag) then
			loose(rag, true)

			if IsValid(scene.nocollide) then
				scene.nocollide:Remove()
			end

			if IsValid(scene.kbody) then
				scene.nocollide = constraint.NoCollide(scene.kbody, rag, 0, 0)
			end

			scene.vbody = rag
			scene.va:Drive(rag)

			print("[Manhunt 2 Z-City] the ragdoll of an NPC (" .. tostring(victim:GetClass()) .. ") was removed by something else during his execution: made a new one")
		else
			print("[Manhunt 2 Z-City] the ragdoll of an NPC (" .. tostring(victim:GetClass()) .. ") was removed by something else during his execution and a new one could not be made")
		end
	end
end

hook.Add("Think", "mh2z_timeline", function()
	local now = CurTime()

	for _, scene in ipairs({ unpack(scenes) }) do
		local t = now - scene.t0

		watchNPC(scene)

		while scene.line[scene.nextEv] and scene.line[scene.nextEv].t <= t do
			local e = scene.line[scene.nextEv]
			scene.nextEv = scene.nextEv + 1

			local ok, err = pcall(e.f)

			if not ok then
				print("[Manhunt 2 Z-City] event error: " .. tostring(err))
			end
		end

		if not scene.kdone and t >= scene.kill.plen then
			endKiller(scene)
		end

		if not scene.vdone and t >= scene.kill.vlen then
			endVictim(scene, true)
		end

		complete(scene)

		if not scene.over and t > math.max(scene.kill.plen, scene.kill.vlen) + 3 then
			abort(scene)
		end
	end
end)

local function yawOf(ent)
	if ent:IsPlayer() then
		return ent:EyeAngles().yaw
	end

	return ent:GetAngles().yaw
end

local function placement(victim)
	local pos = victim:GetPos()
	local ang = Angle(0, yawOf(victim), 0)

	local f, r, u, y = cv.place_fwd:GetFloat(), cv.place_right:GetFloat(), cv.place_up:GetFloat(), cv.place_yaw:GetFloat()

	if f ~= 0 or r ~= 0 or u ~= 0 then
		pos = pos + ang:Forward() * f + ang:Right() * r + Vector(0, 0, u)
	end

	if y ~= 0 then
		ang = Angle(0, ang.yaw + y, 0)
	end

	return pos, ang
end

local function pelvisOffset(animator)
	local b = animator:LookupBone("ValveBiped.Bip01_Pelvis")

	if not b then
		return nil
	end

	if animator.SetupBones then
		animator:SetupBones()
	end

	local p = animator:GetBonePosition(b)

	if not p then
		return nil
	end

	local d = p - animator:GetPos()

	return Vector(d.x, d.y, 0)
end

M.KillerPlace = M.KillerPlace or {}
M.KillerPlaceLive = M.KillerPlaceLive or {}

function M.KillerPlaceOf(name)
	local t = M.KillerPlaceLive[name] or M.KillerPlace[name]

	if type(t) ~= "table" then
		return 0, 0, 0, 0
	end

	return tonumber(t.f) or 0, tonumber(t.r) or 0, tonumber(t.u) or 0, tonumber(t.yaw) or 0
end

function M.ApplyKillerPlace(scene)
	local ka = scene and scene.ka

	if not IsValid(ka) or not scene.kbase or not scene.kang then
		return false
	end

	local f, r, u, yaw = M.KillerPlaceOf(scene.name)
	local base, ang = scene.kbase, scene.kang
	local pos, face = base, ang

	if yaw ~= 0 then
		local pivot = scene.kpivot or base
		local rel = base - pivot
		local c, s = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))

		pos = pivot + Vector(rel.x * c - rel.y * s, rel.x * s + rel.y * c, rel.z)
		face = Angle(ang.pitch, ang.yaw + yaw, ang.roll)
	end

	pos = pos + ang:Forward() * f + ang:Right() * r + Vector(0, 0, u)

	ka:SetPos(pos)
	ka:SetAngles(face)

	ka:Pose(nil)

	scene.kplaced = { f = f, r = r, u = u, yaw = yaw }

	return true
end

function M.ApplyKillerPlaceLive(name)
	local n = 0

	for _, scene in ipairs(scenes) do
		if scene.name == name and not scene.over and M.ApplyKillerPlace(scene) then
			n = n + 1
		end
	end

	return n
end

function M.RunningScenes()
	return scenes
end

local function bodyReport(label, rag, animator)
	if not IsValid(rag) or not IsValid(animator) then
		return label .. ": not there any more"
	end

	rag:SetupBones()

	if animator.SetupBones then
		animator:SetupBones()
	end

	local worst, sum, n = {}, 0, 0

	for i = 0, rag:GetBoneCount() - 1 do
		local name = rag:GetBoneName(i)
		local ab = name and animator:LookupBone(name)

		if ab then
			local rp = rag:GetBonePosition(i)
			local ap = animator:GetBonePosition(ab)

			if rp and ap then
				local d = rp:Distance(ap)

				sum = sum + d
				n = n + 1
				worst[#worst + 1] = { name = (string.gsub(name, "ValveBiped%.Bip01_", "")), d = d }
			end
		end
	end

	table.sort(worst, function(a, b)
		return a.d > b.d
	end)

	local top = {}

	for i = 1, math.min(4, #worst) do
		top[#top + 1] = string.format("%s %.1f", worst[i].name, worst[i].d)
	end

	return string.format("%s: %d bones compared, on average %.2f in from the animation, worst: %s", label, n, n > 0 and sum / n or 0, table.concat(top, ", "))
end

local function placeReport(scene, real, ang, shift, voff, koff)
	local function v(x)
		return string.format("%.1f %.1f %.1f", x.x, x.y, x.z)
	end

	print(string.format("[Manhunt 2 Z-City] placement of %s: victim stood at (%s), facing %.0f; the animation starts at (%s)%s", scene.name, v(real), ang.yaw, IsValid(scene.va) and v(scene.va:GetPos()) or "?", shift and string.format(" (moved %.1f in so that the victim's first frame is where he stood)", shift) or ""))

	if voff and koff then
		local f, r = ang:Forward(), ang:Right()

		print(string.format("[Manhunt 2 Z-City]   first frame: victim's pelvis is %.1f in forward / %.1f in right of the animation origin, the killer's %.1f forward / %.1f right", voff:Dot(f), voff:Dot(r), koff:Dot(f), koff:Dot(r)))
	end

	timer.Simple(1, function()
		local ok, err = pcall(function()
			print("[Manhunt 2 Z-City]   after 1 s, " .. bodyReport("killer's body", scene.kbody, scene.ka))
			print("[Manhunt 2 Z-City]   after 1 s, " .. bodyReport("victim's body", scene.vbody, scene.va))
		end)

		if not ok then
			print("[Manhunt 2 Z-City] placement report: " .. tostring(err))
		end
	end)
end

local RIG_BONES = {
	"Pelvis", "Spine", "Spine1", "Spine2", "Spine4", "Neck1", "Head1",
	"L_Clavicle", "L_UpperArm", "L_Forearm", "L_Hand", "R_Clavicle", "R_UpperArm", "R_Forearm", "R_Hand",
	"L_Finger0", "L_Finger1", "L_Finger2", "R_Finger0", "R_Finger1", "R_Finger2",
	"L_Thigh", "L_Calf", "L_Foot", "R_Thigh", "R_Calf", "R_Foot",
}

local RIG_ARMS = { L_UpperArm = true, L_Forearm = true, L_Hand = true, R_UpperArm = true, R_Forearm = true, R_Hand = true }

local function rigSafe(out, what, fn)
	local ok, err = pcall(fn)

	if not ok then
		out[#out + 1] = string.format("  (%s failed: %s)", what, tostring(err))
	end
end

local function rigVec(v)
	return string.format("%.1f %.1f %.1f", v.x, v.y, v.z)
end

local function rigAng(a)
	return string.format("%.0f %.0f %.0f", a.p or a.pitch or 0, a.y or a.yaw or 0, a.r or a.roll or 0)
end

local function rigDeg(a, b)
	return math.deg(math.acos(math.Clamp(a:Dot(b), -1, 1)))
end

local function rigModel(out, ent, label)
	local count = ent:GetPhysicsObjectCount()
	local phys = {}

	for i = 0, count - 1 do
		local b = ent:TranslatePhysBoneToBone(i)

		phys[b] = i
	end

	out[#out + 1] = string.format("%s: model %s, %d bones, %d physics objects", label, tostring(ent:GetModel()), ent:GetBoneCount(), count)

	local names = {}

	for _, n in ipairs(RIG_BONES) do
		local b = ent:LookupBone("ValveBiped.Bip01_" .. n)

		names[#names + 1] = string.format("%s=%s", n, b and (phys[b] and ("phys" .. phys[b]) or "no-phys") or "MISSING")
	end

	out[#out + 1] = "  physics objects: " .. table.concat(names, " ")

	rigSafe(out, "hitboxes", function()
		if not ent.GetHitboxSetCount then
			return
		end

		for set = 0, math.max((ent:GetHitboxSetCount() or 1) - 1, 0) do
			for hb = 0, (ent:GetHitBoxCount(set) or 0) - 1 do
				local bone = ent:GetHitBoxBone(hb, set)
				local name = bone and ent:GetBoneName(bone) or ""
				local short = string.gsub(name or "", "ValveBiped%.Bip01_", "")

				if RIG_ARMS[short] then
					local mins, maxs = ent:GetHitBoxBounds(hb, set)

					out[#out + 1] = string.format("  hitbox %s (set %d): mins (%s) maxs (%s)", short, set, rigVec(mins), rigVec(maxs))
				end
			end
		end
	end)
end

local function rigRest(out, ent)
	rigSafe(out, "rest pose", function()
		if not ent.GetSequenceList then
			return
		end

		local list = ent:GetSequenceList() or {}
		local pick, total = {}, 0

		for i, n in pairs(list) do
			local l = string.lower(tostring(n))

			total = total + 1

			if string.find(l, "ref", 1, true) or string.find(l, "ragdoll", 1, true) or string.find(l, "pose", 1, true) or string.find(l, "idle_all", 1, true) or string.find(l, "walk_all", 1, true) then
				pick[#pick + 1] = { id = i, name = tostring(n) }
			end
		end

		table.sort(pick, function(a, b)
			return a.id < b.id
		end)

		out[#out + 1] = string.format("  %d sequences, rest pose candidates by name: %d%s", total, #pick, (#pick > 0) and "" or " (none, sequence 0 only)")

		if #pick == 0 then
			pick[1] = { id = 0, name = "(sequence 0)" }
		end

		local copy = ents.Create("prop_dynamic")

		if not IsValid(copy) then
			return
		end

		local ok, err = pcall(function()
			copy:SetModel(ent:GetModel())
			copy:SetPos(vector_origin)
			copy:SetAngles(angle_zero)
			copy:Spawn()

			for k = 1, math.min(#pick, 6) do
				copy:ResetSequence(pick[k].id)
				copy:SetCycle(0)
				copy:SetupBones()

				local pel = copy:LookupBone("ValveBiped.Bip01_Pelvis")
				local ppos, pang

				if pel then
					ppos, pang = copy:GetBonePosition(pel)
				end

				out[#out + 1] = string.format("  rest candidate: sequence %d \"%s\":", pick[k].id, pick[k].name)

				for _, n in ipairs({ "Spine2", "L_Clavicle", "L_UpperArm", "L_Forearm", "L_Hand", "R_UpperArm", "R_Forearm", "R_Hand" }) do
					local b = copy:LookupBone("ValveBiped.Bip01_" .. n)

					if b and ppos and pang then
						local pos, ang = copy:GetBonePosition(b)
						local f = ang:Forward()
						local lf = Vector(f:Dot(pang:Forward()), f:Dot(pang:Right()), f:Dot(pang:Up()))

						out[#out + 1] = string.format("    %-11s at (%s) from the pelvis, its x axis points (%s) in the pelvis' frame", n, rigVec(pos - ppos), rigVec(lf))
					end
				end
			end
		end)

		if IsValid(copy) then
			copy:Remove()
		end

		if not ok then
			error(err, 0)
		end
	end)
end

local function rigReport(scene)
	local out = {}
	local k = scene.kill

	out[#out + 1] = "Manhunt 2 executions for Z-City: rig report"
	out[#out + 1] = string.format("execution %s (%s), taken %.2f s into it; both ragdolls are driven by the animators' physics bone positions and angles", scene.name, tostring(k and k.wep), CurTime() - scene.t0)

	for _, who in ipairs({ { "killer", scene.kbody, scene.ka, scene.killer }, { "victim", scene.vbody, scene.va, scene.victim } }) do
		local rag, an, ply = who[2], who[3], who[4]

		out[#out + 1] = ""
		out[#out + 1] = string.format("=== the %s: %s%s", who[1], IsValid(ply) and (ply:IsPlayer() and ply:Nick() or ply:GetClass()) or "?", (IsValid(ply) and ply:IsPlayer() and IsValid(ply:GetActiveWeapon())) and ("  holding " .. ply:GetActiveWeapon():GetClass()) or "")

		if not IsValid(rag) or not IsValid(an) then
			out[#out + 1] = "  (not there any more)"
		else
			rag:SetupBones()

			if an.SetupBones then
				an:SetupBones()
			end

			rigModel(out, rag, "ragdoll")
			rigModel(out, an, "animator")
			rigRest(out, rag)

			out[#out + 1] = "  bone by bone, ragdoll against animator (world): distance in inches; angle between the two bones' x / y / z axes in degrees"

			for _, n in ipairs(RIG_BONES) do
				rigSafe(out, n, function()
					local full = "ValveBiped.Bip01_" .. n
					local rb, ab = rag:LookupBone(full), an:LookupBone(full)

					if not rb or not ab then
						out[#out + 1] = string.format("  %-11s %s", n, (not rb) and "not in the ragdoll model" or "not in the animation model")

						return
					end

					local rp, ra = rag:GetBonePosition(rb)
					local ap, aa = an:GetBonePosition(ab)

					out[#out + 1] = string.format("  %-11s %5.1f in   x %3.0f  y %3.0f  z %3.0f   (ragdoll angles %s, animator angles %s)", n, rp:Distance(ap),
						rigDeg(ra:Forward(), aa:Forward()), rigDeg(ra:Right(), aa:Right()), rigDeg(ra:Up(), aa:Up()), rigAng(ra), rigAng(aa))
				end)
			end

			rigSafe(out, "finger angles", function()
				local o = {}

				for _, side in ipairs({ "L", "R" }) do
					for i = 0, 4 do
						local b = rag:LookupBone(string.format("ValveBiped.Bip01_%s_Finger%d1", side, i))

						if b then
							o[#o + 1] = string.format("%s%d1=(%s)", side, i, rigAng(rag:GetManipulateBoneAngles(b)))
						end
					end
				end

				out[#out + 1] = "  finger bone manipulations on the ragdoll (Z-City bends them to hold things): " .. table.concat(o, " ")
			end)
		end
	end

	local text = table.concat(out, "\n") .. "\n"

	local ok, err = pcall(file.Write, "mh2z_rig.txt", text)

	print("[Manhunt 2 Z-City] ---- rig report ----")

	for _, l in ipairs(out) do
		print(l)
	end

	print("[Manhunt 2 Z-City] ---- end of the rig report ----")

	local told = ok and "[Manhunt 2] rig report written: garrysmod/data/mh2z_rig.txt (and printed in the console)" or ("[Manhunt 2] the rig report could not be written (" .. tostring(err) .. "), it is in the console")

	for _, ply in ipairs({ scene.killer, scene.victim }) do
		if IsValid(ply) and ply:IsPlayer() then
			ply:ChatPrint(told)
		end
	end

	print("[Manhunt 2 Z-City] rig report " .. (ok and "written to garrysmod/data/mh2z_rig.txt" or ("NOT written: " .. tostring(err))))
end

local clearCharge = function() end

function M.Play(killer, victim, name, force)
	if not force and M.MayExecute and not M.MayExecute(killer) then
		return false, "only the Professional can do executions"
	end

	local k = M.ByName[name]

	if not k then
		return false, "no such execution: " .. tostring(name)
	end

	if not IsValid(killer) or not IsValid(victim) then
		return false, "invalid target"
	end

	if live[killer] or busy(killer) then
		return false, "already busy"
	end

	if live[victim] or busy(victim) then
		return false, "he is already in an execution"
	end

	if not hg or not isfunction(hg.Fake) then
		return false, "this gamemode has no hg.Fake"
	end

	for _, s in ipairs(scenes) do
		if s.victim == victim or s.killer == victim then
			return false, "he is already in an execution"
		end

		if s.victim == killer or s.killer == killer then
			return false, "already busy"
		end
	end

	if not util.IsValidModel(M.KILLER) or not util.IsValidModel(M.VICTIM) then
		return false, "the animation models are not compiled yet (run compile_all.bat)"
	end

	if not M.HasSequence(name) then
		return false, "this execution is not in the compiled models (run compile_all.bat)"
	end

	local cost = costOf(killer, k)
	local have = stamina(killer)

	if cv.stamina:GetBool() and have and have < cost then
		return false, "out of breath"
	end

	local real = victim:GetPos()
	local pos, ang = placement(victim)

	local kbody = down(killer, pos, ang, k.plen + 0.5)
	local vbody = victim:IsPlayer() and down(victim, pos, ang, k.vlen + 0.5) or downNPC(victim, pos, ang, k.vlen + 0.5)

	if not IsValid(kbody) or not IsValid(vbody) then
		standUp(killer, kbody)
		standUp(victim, vbody)

		return false, "could not put them down"
	end

	if M.Gore and M.Gore.Fresh then
		M.Gore.Fresh(victim)
	end

	local nocollide = constraint.NoCollide(kbody, vbody, 0, 0)
	local ka = animator(pos, ang, M.KILLER, name, kbody)
	local va = animator(pos, ang, M.VICTIM, name, vbody)

	if not ka or not va then
		if IsValid(nocollide) then
			nocollide:Remove()
		end

		if IsValid(ka) then
			ka:Remove()
		end

		if IsValid(va) then
			va:Remove()
		end

		standUp(killer, kbody)
		standUp(victim, vbody)

		return false, "no such sequence in the animation models"
	end

	local voff, koff = pelvisOffset(va), pelvisOffset(ka)
	local shift = nil
	local kbase = pos

	if cv.place_align:GetBool() and voff then
		local newpos = pos - voff

		shift = voff:Length()
		kbase = newpos
		ka:SetPos(newpos)
		va:SetPos(newpos)

		ka:Pose(nil)
		va:Pose(nil)
	end

	local hits = { blade = 0, blunt = 0, gun = 0 }
	local nhits = 0

	for _, m in ipairs(k.blood) do
		if m.h == 1 and m.k ~= 2 then
			nhits = nhits + 1
		end
	end

	local share = 60 / math.max(nhits, 1)

	local scene = {
		killer = killer, victim = victim,
		kbody = kbody, vbody = vbody,
		ka = ka, va = va, nocollide = nocollide,
		name = name, kill = k, ang = ang,
		t0 = CurTime(), nextEv = 1, line = {}, timers = {},
		perHit = { blade = math.min(12, share), blunt = math.min(18, share), gun = math.min(25, share) },
	}

	live[killer] = scene
	live[victim] = scene
	scenes[#scenes + 1] = scene

	clearCharge(killer)
	clearCharge(victim)

	scene.kbase, scene.kang = kbase, ang
	scene.kpivot = koff and (kbase + koff) or kbase

	local kf, kr, ku, kyaw = M.KillerPlaceOf(name)

	if kf ~= 0 or kr ~= 0 or ku ~= 0 or kyaw ~= 0 then
		M.ApplyKillerPlace(scene)
	end

	if killer:IsPlayer() then
		killer:SetNWString("mh2z_lastexec", name)

		killer:SetNWFloat("MH2Z_KillerUntil", CurTime() + k.plen + 0.5)
	end

	if victim:IsPlayer() then
		doomOf(victim)
	end

	victim.MH2Z_Scene = scene

	if not victim:IsPlayer() then
		quieten(victim, k.vlen + 6)
	end

	if cv.place_report:GetBool() then
		local ok, err = pcall(placeReport, scene, real, ang, shift, voff, koff)

		if not ok then
			print("[Manhunt 2 Z-City] placement report: " .. tostring(err))
		end
	end

	if cv.rig_report:GetBool() then
		pcall(file.Write, "mh2z_rig.txt", "Manhunt 2 executions for Z-City: rig report\nexecution " .. tostring(name) .. " started; the report follows one second into it.\n")

		for _, ply in ipairs({ killer, victim }) do
			if IsValid(ply) and ply:IsPlayer() then
				ply:ChatPrint("[Manhunt 2] rig report is on: the report follows in about a second")
			end
		end

		timer.Simple(1, function()
			local ok, err = pcall(rigReport, scene)

			if not ok then
				print("[Manhunt 2 Z-City] rig report: " .. tostring(err))

				pcall(file.Write, "mh2z_rig.txt", "Manhunt 2 executions for Z-City: rig report\nthe report itself failed: " .. tostring(err) .. "\n")
			end
		end)
	end

	drain(killer, cv.stamina:GetBool() and cost or 0)

	local rw = killer:GetActiveWeapon()

	disarm(scene)

	weaponProp(scene, ka)

	-- his real weapon goes into the animation's hand, the addon's own model only shows for weapons that have no such model
	killer:SetNWString("ChudProSeq", name)

	if IsValid(scene.prop) then
		killer:SetNWEntity("ChudProProp", scene.prop)

		if IsValid(rw) and (rw.ishgweapon or rw.ismelee2) and not string.StartWith(rw:GetClass(), "weapon_mh2_") then
			scene.prop:DrawShadow(false)
		end
	end
	straightenScene(scene)
	playSound(scene)

	local line = scene.line

	for _, m in ipairs(k.blood) do
		line[#line + 1] = { t = m.t, f = function() onBlood(scene, m) end }
	end

	-- muzzle flash of the gun in his hand
	for _, t in ipairs(k.shots or {}) do
		line[#line + 1] = { t = t, f = function()
			if IsValid(killer) and M.OnShot then
				M.OnShot(killer, rw)
			end
		end }
	end

	local gibAt = k.gib

	if M.Gore then
		gibAt = M.Gore.GibTime(k)
	end

	if gibAt then
		line[#line + 1] = { t = gibAt, f = function() onGib(scene) end }
	end

	if k.burn then
		line[#line + 1] = { t = k.burn, f = function() onBurn(scene) end }
	end

	for _, s in ipairs(k.shock or {}) do
		line[#line + 1] = { t = s.t, f = function() onShock(scene, s.w) end }
	end

	if k.shockrun then
		local r = k.shockrun

		line[#line + 1] = { t = r.t, f = function() if M.Gore then M.Gore.ShockRun(scene) end end }

		for t = r.t, r.t + r.d, 0.5 do
			line[#line + 1] = { t = t, f = function() knockout(scene) end }
		end
	end

	if k.bag then
		line[#line + 1] = { t = k.bag, f = function() onBag(scene) end }
	end

	local dark = k.bag or k.gib

	if not dark then
		for _, m in ipairs(k.blood) do
			if m.h == 1 and (not dark or m.t > dark) then
				dark = m.t
			end
		end
	end

	line[#line + 1] = { t = dark or (k.vlen * 0.7), f = function() onBlack(scene) end }

	table.sort(line, function(a, b)
		return a.t < b.t
	end)

	if M.Cams and M.Cams[name] and killer:IsPlayer() then
		net.Start("mh2z_cam")
		net.WriteString(name)
		net.WriteUInt(ka:EntIndex(), 16)
		net.WriteVector(ka:GetPos())
		net.WriteFloat(ka:GetAngles().y)
		net.WriteFloat(k.plen)
		net.Send(killer)
	end

	return true
end

local function mayDebug(ply)
	return ply:IsSuperAdmin() or ply:IsAdmin() or (ply.IsListenServerHost and ply:IsListenServerHost()) or game.SinglePlayer()
end

local function heldClass(ply)
	local wep = ply:GetActiveWeapon()

	if not IsValid(wep) then
		return nil, nil
	end

	return string.lower(wep:GetClass()), wep
end

local function stageOn(stage)
	if stage == "white" then
		return cv.white:GetBool()
	elseif stage == "yellow" then
		return cv.yellow:GetBool()
	elseif stage == "red" then
		return cv.red:GetBool()
	end

	return cv.jump:GetBool()
end

local function kindOn(kind)
	if kind == "blade" then
		return cv.blades:GetBool()
	elseif kind == "gun" then
		return cv.guns:GetBool()
	end

	return cv.blunt:GetBool()
end

local function usable(k, midair)
	local w = M.Weapons[k.wep]

	return w ~= nil and (k.stage == "jump") == midair and stageOn(k.stage) and kindOn(w.kind) and M.HasSequence(k.seq)
end

local function affordable(ply, set)
	if not cv.stamina:GetBool() then
		return set
	end

	local have = stamina(ply)

	if not have then
		return set
	end

	local can = {}

	for _, k in ipairs(set) do
		if costOf(ply, k) <= have then
			can[#can + 1] = k
		end
	end

	return can
end

local function clampTier(t)
	return math.min(math.max(math.floor(tonumber(t) or 1), 1), 3)
end

-- the execution of one stage for one kind of weapon, if it is there and he has the breath for it
function M.StageOf(ply, key, stage)
	local k = M.Execution[key] and M.Execution[key][stage]

	if not k or not usable(k, stage == "jump") then
		return nil
	end

	if #affordable(ply, { k }) == 0 then
		return nil, true
	end

	return k
end

-- what would happen if he let go now: name, stage, true when it is a Manhunt 1 execution (nil, reason when nothing can)
local function plan(ply, tier, midair)
	local cls = heldClass(ply)

	if not cls or not M.Choose then
		return nil, "hold a weapon to execute someone"
	end

	return M.Choose(ply, cls, clampTier(tier), midair)
end

local function pick(ply, want, midair, tier)
	local forced = cv.force:GetString()

	if (not want or want == "") and forced ~= "" and M.ByName[forced] then
		return forced
	end

	if want and want ~= "" then
		want = string.lower(want)

		if M.ByName[want] then
			return want
		end

		local set = {}

		if M.ByWeapon[want] then
			for _, k in ipairs(M.ByWeapon[want]) do
				if usable(k, midair) then
					set[#set + 1] = k
				end
			end

			set = affordable(ply, set)

			if #set == 0 then
				return nil, "no usable " .. want .. " execution (stage settings, compiled models or stamina)"
			end

			return set[random(#set)].seq
		end

		for _, k in ipairs(M.Kills) do
			if string.find(k.seq, want, 1, true) then
				return k.seq
			end
		end

		return nil, "no execution matching " .. want
	end

	return nil, "name an execution"
end

local function aimAt(ply)
	local function whois(e)
		if not IsValid(e) then
			return nil
		end

		if not e:IsPlayer() and hg and isfunction(hg.RagdollOwner) then
			e = hg.RagdollOwner(e) or e
		end

		if IsValid(e) and e ~= ply and (e:IsPlayer() or humanoid(e)) then
			return e
		end
	end

	local aimed = ply:GetEyeTrace().Entity
	local hit = whois(aimed)

	if hit and (aimed == hit or not IsValid(aimed) or aimed:GetPos():Distance(ply:GetPos()) <= rangeNow()) then
		return hit
	end

	local eye, aim = ply:EyePos(), ply:GetAimVector()
	local best, dot = nil, 0.75

	for _, e in ipairs(ents.FindInSphere(eye, rangeNow())) do
		local who = whois(e)

		if who then
			local d = who:WorldSpaceCenter() - eye
			local len = d:Length()

			if len > 1 and aim:Dot(d / len) > dot then
				best, dot = who, aim:Dot(d / len)
			end
		end
	end

	return best
end

local function isAlive(e)
	if e:IsPlayer() then
		return e:Alive()
	end

	return e:Health() > 0
end

local function whyNot(ply, target, keep)
	if not IsValid(target) then
		return "aim at someone"
	end

	if busy(target) or live[target] then
		return "he is already in an execution"
	end

	if humanoid(target) and not cv.npc:GetBool() then
		return "NPC executions are off"
	end

	if target == ply or distanceTo(ply, target) > (keep and rangeNow() * 1.25 or rangeNow()) then
		return "get closer to your victim"
	end

	local org = target.organism

	if not isAlive(target) or (org and org.otrub) then
		return "he is out cold already"
	end

	if target.BeingVictimOfChoke then
		return "somebody else has him"
	end

	if target:IsPlayer() and (IsValid(target.FakeRagdoll) or target:InVehicle()) then
		return "he has to be standing"
	end

	local behind = ply:GetPos() - target:GetPos()
	behind.z = 0

	if behind:GetNormalized():Dot(Angle(0, yawOf(target), 0):Forward()) > (keep and BEHIND + 0.3 or BEHIND) then
		return "get behind him"
	end
end

local function inAir(ply)
	return not ply:OnGround() and ply:GetMoveType() == MOVETYPE_WALK and ply:WaterLevel() < 2
end

local function execute(ply, target, want, tier)
	local midair = inAir(ply)

	if not ply:OnGround() and not midair then
		return
	end

	if want and want ~= "" and not mayDebug(ply) then
		return
	end

	local name, why, old

	if want and want ~= "" then
		name, why = pick(ply, want, midair, tier)
	elseif cv.force:GetString() ~= "" and M.ByName[cv.force:GetString()] then
		name = cv.force:GetString()
	else
		name, why, old = plan(ply, tier or 1, midair)
	end

	if not name then
		ply:ChatPrint(why or "no execution")

		return
	end

	local ok, err

	if old then
		ok, err = MH.Play(ply, target, name)
	else
		ok, err = M.Play(ply, target, name)
	end

	if not ok then
		ply:ChatPrint(tostring(err or "the execution could not start"))

		return
	end

	if M.OnExecuted then
		M.OnExecuted(ply, target, name, old)
	end

	if cv.debug:GetBool() then
		ply:ChatPrint(string.format("[Professional] %s (%s)", name, old and "Manhunt 1" or "Manhunt 2"))
	end
end

local charge = {}

local function rampOf(c, now)
	local red = math.max(cv.hold_red:GetFloat(), cv.hold_yellow:GetFloat(), 1)

	return math.Clamp((now - c.t0) / red, 0, 1)
end

local function setRaise(ply, c, value)
	if c and c.raise == value then
		return
	end

	if c then
		c.raise = value
	end

	if IsValid(ply) then
		ply:SetNWFloat("MH2Z_Raise", value)
	end
end

local function heartRamp(ply, c, frac)
	local org = ply.organism

	if not org or not isnumber(org.heartbeat) or org.heartstop or org.alive == false then
		return
	end

	c.hb0 = c.hb0 or org.heartbeat

	local peak = math.min(math.max(c.hb0, cv.pulse_max:GetFloat()), 240)
	local want = c.hb0 + (peak - c.hb0) * frac

	if org.heartbeat < want then
		org.heartbeat = want
	end
end

local function stopCharge(ply, why)
	local c = charge[ply]

	if not c then
		return
	end

	charge[ply] = nil

	if IsValid(ply) then
		ply:SetNWBool("ChudProCharge", false)
		setRaise(ply, nil, 0)

		if why and why ~= "" then
			ply:ChatPrint(why)
		end
	end
end

clearCharge = function(ply)
	if not IsValid(ply) or not ply:IsPlayer() or (ply.IsBot and ply:IsBot()) then
		return
	end

	stopCharge(ply)
end

local function tierOf(seconds)
	local yellow = cv.hold_yellow:GetFloat()
	local red = math.max(cv.hold_red:GetFloat(), yellow)

	if seconds >= red then
		return 3
	elseif seconds >= yellow then
		return 2
	end

	return 1
end

local function holdProblem(ply, c)
	if not IsValid(ply) or not ply:Alive() then
		return ""
	end

	if busy(ply) or live[ply] then
		return ""
	end

	if not IsValid(c.target) then
		return ""
	end

	if heldClass(ply) ~= c.cls then
		return "you changed your weapon"
	end

	return whyNot(ply, c.target, true)
end

local TOO_FAR = { ["aim at someone"] = true, ["get closer to your victim"] = true }

local function holdStart(ply)
	if not IsValid(ply) or not ply:Alive() or charge[ply] then
		return
	end

	if busy(ply) or live[ply] then
		return
	end

	local target = aimAt(ply)
	local why = whyNot(ply, target)

	if why then
		-- ALT + E is used for other things too: say nothing when nobody is there
		if not TOO_FAR[why] then
			ply:ChatPrint(why)
		end

		return
	end

	local cls, wep = heldClass(ply)

	why = M.Ready and M.Ready(ply, wep)

	if why then
		ply:ChatPrint(why)

		return
	end

	if not cv.hold:GetBool() then
		execute(ply, target, nil, 1)

		return
	end

	local seq, stage = plan(ply, 1, false)

	if not seq then
		ply:ChatPrint(stage or "no execution")

		return
	end

	local now = CurTime()

	charge[ply] = { target = target, t0 = now, cls = cls, tier = 1, stage = "white", next = now + 0.1 }
	charge[ply].hb0 = ply.organism and isnumber(ply.organism.heartbeat) and ply.organism.heartbeat or nil
	ply:SetNWBool("ChudProCharge", true)
end

local function holdRelease(ply)
	local c = charge[ply]

	if not c then
		return
	end

	local why = holdProblem(ply, c)

	stopCharge(ply)

	if why then
		if why ~= "" then
			ply:ChatPrint(why)
		end

		return
	end

	execute(ply, c.target, nil, tierOf(CurTime() - c.t0))
end

M.HoldStart = holdStart
M.HoldRelease = holdRelease
M.StopCharge = stopCharge

function M.Charging(ply)
	return charge[ply] ~= nil
end

function M.Busy(ent)
	return busy(ent) or live[ent] ~= nil
end

-- no swinging or shooting while he sneaks up with the weapon raised
hook.Add("StartCommand", "mh2z_charge", function(ply, cmd)
	if charge[ply] then
		cmd:RemoveKey(IN_ATTACK)
		cmd:RemoveKey(IN_RELOAD)
	end
end)

hook.Add("Think", "mh2z_charge", function()
	local now = CurTime()

	for ply, c in pairs(charge) do
		if not IsValid(ply) then
			charge[ply] = nil
		elseif now - c.t0 > 90 then
			stopCharge(ply)
		elseif now >= c.next then
			c.next = now + 0.1

			local why = holdProblem(ply, c)

			if why then
				stopCharge(ply, why)
			else
				local frac = rampOf(c, now)

				if cv.raise:GetBool() then
					setRaise(ply, c, math.floor(frac * 200 + 0.5) / 200)
				end

				if cv.pulse:GetBool() then
					heartRamp(ply, c, frac)
				end
			end
		end
	end
end)

hook.Add("PlayerDisconnected", "mh2z_charge", function(ply)
	charge[ply] = nil
end)

hook.Add("PlayerDeath", "mh2z_charge", function(ply)
	stopCharge(ply)
end)

-- debug: mh2_kill <execution or weapon name>, admins only. Players use ALT + E.
concommand.Add("mh2_kill", function(ply, _, args)
	if not IsValid(ply) or not ply:Alive() or not mayDebug(ply) then
		return
	end

	if args[1] == nil or args[1] == "" then
		ply:ChatPrint("mh2_kill <name>, for example mh2_kill mh_bat4 (mh2_kill_list lists them)")

		return
	end

	if busy(ply) or live[ply] or charge[ply] then
		return
	end

	local target = aimAt(ply)
	local why = whyNot(ply, target)

	if why then
		ply:ChatPrint(why)

		return
	end

	execute(ply, target, args[1], 1)
end)

concommand.Add("mh2_kill_list", function(ply)
	for _, k in ipairs(M.Kills) do
		local line = string.format("%s  (%s, %s)", k.seq, M.Weapons[k.wep].name, k.stage)

		if IsValid(ply) then
			ply:PrintMessage(HUD_PRINTCONSOLE, line)
		else
			print(line)
		end
	end
end)

local function copyOf(ply)
	if not player or not isfunction(player.CreateNextBot) then
		return nil, "this server cannot make bots"
	end

	local bot = player.CreateNextBot("Copy of " .. ply:Nick())

	if not IsValid(bot) then
		return nil, "no bot could be made: there is no free player slot (start a game with more than one player)"
	end

	return bot
end

local function dress(bot, ply)
	bot:SetModel(ply:GetModel())
	bot:SetSkin(ply:GetSkin())

	for i = 0, ply:GetNumBodyGroups() - 1 do
		bot:SetBodygroup(i, ply:GetBodygroup(i))
	end

	if ply.GetPlayerColor and bot.SetPlayerColor then
		bot:SetPlayerColor(ply:GetPlayerColor())
	end

	local yaw = yawOf(ply)

	bot:SetPos(ply:GetPos() - Angle(0, yaw, 0):Forward() * 45)
	bot:SetEyeAngles(Angle(0, yaw, 0))
end

local function dismiss(bot)
	if IsValid(bot) then
		bot:Kick("Manhunt 2 debug copy")
	end
end

concommand.Add("mh2z_self", function(ply, _, args)
	if not IsValid(ply) then
		print("[Manhunt 2 Z-City] mh2z_self has to be run by a player")

		return
	end

	if not mayDebug(ply) then
		ply:ChatPrint("admins only (debug)")

		return
	end

	if not ply:Alive() then
		ply:ChatPrint("you are dead")

		return
	end

	if busy(ply) or live[ply] then
		ply:ChatPrint("you are in an execution already")

		return
	end

	local name, why

	if args[1] and args[1] ~= "" then
		name, why = pick(ply, args[1], false)
	else
		local pool = {}

		for _, k in ipairs(M.Kills) do
			if usable(k, false) then
				pool[#pool + 1] = k
			end
		end

		if #pool == 0 then
			why = "no execution available (check the stage / weapon type settings and the compiled models)"
		else
			name = pool[random(#pool)].seq
		end
	end

	if not name then
		ply:ChatPrint(why or "no execution")

		return
	end

	local bot, err = copyOf(ply)

	if not bot then
		ply:ChatPrint(err)

		return
	end

	local id = "mh2z_self_" .. bot:EntIndex()
	local tries = 0

	timer.Create(id, 0.25, 40, function()
		tries = tries + 1

		if not IsValid(ply) or not ply:Alive() or not IsValid(bot) then
			timer.Remove(id)
			dismiss(bot)

			return
		end

		if not bot:Alive() then
			if tries == 4 then
				bot:Spawn()
			end

			if tries < 40 then
				return
			end
		elseif ply.organism and not bot.organism and tries < 32 then
			return
		end

		timer.Remove(id)

		if not bot:Alive() then
			ply:ChatPrint("the copy would not spawn")
			dismiss(bot)

			return
		end

		dress(bot, ply)

		local ok, e = M.Play(bot, ply, name, true)

		if not ok then
			ply:ChatPrint(e or "could not start it")
			dismiss(bot)

			return
		end

		local gone = "mh2z_selfgone_" .. bot:EntIndex()
		local waited = 0

		timer.Create(gone, 1, 120, function()
			waited = waited + 1

			if not IsValid(bot) then
				timer.Remove(gone)

				return
			end

			if (not live[bot] and not busy(bot)) or waited >= 120 then
				timer.Remove(gone)
				timer.Simple(4, function()
					dismiss(bot)
				end)
			end
		end)
	end)
end)

hook.Add("InitPostEntity", "mh2z_warm", function()
	for _, mdl in ipairs({ M.KILLER, M.VICTIM }) do
		if util.PrecacheModel then
			pcall(util.PrecacheModel, mdl)
		end

		pcall(sequencesOf, mdl)
	end
end)

hook.Add("Initialize", "mh2z_check", function()
	if not file.Exists(M.KILLER, "GAME") or not file.Exists(M.VICTIM, "GAME") then
		ErrorNoHalt("[Manhunt 2 Z-City] the animation models are missing - run compile_all.bat in the addon folder, then restart\n")
	end
end)
