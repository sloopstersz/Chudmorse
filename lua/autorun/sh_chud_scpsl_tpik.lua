-- Chudmorse: SCP:SL items on Z-City TPIK (weapon_jailbird, weapon_scpsl_018, weapon_scpslmicrohid).
--
-- Everything is self-contained: models, materials, sounds and the jailbird particles are in chudmorse_content_pack
-- (download list: autorun/server/sv_chud_scpsl_content.lua). The SCP:SL addons aren't needed. They keep the addons'
-- class names, and if the addons are installed anyway their SWEPs are replaced at "Initialize" (after every weapon
-- file has loaded), so the Chudmorse version always wins, on the server and on every client.
AddCSLuaFile()

CHUD_SCPSL = CHUD_SCPSL or {}

local files = {
	weapon_jailbird = "chud_scpsl/sh_jailbird.lua",
	weapon_scpsl_018 = "chud_scpsl/sh_018.lua",
	weapon_scpslmicrohid = "chud_scpsl/sh_microhid.lua",
}

for _, path in pairs(files) do
	if SERVER then AddCSLuaFile(path) end
end

-- live size/position editor (chud_scpsl_tpik_editor) and the placements saved on the server
if SERVER then AddCSLuaFile("chud_scpsl/sh_tune.lua") end
include("chud_scpsl/sh_tune.lua")

-- body_pos: where any weapon sits on the body while put away
if SERVER then AddCSLuaFile("chud_scpsl/sh_bodypos.lua") end
include("chud_scpsl/sh_bodypos.lua")

