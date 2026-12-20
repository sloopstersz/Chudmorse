-- weapon_jailbird (SCP:SL Jailbird), rebuilt on the Chudmorse SCP:SL TPIK base.
-- Every animation comes from the SCP:SL viewmodel (v_jailbird.mdl) and drives the player's hands through TPIK.
--
-- LMB: swing (alternates left/right)            RMB: hold to charge up, release to dash (LMB or timeout to slam)
-- The charged slam evaporates whatever living thing it hits, like a Combine ball.
-- R: inspect                                    Durability lives on the weapon (10), so it survives being dropped.
local SWEP = {Primary = {}, Secondary = {}}

SWEP.Base = "weapon_chud_scpsl_tpik_base"
SWEP.PrintName = "Jailbird"
SWEP.Author = "Craft_Pig (Chudmorse TPIK port)"
SWEP.Category = "Weapons - Melee"
SWEP.Instructions = "LMB: swing | Hold RMB: charge up, release to dash, LMB to slam | R: inspect"
SWEP.Spawnable = true
SWEP.AdminOnly = false
-- Z-City's weapon selector puts SlotPos at index SlotPos-1, so SlotPos 0 landed at -1 and never showed up.
-- Slot 1 is where Z-City keeps its melee weapons.
SWEP.Slot = 1
SWEP.SlotPos = 2
SWEP.LootSize = {1, 5} -- tiles in the loot menu (width, height)
SWEP.HoldType = "melee2"

SWEP.WorldModel = "models/weapons/sweps/scpsl/jailbird/w_jailbird.mdl"
SWEP.WorldModelReal = "models/weapons/sweps/scpsl/jailbird/v_jailbird.mdl"
SWEP.WorldModelExchange = false

if CLIENT then
	SWEP.WepSelectIcon = surface.GetTextureID("vgui/hud/vgui_jailbird")
	SWEP.IconOverride = "vgui/hud/vgui_jailbird"
	SWEP.BounceWeaponIcon = false
end

SWEP.HoldPos = Vector(10, 0, -7)
SWEP.HoldAng = Angle(0, 0, 0)
SWEP.modelscale2 = 0.9
SWEP.ViewBobCamBone = "camera"
SWEP.ViewBobCamBase = "root"

-- how long each animation eases in from the previous one (s); 0 = cut
SWEP.AnimBlendIn = {draw = 0, ready = 0, idle = 0.25, swing_r = 0.08, swing_l = 0.08, swing_break = 0.08,
	chargeup = 0.12, chargeidle = 0.2, charge = 0.1, chargeswing = 0.06, chargeswing_break = 0.06}

SWEP.MaxDurability = 10
SWEP.HitDistance = 90
SWEP.SwingCooldown = 1
-- Normal swing hit = a sweep like Z-City's lead pipe (weapon_melee): for SwingSweepLength seconds, starting
-- SwingSweepStart into the swing, a fan of SwingRays rays turns across SwingRads degrees in the direction the
-- jailbird head travels (right->left for swing_r, left->right for swing_l), reaching furthest in the middle.
-- Everything it touches is hit once. The head crosses the screen 0.35-0.45 s into swing_01/02.
SWEP.SwingSweepStart = 0.32
SWEP.SwingSweepLength = 0.14
SWEP.SwingRads = 80
SWEP.SwingRays = 7
SWEP.SwingDamage = 50
SWEP.ChargeHitTime = 0.1
SWEP.ChargeDamage = 200
SWEP.ChargeTime = 2.5      -- dash length
SWEP.ChargeHoldMax = 2.5   -- dash starts by itself after holding this long once charged
SWEP.ChargeSpeed = 620 -- dash speed after a full charge (Z-City sprint is ~300)

