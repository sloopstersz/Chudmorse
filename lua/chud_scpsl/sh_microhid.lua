-- weapon_scpslmicrohid (SCP:SL Micro H.I.D.), rebuilt on the Chudmorse SCP:SL TPIK base.
-- Every animation comes from the SCP:SL viewmodel (v_microhid.mdl, whose sequences already carry ValveBiped hands)
-- and drives the player's hands through TPIK. Gameplay is the addon's (Kona's) native port: wind-up, light/heavy
-- discharge, 8 s overcharge break, energy. The addon's screen, audio, lights and electricity code is bundled and runs
-- on the TPIK model.
--
-- Hold LMB: wind up and discharge      Hold RMB, then LMB: heavy discharge      R / F: inspect
local SWEP = {Primary = {}, Secondary = {}}

SWEP.Base = "weapon_chud_scpsl_tpik_base"
SWEP.PrintName = "Micro H.I.D."
SWEP.Author = "Kona (Chudmorse TPIK port)"
SWEP.Category = "Weapons - Other"
SWEP.Instructions = "LMB: discharge | Hold RMB, then LMB: heavy discharge | R / F: inspect"
SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Slot = 4
SWEP.SlotPos = 4
SWEP.LootSize = {3, 4} -- tiles in the loot menu (width, height)
SWEP.HoldType = "physgun"
SWEP.IconOverride = "scpslhid/ui/MicroHidIcon.png"

SWEP.WorldModel = "models/kona/scpsl_microhid/w_microhid.mdl"
SWEP.WorldModelReal = "models/kona/scpsl_microhid/v_microhid.mdl"
SWEP.WorldModelExchange = false
SWEP.ViewModelFOV = 63.742 -- the addon's FX code reads this

SWEP.HoldPos = Vector(8, 0, 2)
SWEP.HoldAng = Angle(0, 0, 0)
SWEP.modelscale2 = 1.15
-- its camera bone swings a lot (it drove the addon's own view): don't shake the player's view with it
SWEP.ViewPunchDiv = 1e9
-- every Micro-HID sound carries like a gunshot: SNDLVL_GUNFIRE, sent to all players, and while it's making noise its
-- holder is added to everyone's PVS so the client-side charge/fire/wind-down audio plays for the whole map
SWEP.HIDSoundLevel = 140
SWEP.HIDFadeNear = 600 -- client 3D audio: full volume up to here (units)
SWEP.HIDFadeFar = 30000
-- slung on the back while put away
SWEP.DrawOnBack = true
-- spine bone space: x up the spine, y left, +z out of the BACK (the first guess had it on the chest);
-- barrel pointing down so the coils don't stick up over the head
SWEP.BackPos = Vector(4, 0, 9)
SWEP.BackAng = Angle(180, 0, 180)
SWEP.BackScale = 0.85
SWEP.sprint_ang = Angle(10, 0, 0)
SWEP.ViewBobCamBone = "sl_camera"
SWEP.ViewBobCamBase = "sl_scene"

-- blend-in times from the addon's native animator (s); 0 = cut
SWEP.AnimBlendIn = {draw = 0, pickup = 0, idle = 0.25, inspect = 0.1, chargeup_begin = 0.1, chargeup_loop = 0.25,
	chargeup_abort = 0.15, shoot_begin = 0.1, shoot_loop_light = 0.09, shoot_loop_heavy = 0.045, shoot_stop = 0.15, overcharge = 0.05}

local U = 1 / 0.0254

-- sequences / lengths taken from v_microhid.mdl
SWEP.AnimList = {
	["idle"] = {"idle", 7.4666667, true},
	["draw"] = {"draw", 1.8666667, false},
	["pickup"] = {"pickup", 4.2666667, false},
	["inspect"] = {"inspect", 7.7333333, false},
	["overcharge"] = {"overcharge", 3.3333333, false},
	["chargeup_begin"] = {"chargeup_begin", 3, false},
	["chargeup_loop"] = {"chargeup_loop", 3.7333333, true},
	["chargeup_abort"] = {"chargeup_abort", 1.6, false},
	["shoot_begin"] = {"shoot_begin", 0.45, false},
	["shoot_loop_light"] = {"shoot_loop_light", 1.3333333, true},
	["shoot_loop_heavy"] = {"shoot_loop_heavy", 1.3333333, true},
	["shoot_stop"] = {"shoot_stop", 5, false},
}

-- phases (native): 0 standby, 1 winding up, 2 winding down, 3 primed (heavy, waiting for LMB), 4 firing
function SWEP:SetupDataTablesAdd()
	self:NetworkVar("Int", 1, "Phase")
	self:NetworkVar("Int", 2, "FireMode")
	self:NetworkVar("Float", 2, "Energy")
	self:NetworkVar("Float", 3, "Windup")
	self:NetworkVar("Float", 4, "PhaseAt")
	self:NetworkVar("Float", 5, "BrokenAt")
	self:NetworkVar("Bool", 1, "Broken")
	self:NetworkVar("Bool", 2, "HasBeenDrawn")
end

-- names the addon's client code (screen/audio/FX) expects
function SWEP:GetAnimationName() local a = self:GetTAnim() return a ~= "" and a or "idle" end
function SWEP:GetActionStart() return self:GetTAnimStart() end
function SWEP:GetAnimationSerial() return self:GetTAnimSerial() end

function SWEP:InitAdd()
	if SERVER then
		self:SetEnergy(1)
		self.StandbyTime = 0
	end
end

function SWEP:DeployAdd(owner)
	local first = not self:GetHasBeenDrawn()
	self:SetHasBeenDrawn(true)
	self:SetPhase(0)
	self:SetWindup(0)
	self:SetPhaseAt(CurTime())
	self.StandbyTime = 0
	self.NextTickAt = CurTime()
	self:PlayAnim(first and "pickup" or "draw")
	self:LoudSound(first and "scpslhid/5474.wav" or "scpslhid/4875.wav", 5)
end

function SWEP:HolsterAdd()
	if SERVER then
		self:SetPhase(0)
		self:SetWindup(0)
		self:StopSound("scpslhid/5417.wav")
	end
	if CLIENT and self.StopNativeAudio then self:StopNativeAudio() end
end

function SWEP:OnRemoveAdd()
	if CLIENT and self.StopNativeAudio then self:StopNativeAudio() end
end

function SWEP:OnDrop()
	if SERVER then self:SetPhase(0) self:SetWindup(0) end
end

-- server only, outside prediction (so the holder hears it too), to every player on the map
function SWEP:LoudSound(snd, keepLoud)
	if CLIENT then return end
	self.LoudUntil = math.max(self.LoudUntil or 0, CurTime() + (keepLoud or 3))
	timer.Simple(0, function()
		if not IsValid(self) then return end
		local rf = RecipientFilter()
		rf:AddAllPlayers()
		self:EmitSound(snd, self.HIDSoundLevel, 100, 1, CHAN_STATIC, 0, 0, rf)
	end)
end

if SERVER then
	CHUD_SCPSL = CHUD_SCPSL or {}
	CHUD_SCPSL.HIDs = CHUD_SCPSL.HIDs or setmetatable({}, {__mode = "k"})
	hook.Add("OnEntityCreated", "ChudHIDTrack", function(ent)
		if IsValid(ent) and ent:GetClass() == "weapon_scpslmicrohid" then CHUD_SCPSL.HIDs[ent] = true end
	end)
	-- a HID that's charging, firing, winding down or just made a sound: its holder is sent to everyone
	hook.Add("SetupPlayerVisibility", "ChudHIDLoud", function(ply)
		local now = CurTime()
		for w in pairs(CHUD_SCPSL.HIDs) do
			if IsValid(w) then
				local owner = w:GetOwner()
				if IsValid(owner) and (w:GetPhase() ~= 0 or now < (w.LoudUntil or 0)) and owner ~= ply then
					AddOriginToPVS(owner:GetPos())
				end
			else
				CHUD_SCPSL.HIDs[w] = nil
			end
		end
	end)
end

if SERVER then
	-- Is this the holder, or something that belongs to them (their ragdoll, worn armour/accessory props, held items,
	-- the TPIK fake gun)? None of those may ever be hit, or Z-City passes it on to the holder's organism as pain.
	local function belongsTo(ent, owner, wep)
		if not IsValid(ent) or not IsValid(owner) then return false end
		if ent == owner or ent == wep or ent == owner.FakeRagdoll then return true end
		if ent.fakeOwner == wep or ent:GetOwner() == owner then return true end
		if hg and hg.RagdollOwner and hg.RagdollOwner(ent) == owner then return true end
		local p, n = ent:GetParent(), 0
		while IsValid(p) and n < 8 do
			if p == owner or p == owner.FakeRagdoll or (hg and hg.RagdollOwner and hg.RagdollOwner(p) == owner) then return true end
			p, n = p:GetParent(), n + 1
		end
		return false
	end
	SWEP.BelongsToHolder = function(self, ent) return belongsTo(ent, self:GetOwner(), self) end

	-- Last line of defence: nothing a Micro-HID does (beam, overcharge blast, dissolve) hurts its own holder.
	hook.Add("EntityTakeDamage", "ChudMicroHIDNoSelfDamage", function(target, dmg)
		local inf, att = dmg:GetInflictor(), dmg:GetAttacker()
		local wep = IsValid(inf) and inf:GetClass() == "weapon_scpslmicrohid" and inf
			or (IsValid(att) and att:IsPlayer() and IsValid(att:GetActiveWeapon()) and att:GetActiveWeapon():GetClass() == "weapon_scpslmicrohid"
				and (dmg:IsDamageType(DMG_SHOCK) or dmg:IsDamageType(DMG_DISSOLVE)) and att:GetActiveWeapon())
		if not wep then return end
		local owner = wep:GetOwner()
		if IsValid(owner) and belongsTo(target, owner, wep) then
			dmg:SetDamage(0)
			dmg:ScaleDamage(0)
			return true
		end
	end, HOOK_HIGH) -- ULib priority (ignored without ULib), so it runs before Z-City's damage hooks

	-- evaporate (kill + dissolve the body), shared with the jailbird's charged slam: autorun/sh_chud_scpsl_tpik.lua
	function SWEP:Vaporize(ent)
		if self:BelongsToHolder(ent) then return end
		CHUD_SCPSL.Vaporize(self, ent)
	end

	function SWEP:Animate(name)
		self:PlayAnim(name)
		if name ~= "inspect" then self:StopSound("scpslhid/5417.wav") end
	end

	function SWEP:Reload()
		local owner = self:GetOwner()
		if IsValid(owner) and owner:KeyPressed(IN_RELOAD) then self:StartInspect() end
	end

	function SWEP:StartInspect()
		if self:GetPhase() ~= 0 or self:GetAnimationName() ~= "idle" then return end
		self:Animate("inspect")
		self:LoudSound("scpslhid/5417.wav", 8)
	end

	function SWEP:SetNativePhase(phase)
		if phase == self:GetPhase() then return end
		local old = self:GetPhase()
		self:SetPhase(phase)
		self:SetPhaseAt(CurTime())
		self.LoudUntil = math.max(self.LoudUntil or 0, CurTime() + 6) -- the wind-down clip is ~5 s
		if phase == 1 then
			self:Animate("chargeup_begin")
		elseif phase == 4 then
			self:Animate("shoot_begin")
			if self:GetFireMode() == 1 then self:SetEnergy(math.max(0, self:GetEnergy() - 0.1)) end
		elseif phase == 2 then
			if old == 4 then
				self:Animate("shoot_stop")
			elseif old == 1 or old == 3 then
				local elapsed = CurTime() - self:GetTAnimStart()
				if self:GetAnimationName() == "chargeup_begin" and elapsed < 0.6310827 then
					self:Animate("idle")
				else
					self:Animate("chargeup_abort")
				end
			end
		elseif phase == 0 then
			self.StandbyTime = 0
		end
		if phase ~= 4 then self.HIDExposure = nil end
	end

	function SWEP:BreakMicro()
		self:SetBroken(true)
		self:SetBrokenAt(CurTime())
		self:SetEnergy(math.max(0, self:GetEnergy() - 0.25))
		self:SetNativePhase(2)
		self:Animate("overcharge")
		self:LoudSound("scpslhid/5033.wav", 5)
		local owner = self:GetOwner()
		local origin = IsValid(owner) and owner:WorldSpaceCenter() or self:GetPos()
		-- native overload: 125 damage within 10 m
		-- the blast hurts everyone around except whoever is holding it
		local radius = 10 * U
		local char = self:GetCharacter()
		for _, ent in ipairs(ents.FindInSphere(origin, radius)) do
			if IsValid(ent) and ent ~= char and not self:BelongsToHolder(ent) and not ent:IsWeapon()
				and (ent:IsPlayer() or ent:IsNPC() or ent:IsNextBot() or ent:Health() > 0) then
				local pos = ent:WorldSpaceCenter()
				local tr = util.TraceLine({start = origin, endpos = pos, mask = MASK_SHOT,
					filter = function(e) return e ~= char and not self:BelongsToHolder(e) end})
				if not tr.Hit or tr.Entity == ent then
					local dmg = DamageInfo()
					dmg:SetAttacker(IsValid(owner) and owner or self)
					dmg:SetInflictor(self)
					dmg:SetDamage(125 * (1 - math.Clamp(origin:Distance(pos) / radius, 0, 1)))
					dmg:SetDamageType(bit.bor(DMG_BLAST, DMG_SHOCK))
					dmg:SetDamagePosition(pos)
					if CHUD_SCPSL.NoGib then CHUD_SCPSL.NoGib(ent) end -- no gibbing from the Micro-HID
					ent:TakeDamageInfo(dmg)
				end
			end
		end
		if IsValid(owner) then util.ScreenShake(origin, 5, 12, 1, 10 * U) end
	end

	function SWEP:DealDischarge(dt)
		local owner = self:GetOwner()
		if not IsValid(owner) then return end
		local mode = self:GetFireMode()
		local range = (mode == 0 and 6 or mode == 1 and 10 or 4) * U
		local origin, dir = self:GetAimOrigin()
		local char = self:GetCharacter()
		local own = function(e) return e == char or self:BelongsToHolder(e) end
		local wall = util.TraceLine({start = origin, endpos = origin + dir * range, mask = MASK_SHOT, filter = function(e)
			return not own(e) and not e:IsWeapon() and not e:IsPlayer() and not e:IsNPC()
		end})
		local endpoint = wall.HitPos
		self:SetNW2Vector("BeamEnd", endpoint)

		local t = (mode == 1 and 0.65 or 0.2) * U
		local mins, maxs = Vector(-t, -t, -t), Vector(t, t, t)
		local candidates
		if mode == 2 then
			candidates = ents.FindInSphere(origin, range)
		else
			candidates = ents.FindAlongRay(origin, endpoint, mins, maxs)
			local tr = util.TraceHull({start = origin, endpos = endpoint, mins = mins, maxs = maxs, mask = MASK_SHOT,
				filter = function(e) return not own(e) end})
			if IsValid(tr.Entity) then candidates[#candidates + 1] = tr.Entity end
		end

		local damaged = {}
		for _, ent in ipairs(candidates) do
			if IsValid(ent) and not own(ent) and not ent:IsWeapon()
				and (ent:IsPlayer() or ent:IsNPC() or ent:IsNextBot() or ent:Health() > 0 or ent:IsRagdoll()) then
				local pos = ent:NearestPoint(origin + dir * math.Clamp((ent:WorldSpaceCenter() - origin):Dot(dir), 0, range))
				local rel = pos - origin
				local inside = mode ~= 2 or rel:LengthSqr() <= U * U or rel:GetNormalized():Dot(dir) >= math.cos(math.rad(30))
				local sight = inside and util.TraceLine({start = origin, endpos = pos, mask = MASK_SHOT,
					filter = function(e) return not own(e) end})
				if inside and (not sight.Hit or sight.Entity == ent) and not damaged[ent] then
					local dmg = DamageInfo()
					dmg:SetAttacker(owner)
					dmg:SetInflictor(self)
					dmg:SetDamage((mode == 1 and 1000 or 400) * dt)
					dmg:SetDamageType(DMG_SHOCK)
					dmg:SetDamagePosition(pos)
					dmg:SetDamageForce(dir * 100)
					if CHUD_SCPSL.NoGib then CHUD_SCPSL.NoGib(ent) end -- no gibbing from the Micro-HID
					ent:TakeDamageInfo(dmg)
					damaged[ent] = true
					-- enough exposure to burn through its health: evaporate it
					local living = ent:IsPlayer() or ent:IsNPC() or ent:IsNextBot() or ent:IsRagdoll()
					if living and IsValid(ent) then
						self.HIDExposure = self.HIDExposure or {}
						local e = (self.HIDExposure[ent] or 0) + dmg:GetDamage()
						self.HIDExposure[ent] = e
						local need = ent:IsRagdoll() and 100 or math.max(ent:GetMaxHealth(), 100)
						if e >= need or (not ent:IsRagdoll() and ent:Health() <= 0) then
							self.HIDExposure[ent] = nil
							self:Vaporize(ent)
						end
					end
				end
			end
		end
	end

	function SWEP:ThinkAdd(owner)
		local now = CurTime()
		local dt = math.Clamp(now - (self.NextTickAt or now), 0, 0.1)
		self.NextTickAt = now

		local phase, mode, energy = self:GetPhase(), self:GetFireMode(), self:GetEnergy()
		local name = self:GetAnimationName()
		local elapsed = now - self:GetTAnimStart()

		-- native animation flow
		if name == "chargeup_begin" and elapsed >= 2.75 and (phase == 1 or phase == 3) then
			self:Animate("chargeup_loop")
		elseif name == "shoot_begin" and phase == 4 and elapsed >= (mode == 1 and 0.405 or 0.18) then
			self:Animate(mode == 1 and "shoot_loop_heavy" or "shoot_loop_light")
		elseif name ~= "idle" and name ~= "chargeup_loop" and name ~= "shoot_loop_light" and name ~= "shoot_loop_heavy" then
			local t = self.AnimList[name]
			local duration = t and t[2] or 0
			local stop = duration - 0.25
			if name == "draw" or name == "pickup" then stop = duration * 0.91847825 end
			if elapsed >= stop and name ~= "shoot_begin" then self:Animate("idle") end
		end

		local a, b = owner:KeyDown(IN_ATTACK), owner:KeyDown(IN_ATTACK2)
		name = self:GetAnimationName()
		local usable = energy > 0 and (not self:GetBroken() or now >= self:GetBrokenAt() + 3.333333)
			and (name == "idle" or name == "inspect" or phase ~= 0)

		if phase == 0 then
			self.StandbyTime = (self.StandbyTime or 0) + dt
			if usable and self.StandbyTime >= 1.5 and (a or (b and not self:GetBroken())) then
				self:SetFireMode(self:GetBroken() and 2 or a and 0 or 1)
				self:SetNativePhase(1)
			end
		elseif phase == 1 or phase == 3 or phase == 4 then
			local valid = energy > 0 and (mode == 1 and (a or b) or a)
			if not valid then
				self:SetNativePhase(2)
			elseif phase == 1 then
				local w = math.min(1, self:GetWindup() + dt / (mode == 1 and 7 or 3))
				self:SetWindup(w)
				if w >= 1 then self:SetNativePhase(a and 4 or 3) end
			elseif phase == 3 then
				if a then self:SetNativePhase(4)
				elseif now - self:GetPhaseAt() >= 8 then self:BreakMicro() end
			elseif phase == 4 then
				self:DealDischarge(dt)
			end
		elseif phase == 2 then
			local w = math.max(0, self:GetWindup() - dt / (mode == 1 and 7 or 1))
			self:SetWindup(w)
			if w <= 0 then self:SetNativePhase(0) end
		end

		phase, mode = self:GetPhase(), self:GetFireMode()
		local rate = mode == 1 and (phase == 1 and 0.01 or phase == 3 and 0.015 or phase == 4 and 0.1 or 0)
			or phase == 4 and (mode == 2 and 0.05 or 0.04) or 0
		self:SetEnergy(math.max(0, self:GetEnergy() - rate * dt))
	end
end

-- The Micro-HID addon's client code for the screen, audio, lights and electricity (bundled in chud_scpsl/microhid).
-- Its viewmodel pose system isn't needed: the model's own sequences carry the hands.
SLHID = SLHID or {}
SLHID.ViewScale = SLHID.ViewScale or 0.5
local HID_FILES = {"ui_data", "presentation_data", "audio_data", "fx_data", "client", "fx"}
if SERVER then
	for _, f in ipairs(HID_FILES) do AddCSLuaFile("chud_scpsl/microhid/" .. f .. ".lua") end
else
	local prev = _G.SWEP
	_G.SWEP = SWEP -- the addon files add their functions to the global SWEP
	for _, f in ipairs(HID_FILES) do include("chud_scpsl/microhid/" .. f .. ".lua") end
	_G.SWEP = prev

	-- material proxy the Micro-HID's materials use
	matproxy.Add({name = "SLHIDEnvMapTint",
		init = function(self, mat, values)
			local text = string.gsub(values.color or "[1 1 1]", "[%[%]]", "")
			local color = string.Explode(" ", text)
			self.color = Vector(tonumber(color[1]) or 1, tonumber(color[2]) or 1, tonumber(color[3]) or 1)
			self.min = tonumber(values.min) or 0
			self.max = tonumber(values.max) or 0.5
			if values.envmap then mat:SetTexture("$envmap", values.envmap) end
		end,
		bind = function(self, mat, ent)
			if not IsValid(ent) then return end
			local pos = ent:GetPos()
			if ent:IsWeapon() and IsValid(ent:GetOwner()) then pos = ent:GetOwner():EyePos() end
			local c = render.GetLightColor(pos)
			local target = math.Clamp((c.x * 0.2126 + c.y * 0.7152 + c.z * 0.0722) * 2, 0, 1)
			ent.SLHIDEnvTint = Lerp(math.Clamp(10 * RealFrameTime(), 0, 1), ent.SLHIDEnvTint or 0, target)
			mat:SetVector("$envmaptint", self.color * Lerp(ent.SLHIDEnvTint, self.min, self.max))
		end})
end

if CLIENT then
	-- FX/lights look the muzzle up on this model; point them at the TPIK rig
	function SWEP:UpdateWorldDrawModel()
		local mdl = self.worldModel
		if IsValid(mdl) and IsValid(self:GetOwner()) then
			self.WorldDrawModel = mdl
			return mdl
		end
	end

	function SWEP:DrawPostWorldModel()
		local mdl = self.worldModel
		if IsValid(mdl) and self.BindScreen and IsValid(self:GetOwner()) then self:BindScreen(mdl) end
	end

	-- discharge beam, drawn for everyone including yourself in first person (there is no viewmodel any more)
	local mats = {}
	local function mat(n) mats[n] = mats[n] or Material("scpslhid/fx/" .. n) return mats[n] end

	function SWEP:BeamWeight()
		local p, t = self:GetPhase(), CurTime() - self:GetPhaseAt()
		if p == 4 then return math.Clamp(t / 0.1, 0, 1) end
		if p == 2 and self:GetAnimationName() == "shoot_stop" then return 1 - math.Clamp(t / 0.1, 0, 1) end
		return 0
	end

	function SWEP:DrawDischargeBeam()
		local weight = self:BeamWeight()
		if weight <= 0 then return end
		local owner = self:GetOwner()
		local mdl = self.worldModel
		if not IsValid(owner) or not IsValid(mdl) then return end
		local id = mdl:LookupAttachment("muzzle")
		local att = id and id > 0 and mdl:GetAttachment(id)
		if not att then return end
		local origin = att.Pos

		local mode = self:GetFireMode()
		local range = (mode == 0 and 6 or mode == 1 and 10 or 4) * U
		local start, dir = self:GetAimOrigin()
		local char = self:GetCharacter()
		local finish = util.TraceLine({start = start, endpos = start + dir * range, mask = MASK_SHOT, filter = function(e)
			return e ~= owner and e ~= self and e ~= char and e:GetClass() ~= "gmod_hands" and not e:IsWeapon()
		end}).HitPos

		local width = 15.748 * 0.4837 * weight
		local clock = CurTime()
		local basis = (finish - origin):Angle()
		for ribbon = 1, 2 do
			local pts = {}
			for j = 0, 18 do
				local p = LerpVector(j / 18, origin, finish)
				if j > 0 and j < 18 then
					p = p + basis:Right() * math.sin(clock * 43 + j * 7 + ribbon) * width * 0.3
						+ basis:Up() * math.cos(clock * 37 + j * 11 + ribbon) * width * 0.3
				end
				pts[#pts + 1] = p
			end
			render.SetMaterial(mat("bloom_beam"))
			render.StartBeam(#pts)
			for j, p in ipairs(pts) do render.AddBeam(p, width * 2.8, (j - 1) / 18, Color(100, 135, 255, 65 * weight)) end
			render.EndBeam()
			render.OverrideBlend(true, BLEND_ONE, BLEND_ONE, BLENDFUNC_ADD)
			render.SetMaterial(mat("trail_" .. ((math.floor(clock * 24) + ribbon * 3) % 8)))
			render.StartBeam(#pts)
			for j, p in ipairs(pts) do render.AddBeam(p, width, (j - 1) / 18, Color(170 * weight, 190 * weight, 255 * weight, 255)) end
			render.EndBeam()
			render.OverrideBlend(false)
		end
		render.SetMaterial(mat("shock"))
		render.DrawSprite(finish, width * 2, width * 2, Color(170, 190, 255, 240 * weight))
	end
end

-- edited while the server runs (Lua autorefresh): register the new version
if CHUD_SCPSL and CHUD_SCPSL.Registered and not CHUD_SCPSL._building then
	timer.Simple(0, function() CHUD_SCPSL.Register(true) end)
end

return SWEP