-- sound scripts (same as the addons', so nothing depends on their Lua)
local function S(name, files, level, vol, pitch, chan)
	sound.Add({name = name, channel = chan or CHAN_WEAPON, volume = vol or 1, level = level or 55, pitch = pitch or {95, 100}, sound = files})
end
S("swep_scpsl_jailbird_0", {"weapons/scpsl/jailbird/inspect 0.wav"})
S("swep_scpsl_jailbird_1", {"weapons/scpsl/jailbird/inspect 1.wav"})
S("swep_scpsl_jailbird_2", {"weapons/scpsl/jailbird/inspect 2.wav"})
S("swep_scpsl_jailbird_3", {"weapons/scpsl/jailbird/inspect 3.wav"})
S("swep_scpsl_jailbird_4", {"weapons/scpsl/jailbird/inspect 4.wav"})
S("swep_scpsl_equip", {"weapons/scpsl/jailbird/equip_fast.wav", "weapons/scpsl/jailbird/equip_fast.wav", "weapons/scpsl/jailbird/equip_fast.wav", "weapons/scpsl/jailbird/equip_fast_yo.wav"})
S("swep_scpsl_ready", {"weapons/scpsl/jailbird/equip_slow_fixed.wav"})
S("swep_scpsl_swingr", {"weapons/scpsl/jailbird/normal_swing.wav"}, 60, 1, {90, 105})
S("swep_scpsl_swingl", {"weapons/scpsl/jailbird/normal_swing_invert.wav"}, 60, 1, {90, 105})
S("swep_scpsl_hit", {"weapons/scpsl/jailbird/normal hit.wav"}, 60, 0.35, {95, 100}, CHAN_STATIC)
S("swep_scpsl_discard", {"weapons/scpsl/jailbird/charged_discard.wav"})
S("swep_scpsl_chargeswing", {"weapons/scpsl/jailbird/charge_swing_fixed.wav"}, 65)
S("swep_scpsl_chargestart", {"weapons/scpsl/jailbird/charge_start_fixed_real.wav"})
S("swep_scpsl_charge", {"weapons/scpsl/jailbird/charge_run_fixed.wav"}, 75, 1, {98, 102})
S("scpsl_018_low", {"weapons/scpsl/018/018_bounce_low_1.wav", "weapons/scpsl/018/018_bounce_low_2.wav", "weapons/scpsl/018/018_bounce_low_3.wav", "weapons/scpsl/018/018_bounce_low_4.wav", "weapons/scpsl/018/018_bounce_low_5.wav"}, 75, 1, {95, 105}, CHAN_STATIC)
S("scpsl_018_med", {"weapons/scpsl/018/018_bounce_med_2.wav", "weapons/scpsl/018/018_bounce_med_3.wav", "weapons/scpsl/018/018_bounce_med_4.wav", "weapons/scpsl/018/018_bounce_med_5.wav"}, 80, 1, {95, 105}, CHAN_STATIC)
S("scpsl_018_high", {"weapons/scpsl/018/018_bounce_high_1.wav", "weapons/scpsl/018/018_bounce_high_2.wav", "weapons/scpsl/018/018_bounce_high_3.wav", "weapons/scpsl/018/018_bounce_high_4.wav", "weapons/scpsl/018/018_bounce_high_5.wav"}, 85, 1, {95, 105}, CHAN_STATIC)
S("scpsl_grenade_equip", {"weapons/scpsl/grenade/grenade equip.wav"})
S("scpsl_grenade_begin", {"weapons/scpsl/grenade/grenade begin.wav"})
S("scpsl_grenade_cancel", {"weapons/scpsl/grenade/grenade cancel.wav"})
S("scpsl_grenade_throw", {"weapons/scpsl/grenade/grenade throw.wav"})

-- Evaporation (Combine-ball style): kill the target and dissolve its body, including Z-City's own death ragdoll.
-- Used by the Micro-HID discharge and the jailbird's fully charged slam.
if SERVER then
	function CHUD_SCPSL.DissolveEnt(ent)
		if not IsValid(ent) or ent.ChudSCPSLDissolving then return end
		ent.ChudSCPSLDissolving = true
		-- Z-City full-body gibs any body that gets removed; the dissolver removes it when it's done
		ent.hg_no_fullbody_remove_gib = true
		CHUD_SCPSL.NoGib(ent)
		local d = ents.Create("env_entity_dissolver")
		if not IsValid(d) then return end
		local name = "chud_scpsl_dissolve_" .. ent:EntIndex()
		ent:SetName(name)
		d:SetKeyValue("dissolvetype", "0")
		d:SetKeyValue("magnitude", "0")
		d:SetPos(ent:GetPos())
		d:Spawn()
		d:Fire("Dissolve", name, 0)
		d:Fire("Kill", "", 0.2)
	end

	-- No gibbing for anything the jailbird or Micro-HID hits or kills. The weapons mark their target right before
	-- they damage it (CHUD_SCPSL.NoGib); Z-City's gib functions skip a marked body, its owner and its ragdolls.
	local NOGIB_TIME = 3
	function CHUD_SCPSL.NoGib(ent, time)
		if not IsValid(ent) then return end
		local untilT = CurTime() + (time or NOGIB_TIME)
		ent.ChudSCPSLNoGibUntil = math.max(ent.ChudSCPSLNoGibUntil or 0, untilT)
		if ent:IsPlayer() and IsValid(ent.FakeRagdoll) then
			ent.FakeRagdoll.ChudSCPSLNoGibUntil = math.max(ent.FakeRagdoll.ChudSCPSLNoGibUntil or 0, untilT)
		end
	end

	local function marked(ent)
		return IsValid(ent) and ((ent.ChudSCPSLNoGibUntil or 0) > CurTime() or (ent.ChudSCPSLVaporizeUntil or 0) > CurTime()
			or ent.ChudSCPSLDissolving == true)
	end

	function CHUD_SCPSL.IsNoGib(ent)
		if not IsValid(ent) then return false end
		if marked(ent) then return true end
		if ent:IsPlayer() then
			return marked(ent.FakeRagdoll) or marked(ent:GetNWEntity("RagdollDeath"))
		end
		if ent:IsRagdoll() then
			local owner = (hg and hg.RagdollOwner and hg.RagdollOwner(ent)) or ent.ply
			if not IsValid(owner) then owner = ent:GetNWEntity("ply") end
			return marked(owner)
		end
		return false
	end

	-- a death ragdoll of a marked victim is marked too
	local function markRagdoll(victim, rag)
		if IsValid(rag) and IsValid(victim) and marked(victim) then
			rag.ChudSCPSLNoGibUntil = math.max(rag.ChudSCPSLNoGibUntil or 0, CurTime() + NOGIB_TIME)
		end
	end
	hook.Add("RagdollDeath", "ChudSCPSLNoGib", markRagdoll)
	hook.Add("CreateEntityRagdoll", "ChudSCPSLNoGib", markRagdoll)

	-- wrap Z-City's gib functions (again whenever one is redefined, e.g. after a Lua refresh)
	CHUD_SCPSL.GibWrapped = CHUD_SCPSL.GibWrapped or {}
	local function wrapGib(tbl, key)
		if not istable(tbl) then return end
		local f = tbl[key]
		if not isfunction(f) or CHUD_SCPSL.GibWrapped[f] then return end
		local wrapped = function(target, ...)
			if CHUD_SCPSL.IsNoGib(target) then return end
			return f(target, ...)
		end
		CHUD_SCPSL.GibWrapped[wrapped] = true
		tbl[key] = wrapped
	end
	local function wrapAllGibs()
		wrapGib(hg, "FullBodyExplode")   -- whole body bursts (blast / hard impact)
		wrapGib(hg, "AttachStomachGore") -- guts out
		wrapGib(hg, "AmputateTorso")     -- cut in half by a blast
		wrapGib(_G, "Gib_Input")         -- head pops
		wrapGib(_G, "Gib_UpdateHeadGoreStage")
	end
	hook.Add("InitPostEntity", "ChudSCPSLNoGib", wrapAllGibs)
	timer.Create("ChudSCPSLNoGibWrap", 5, 0, wrapAllGibs)
	wrapAllGibs()

	local function markedDeath(victim, rag)
		if IsValid(victim) and (victim.ChudSCPSLVaporizeUntil or 0) > CurTime() then
			timer.Simple(0, function() CHUD_SCPSL.DissolveEnt(rag) end)
		end
	end
	hook.Add("RagdollDeath", "ChudSCPSLDissolve", markedDeath)        -- Z-City death ragdolls (players + NPCs)
	hook.Add("CreateEntityRagdoll", "ChudSCPSLDissolve", markedDeath) -- engine ragdolls

	-- weapon: the inflictor; combine: also play the Combine ball's kill flash/sound
	function CHUD_SCPSL.Vaporize(weapon, ent, combine)
		if not IsValid(ent) then return end
		local owner = IsValid(weapon) and weapon:GetOwner()
		local attacker = IsValid(owner) and owner or weapon
		if combine then
			local e = EffectData()
			e:SetOrigin(ent:WorldSpaceCenter())
			util.Effect("cball_explode", e)
			ent:EmitSound("NPC_CombineBall.KillImpact")
		end
		ent.ChudSCPSLVaporizeUntil = CurTime() + 2
		CHUD_SCPSL.NoGib(ent)
		if ent:IsPlayer() then
			if ent == owner or not ent:Alive() then return end
			local rag = ent.FakeRagdoll
			ent:Kill()
			timer.Simple(0, function()
				if not IsValid(ent) then return end
				local r = ent:GetNWEntity("RagdollDeath")
				if IsValid(r) then CHUD_SCPSL.DissolveEnt(r) elseif IsValid(rag) then CHUD_SCPSL.DissolveEnt(rag) end
			end)
		elseif ent:IsNPC() or ent:IsNextBot() then
			local dmg = DamageInfo()
			dmg:SetAttacker(attacker)
			dmg:SetInflictor(IsValid(weapon) and weapon or attacker)
			dmg:SetDamage(math.max(ent:Health(), 1) * 10)
			dmg:SetDamageType(bit.bor(DMG_DISSOLVE, DMG_SHOCK))
			ent:TakeDamageInfo(dmg)
			if IsValid(ent) and ent:Health() > 0 then ent:SetHealth(0) end
		elseif ent:IsRagdoll() then
			-- a downed (fake-ragdolled) player or a body: kill the owner, dissolve the body
			local ply = hg and hg.RagdollOwner and hg.RagdollOwner(ent)
			if IsValid(ply) and ply:IsPlayer() then
				if ply == owner then return end
				CHUD_SCPSL.NoGib(ply)
				if ply:Alive() then
					ply.ChudSCPSLVaporizeUntil = CurTime() + 2
					ply:Kill()
				end
			end
			CHUD_SCPSL.DissolveEnt(ent)
		end
	end
end

if CLIENT and file.Exists("particles/jailbird_effects.pcf", "GAME") then
	game.AddParticles("particles/jailbird_effects.pcf")
	for _, p in ipairs({"jailbird_smoke", "jailbird_elc_low_dmg", "jailbird_elc_low", "jailbird_elc_high"}) do PrecacheParticleSystem(p) end
end

local function Build(class)
	CHUD_SCPSL._building = true
	local ok, SWEP = pcall(include, files[class])
	CHUD_SCPSL._building = false
	if not ok then ErrorNoHalt(SWEP, "\n") return end
	if not istable(SWEP) then return end
	SWEP.Folder = "weapons/" .. class
	SWEP.ChudSCPSLTPIK = true

	return SWEP
end

function CHUD_SCPSL.Register(force)
	for class in pairs(files) do
		local stored = weapons.GetStored(class)
		if force or not (stored and stored.ChudSCPSLTPIK) then
			local SWEP = Build(class)
			if SWEP then weapons.Register(SWEP, class) end
		end
	end
	CHUD_SCPSL.Registered = true
	if CHUD_SCPSL.ApplyTune then CHUD_SCPSL.ApplyTune() end
	if CHUD_BODY and CHUD_BODY.ApplyAll then CHUD_BODY.ApplyAll() end

	-- the old addon spawned its own 018 ball; keep that entity usable without the SEF addon
	local ball = scripted_ents.GetStored("scp018_deployed")
	if ball and ball.t and ball.t.PhysicsCollide and not ball.t.ChudPatched then
		ball.t.ChudPatched = true
		local fn = ball.t.PhysicsCollide
		ball.t.PhysicsCollide = function(self, data, phys)
			local hit = data.HitEntity
			if IsValid(hit) and not hit.ApplyEffect then hit.ApplyEffect = function() end end
			return fn(self, data, phys)
		end
	end

	-- Micro-HID: these replace the addon's own hooks of the same name, which assumed a viewmodel
	hook.Add("PlayerButtonDown", "SLHIDInspect", function(ply, key)
		if CLIENT or key ~= KEY_F then return end
		local w = ply:GetActiveWeapon()
		if IsValid(w) and w:GetClass() == "weapon_scpslmicrohid" and w.StartInspect then w:StartInspect() end
	end)
	hook.Add("PlayerSwitchFlashlight", "SLHIDFlashlight", function(ply)
		local w = ply:GetActiveWeapon()
		if IsValid(w) and w:GetClass() == "weapon_scpslmicrohid" then return false end
	end)
	hook.Add("SetupMove", "SLHIDMovementLimit", function(ply, mv)
		local w = ply:GetActiveWeapon()
		if not IsValid(w) or w:GetClass() ~= "weapon_scpslmicrohid" then return end
		local limit = 5.4 / 0.0254
		mv:SetMaxSpeed(math.min(mv:GetMaxSpeed(), limit))
		mv:SetMaxClientSpeed(math.min(mv:GetMaxClientSpeed(), limit))
	end)

	if CLIENT then
		hook.Add("PreRender", "SLHIDScreensAudio", function()
			for _, w in ipairs(ents.FindByClass("weapon_scpslmicrohid")) do
				if w.RenderScreen and w.ScreenLayoutOK ~= false then
					if not (SLHID and SLHID.ScreenLayout) then w.ScreenLayoutOK = false else w:RenderScreen() end
				end
				if w.UpdateNativeAudio and SLHID and SLHID.AudioDuration then w:UpdateNativeAudio() end
			end
		end)
		hook.Add("PreRender", "SLHIDNativeLightUpdate", function()
			if not (SLHID and SLHID.LightData) then return end
			for _, w in ipairs(ents.FindByClass("weapon_scpslmicrohid")) do
				if w.UpdateNativeLights then w:UpdateNativeLights() end
			end
		end)
		hook.Add("PostDrawTranslucentRenderables", "SLHIDWorldFX", function(depth, sky)
			if depth or sky then return end
			for _, w in ipairs(ents.FindByClass("weapon_scpslmicrohid")) do
				if IsValid(w:GetOwner()) and w:GetOwner():GetActiveWeapon() == w then
					if w.DrawDischargeBeam then w:DrawDischargeBeam() end
					if w.DrawElectricity and SLHID and SLHID.NativeFX then w:DrawElectricity() end
				end
			end
		end)
	end
end

-- after every weapon file has loaded (both realms); checked again once the map is up in case anything re-registered
hook.Add("Initialize", "ChudSCPSLTPIK", function() CHUD_SCPSL.Register() end)
hook.Add("InitPostEntity", "ChudSCPSLTPIK", function() CHUD_SCPSL.Register() end)
timer.Simple(0, function() CHUD_SCPSL.Register() end) -- in case another Initialize hook returned early
if CHUD_SCPSL.Registered then CHUD_SCPSL.Register(true) end -- lua refresh