-- sequences / lengths taken from v_jailbird.mdl
SWEP.AnimList = {
	["idle"] = {"idle", 5.3, true},
	["draw"] = {"draw", 1.45, false, "idle"},
	["ready"] = {"ready", 2.95, false, "idle"},
	["swing_r"] = {"swing_01", 1.75, false, "idle"},
	["swing_l"] = {"swing_02", 1.75, false, "idle"},
	["swing_break"] = {"swingbreak_01", 3.05, false},
	["chargeup"] = {"chargeup", 2.55, false, "chargeidle"},
	["chargeidle"] = {"chargeupidle", 3.7, true},
	["charge"] = {"charge", 0.55, true},
	["chargeswing"] = {"chargeswing", 1.2, false, "idle"},
	["chargeswing_break"] = {"chargeswingbreak", 2.45, false},
	["inspect1"] = {"inspect_01", 6.95, false, "idle"},
	["inspect2"] = {"inspect_02", 6.95, false, "idle"},
	["inspect3"] = {"inspect_03", 6.95, false, "idle"},
	["inspect4"] = {"inspect_04", 6.95, false, "idle"},
	["inspect5"] = {"inspect_05", 6.95, false, "idle"},
}

-- the model's sound events, played by the server so everyone hears them
local function snd(name, lvl)
	return function(self)
		local ent = self:GetCharacter()
		if IsValid(ent) then ent:EmitSound(name, lvl or 60) end
	end
end
SWEP.SVEvents = {
	["draw"] = {{0.011, snd("swep_scpsl_equip")}},
	["ready"] = {{0.006, snd("swep_scpsl_ready")}},
	["swing_break"] = {{0.219, snd("swep_scpsl_discard")}},
	["chargeswing_break"] = {{0.007, snd("swep_scpsl_discard")}},
	["inspect1"] = {{0.002, snd("swep_scpsl_jailbird_0")}},
	["inspect2"] = {{0.002, snd("swep_scpsl_jailbird_1")}},
	["inspect3"] = {{0.002, snd("swep_scpsl_jailbird_2")}},
	["inspect4"] = {{0.002, snd("swep_scpsl_jailbird_3")}},
	["inspect5"] = {{0.002, snd("swep_scpsl_jailbird_4")}},
}

-- the model's particle events (electric arcs/smoke on the "ball" attachment), client side
local function fxStart(name) return function(self) self:StartCLEffect(name, "ball") end end
local function fxStop(name) return function(self) self:StopCLEffect(name) end end
SWEP.CLEvents = {
	["idle"] = {{0, fxStop("jailbird_smoke")}},
	["swing_r"] = {{0.219, fxStart("jailbird_elc_low_dmg")}, {0.619, fxStart("jailbird_elc_high")}, {0.762, fxStart("jailbird_elc_low")}},
	["swing_l"] = {{0.219, fxStart("jailbird_elc_low_dmg")}, {0.762, fxStart("jailbird_elc_high")}, {0.952, fxStart("jailbird_elc_low")}},
	["swing_break"] = {{0.41, fxStart("jailbird_smoke")}, {0.874, fxStop("jailbird_smoke")}},
	["chargeswing_break"] = {{0.51, fxStart("jailbird_smoke")}, {0.986, fxStop("jailbird_smoke")}},
	["chargeup"] = {{0.196, fxStart("jailbird_elc_high")}, {0.392, fxStart("jailbird_elc_high")}, {0.588, fxStart("jailbird_elc_high")}},
	["inspect5"] = {{0.432, fxStart("jailbird_smoke")}, {0.791, fxStop("jailbird_smoke")}},
}

-- 0 idle, 1 charging up / charged (holding RMB), 2 dashing, 3 slam, 4 broken (removing)
function SWEP:SetupDataTablesAdd()
	self:NetworkVar("Int", 1, "Durability")
	self:NetworkVar("Int", 2, "State")
	self:NetworkVar("Bool", 1, "HasBeenDrawn")
	self:NetworkVar("Bool", 2, "SwingRight")
	self:NetworkVar("Float", 2, "StateAt")
	self:NetworkVar("Float", 3, "NextAction")
end

function SWEP:InitAdd()
	if SERVER then
		self:SetDurability(self.MaxDurability)
		self:SetSwingRight(true)
	end
end

if CLIENT then
	-- damaged look when durability is low (bodygroup "body": 0 normal, 1 worn)
	function SWEP:ApplyModelState(mdl)
		local bg = self:GetDurability() <= 2 and 1 or 0
		if mdl:GetBodygroup(0) ~= bg then mdl:SetBodygroup(0, bg) end
	end
end

function SWEP:DeployAdd(owner)
	self:SetState(0)
	self:SetNextAction(CurTime() + 0.6)
	if not self:GetHasBeenDrawn() then
		self:SetHasBeenDrawn(true)
		self:PlayAnim("ready")
	else
		self:PlayAnim("draw")
	end
end

function SWEP:HolsterAdd()
	if SERVER and (self:GetState() == 1 or self:GetState() == 2) then
		self:SetState(0)
	end
end

local function IsLiving(ent)
	return IsValid(ent) and (ent:IsPlayer() or ent:IsNPC() or ent:IsNextBot() or (hg and hg.RagdollOwner and IsValid(hg.RagdollOwner(ent))))
end

-- The hit is centred on the crosshair: a line trace first, then a slightly fatter one only if it's still aimed at
-- the crosshair (within 20 degrees), so nothing off to the side of the screen gets hit.
function SWEP:MeleeTrace()
	local owner = self:GetOwner()
	local start, dir = self:GetAimOrigin()
	local filter = {owner, self}
	if IsValid(owner.FakeRagdoll) then filter[#filter + 1] = owner.FakeRagdoll end
	local endpos = start + dir * self.HitDistance
	local tr = util.TraceLine({start = start, endpos = endpos, filter = filter, mask = MASK_SHOT_HULL})
	if not IsValid(tr.Entity) then
		local hull = util.TraceHull({start = start, endpos = endpos, filter = filter,
			mins = Vector(-6, -6, -6), maxs = Vector(6, 6, 6), mask = MASK_SHOT_HULL})
		if IsValid(hull.Entity) then
			local to = (hull.Entity:WorldSpaceCenter() - start):GetNormalized()
			if to:Dot(dir) >= math.cos(math.rad(20)) then
				hull.HitPos = hull.Entity:NearestPoint(hull.HitPos)
				tr = hull
			end
		end
	end
	return tr
end

if SERVER then
	function SWEP:UseDurability(n)
		if self.InfiniteDurability then return end -- Jailbird Arena
		self:SetDurability(math.max(self:GetDurability() - n, 0))
	end

	function SWEP:DealHit(damage, heavy)
		if not IsValid(self:GetOwner()) then return false end
		return self:ApplyHit(self:MeleeTrace(), damage, heavy)
	end

	-- one hit from a trace; true if it hurt something that counts for durability
	function SWEP:ApplyHit(tr, damage, heavy)
		local owner = self:GetOwner()
		local ent = tr.Entity
		if not IsValid(ent) then
			if tr.Hit then
				local e = EffectData() e:SetOrigin(tr.HitPos) e:SetNormal(tr.HitNormal)
				util.Effect("ManhackSparks", e)
			end
			return false
		end

		local living = IsLiving(ent)
		if not living and ent:Health() <= 0 and not IsValid(ent:GetPhysicsObject()) then return false end

		-- fully charged slam: does what a Combine ball does, the target is evaporated
		if heavy and living then
			CHUD_SCPSL.Vaporize(self, ent, true)
			ent:EmitSound("swep_scpsl_hit")
			return true
		end

		local dmg = DamageInfo()
		dmg:SetDamage(damage)
		dmg:SetAttacker(owner)
		dmg:SetInflictor(self)
		dmg:SetDamageType(bit.bor(DMG_CLUB, DMG_SHOCK))
		dmg:SetDamagePosition(tr.HitPos)
		dmg:SetDamageForce(tr.Normal * (heavy and 12000 or 4000))
		if CHUD_SCPSL.NoGib then CHUD_SCPSL.NoGib(ent) end -- no gibbing from the jailbird
		ent:TakeDamageInfo(dmg)

		local phys = ent:GetPhysicsObject()
		if not living and IsValid(phys) then phys:ApplyForceOffset(tr.Normal * (heavy and 9000 or 3000), tr.HitPos) end

		-- SCP:SL status effects only if the SEF addon is around (Chudmorse doesn't ship it)
		if ent:IsPlayer() and ent.ApplyEffect then
			if heavy then ent:ApplyEffect("Discharge", 2, 50, 1) ent:ApplyEffect("Hindered", 3, 80)
			else ent:ApplyEffect("Discharge", 2, 25, 1) end
		end

		ent:EmitSound("swep_scpsl_hit")
		local e = EffectData() e:SetOrigin(tr.HitPos) e:SetNormal(tr.HitNormal)
		util.Effect("ManhackSparks", e)
		if heavy then util.Effect("ElectricSpark", e) end
		return living or ent:Health() > 0
	end

	function SWEP:Swing()
		local owner = self:GetOwner()
		local tr = self:MeleeTrace()
		-- last durability point on something alive: the jailbird breaks on the hit
		if self:GetDurability() <= 1 and IsLiving(tr.Entity) then
			self:SetState(4)
			self:PlayAnim("swing_break")
			owner:EmitSound("swep_scpsl_swingr")
		else
			local right = self:GetSwingRight()
			self:PlayAnim(right and "swing_r" or "swing_l")
			owner:EmitSound(right and "swep_scpsl_swingr" or "swep_scpsl_swingl")
			self:SetSwingRight(not right)
		end
		owner:SetAnimation(PLAYER_ATTACK1)
		self:SetNextAction(CurTime() + self.SwingCooldown)

		-- right swing (and the break swing) travel right->left, left swing left->right
		local anim = self:GetTAnim()
		self.Sweep = {start = CurTime() + self.SwingSweepStart, dir = anim == "swing_l" and -1 or 1,
			serial = self:GetTAnimSerial(), hit = {}, counted = false, sparked = false}
	end

	function SWEP:SweepThink(owner)
		local sw = self.Sweep
		if not sw then return end
		if self:GetTAnimSerial() ~= sw.serial then self.Sweep = nil return end
		local now = CurTime()
		if now < sw.start then return end
		local frac = math.Clamp((now - sw.start) / self.SwingSweepLength, 0, 1)

		local start, aim = self:GetAimOrigin()
		local base = aim:Angle()
		local reach = self.HitDistance * math.max(0.6, 1 - math.abs(frac - 0.5) * 0.8)
		local rays = self.SwingRays
		local filter = function(e)
			return e ~= owner and e ~= self and e ~= owner.FakeRagdoll and not sw.hit[e]
		end

		owner:LagCompensation(true)
		for i = 0, rays - 1 do
			local a = Angle(base.p, base.y, base.r)
			a:RotateAroundAxis(a:Up(), sw.dir * (frac - 0.5) * self.SwingRads + (i - (rays - 1) / 2) * 1.5)
			local tr = util.TraceLine({start = start, endpos = start + a:Forward() * reach, filter = filter, mask = MASK_SHOT_HULL})
			local ent = tr.Entity
			if IsValid(ent) and not sw.hit[ent] then
				sw.hit[ent] = true
				if self:ApplyHit(tr, self.SwingDamage, false) and not sw.counted then
					sw.counted = true
					self:UseDurability(1)
				end
			elseif tr.HitWorld and not sw.sparked then
				sw.sparked = true
				local e = EffectData() e:SetOrigin(tr.HitPos) e:SetNormal(tr.HitNormal)
				util.Effect("ManhackSparks", e)
			end
		end
		owner:LagCompensation(false)

		if frac >= 1 then self.Sweep = nil end
	end

	function SWEP:Slam()
		local owner = self:GetOwner()
		self:SetState(3)
		self:SetStateAt(CurTime())
		if self:GetDurability() <= 2 then
			self:PlayAnim("chargeswing_break")
		else
			self:PlayAnim("chargeswing")
			owner:EmitSound("swep_scpsl_chargeswing")
		end
		owner:StopSound("swep_scpsl_charge")
		owner:SetAnimation(PLAYER_ATTACK1)

		local serial = self:GetTAnimSerial()
		timer.Simple(self.ChargeHitTime, function()
			if not IsValid(self) or self:GetTAnimSerial() ~= serial or not IsValid(self:GetOwner()) then return end
			self:UseDurability(2)
			self:DealHit(self.ChargeDamage, true)
		end)
	end

	function SWEP:Inspect()
		local d = self:GetDurability()
		local anim = d >= 9 and "inspect1" or d >= 8 and "inspect2" or d >= 6 and "inspect3" or d >= 3 and "inspect4" or "inspect5"
		self:PlayAnim(anim)
	end

	function SWEP:ThinkAdd(owner)
		self:SweepThink(owner)
		local now = CurTime()
		local state = self:GetState()
		local anim = self:GetTAnim()

		if state == 4 then
			if self:IsTAnimDone() then self:RemoveAndSwitch() end
			return
		end

		if state == 0 then
			if now < self:GetNextAction() then return end
			local busy = anim ~= "idle" and string.sub(anim, 1, 7) ~= "inspect" and not self:IsTAnimDone()
			if busy and anim ~= "swing_r" and anim ~= "swing_l" then return end

			if owner:KeyDown(IN_ATTACK) then
				self:Swing()
			elseif owner:KeyDown(IN_ATTACK2) and (anim == "idle" or string.sub(anim, 1, 7) == "inspect") then
				self:SetState(1)
				self:SetStateAt(now)
				self:PlayAnim("chargeup")
				owner:EmitSound("swep_scpsl_chargestart")
			elseif owner:KeyPressed(IN_RELOAD) and anim == "idle" then
				self:Inspect()
			end
		elseif state == 1 then
			-- needs the full charge-up before letting go starts the dash
			local charged = anim == "chargeidle"
			if not owner:KeyDown(IN_ATTACK2) then
				if charged then
					self:StartDash(owner)
				elseif self:GetTAnimElapsed() > 0.2 then
					-- let go too early: back to idle
					self:SetState(0)
					self:PlayAnim("idle")
					self:SetNextAction(now + 0.3)
				end
			elseif charged and self:GetTAnimElapsed() >= self.ChargeHoldMax then
				self:StartDash(owner)
			end
		elseif state == 2 then
			local tr = self:MeleeTrace()
			if owner:KeyPressed(IN_ATTACK) or now >= self:GetStateAt() + self.ChargeTime or IsLiving(tr.Entity) then
				self:Slam()
			end
		elseif state == 3 then
			if self:IsTAnimDone() or anim == "idle" then
				if self:GetDurability() <= 0 then
					self:SetState(4)
				else
					self:SetState(0)
					self:SetNextAction(now + 0.2)
				end
			end
		end

		if self:GetDurability() <= 0 and self:GetState() == 0 then
			self:SetState(4)
			self:PlayAnim("idle", 0.2, false)
		end
	end

	function SWEP:StartDash(owner)
		self:SetState(2)
		self:SetStateAt(CurTime())
		self:PlayAnim("charge")
		owner:EmitSound("swep_scpsl_charge")
	end

	function SWEP:OnRemoveAdd()
		local owner = self:GetOwner()
		if IsValid(owner) then owner:StopSound("swep_scpsl_charge") end
	end
end

-- the dash: forward at ChargeSpeed (predicted on both realms through the networked state)
hook.Add("SetupMove", "ChudJailbirdDash", function(ply, mv)
	local wep = ply:GetActiveWeapon()
	if not IsValid(wep) or wep:GetClass() ~= "weapon_jailbird" or not wep.GetState then return end
	if wep:GetState() ~= 2 then return end
	local speed = wep.ChargeSpeed or 380
	mv:SetForwardSpeed(speed)
	mv:SetSideSpeed(0)
	mv:SetMaxSpeed(speed)
	mv:SetMaxClientSpeed(speed)
	if ply:OnGround() then
		local fwd = ply:EyeAngles():Forward()
		fwd.z = 0
		fwd:Normalize()
		local vel = mv:GetVelocity()
		mv:SetVelocity(fwd * speed + Vector(0, 0, vel.z))
	end
end)

-- edited while the server runs (Lua autorefresh): register the new version
if CHUD_SCPSL and CHUD_SCPSL.Registered and not CHUD_SCPSL._building then
	timer.Simple(0, function() CHUD_SCPSL.Register(true) end)
end

return SWEP
