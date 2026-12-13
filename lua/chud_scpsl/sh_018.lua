-- weapon_scpsl_018 (SCP-018), rebuilt on the Chudmorse SCP:SL TPIK base.
-- Every animation comes from the SCP:SL viewmodel (v_018.mdl) and drives the player's hands through TPIK.
-- One ball per item, Z-City grenade style (no HL2 ammo): it's removed once thrown.
--
-- Hold LMB: wind up, release to throw hard      RMB while wound up: soft throw      R while wound up: cancel
local SWEP = {Primary = {}, Secondary = {}}

SWEP.Base = "weapon_chud_scpsl_tpik_base"
SWEP.PrintName = "SCP-018"
SWEP.Author = "Craft_Pig, Aaron (Chudmorse TPIK port)"
SWEP.Category = "Weapons - Explosive"
SWEP.Instructions = "Hold LMB: wind up, release to throw | RMB while wound up: soft throw | R: cancel"
SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Slot = 4
SWEP.SlotPos = 6
SWEP.HoldType = "grenade"

SWEP.WorldModel = "models/weapons/sweps/scpsl/018/w_018.mdl"
SWEP.WorldModelReal = "models/weapons/sweps/scpsl/018/v_018.mdl"
SWEP.WorldModelExchange = false

if CLIENT then
	SWEP.WepSelectIcon = surface.GetTextureID("vgui/hud/vgui_018")
	SWEP.IconOverride = "vgui/hud/vgui_018"
	SWEP.BounceWeaponIcon = false
end

-- the original addon's viewmodel drawn at the eyes (Z-City's TPIK base moves the rig HoldPos.x - 4 forward, so
-- x = 4 puts it exactly at the eyes). Scaled to 0.75: SCP:SL hands are ~1.55x HL2 hands, and Z-City copies the rig's
-- finger joints onto the player, so full size stretched the fingers. Scaling around the eyes keeps the first-person
-- view the same.
SWEP.HoldPos = Vector(4, 0, 0)
SWEP.HoldAng = Angle(0, 0, 0)
SWEP.modelscale2 = 0.75
SWEP.ViewBobCamBone = "camera"
SWEP.ViewBobCamBase = "root"
SWEP.TuneVersion = 2 -- placements saved before the grip rework are ignored

-- the ball in the hand: exactly where SCP:SL's own animation holds it (v_018's "main" bone against its R_Hand, the
-- same in every holding animation), on the player's final right hand, so the copied fingers wrap it
SWEP.HandItemModel = "models/weapons/sweps/scpsl/018/w_018.mdl"
SWEP.HandItemGripPos = Vector(6.496, -1.79, -0.925) -- rig units, scaled by modelscale2
SWEP.HandItemGripAng = Angle(27.9, 112.35, -121.16)
SWEP.HandItemAlign = Angle(180, 0, 0) -- w_018's axes onto the rig ball's
SWEP.HandItemCenter = Vector(-0.013, 2.185, 0.168) -- w_018's ball centre
SWEP.HandItemModelScale = 0.75 -- w_018 is the rig ball at 4/3 size
SWEP.HandItemPos = Vector(-0.27, -1.05, 1.60) -- nudge from the grip (hand axes), tuned in game Dec 13
SWEP.HandItemAng = Angle(-85.32, 73.64, 0.00)
SWEP.HandItemScale = 1.233 -- a bit bigger than what the fingers wrap (the thrown ball matches)

-- how long each animation eases in from the previous one (s); 0 = cut
SWEP.AnimBlendIn = {draw = 0, ready = 0, idle = 0.2, aim = 0.1, aimidle = 0.15, cancel = 0.1, throw = 0.05, throwsoft = 0.05}

SWEP.BallEnt = "ent_chud_scp018"
SWEP.ThrowVelocity = 750
SWEP.SoftThrowVelocity = 350
-- when the ball leaves the hand (s into the animation) and where the hand is then (rig units: x forward, y left,
-- z up from the eyes), read from v_018's throw / throw_weak; the server spawns the ball there
SWEP.ThrowRelease = {throw = 0.233, throwsoft = 0.4}
SWEP.ThrowReleasePos = {throw = Vector(14.91, -5.4, 5.33), throwsoft = Vector(24.28, 2.54, -5.34)}

-- sequences / lengths taken from v_018.mdl
SWEP.AnimList = {
	["idle"] = {"idle", 1, true},
	["draw"] = {"draw", 0.8, false, "idle"},
	["ready"] = {"ready", 2.067, false, "idle"},
	["aim"] = {"throw_aim", 0.4, false, "aimidle"},
	["aimidle"] = {"throw_idle", 2.7, true},
	["cancel"] = {"throw_out", 0.4, false, "idle"},
	["throw"] = {"throw", 0.8, false},
	["throwsoft"] = {"throw_weak", 0.8, false},
}

local function snd(name)
	return function(self)
		local ent = self:GetCharacter()
		if IsValid(ent) then ent:EmitSound(name, 60) end
	end
end
SWEP.SVEvents = {
	["draw"] = {{0, snd("scpsl_grenade_equip")}},
	["ready"] = {{0, snd("scpsl_grenade_equip")}},
	["aim"] = {{0, snd("scpsl_grenade_begin")}},
	["cancel"] = {{0, snd("scpsl_grenade_cancel")}},
	["throw"] = {{0, snd("scpsl_grenade_throw")}},
	["throwsoft"] = {{0, snd("scpsl_grenade_throw")}},
}

-- 0 idle, 1 winding up / wound up, 2 throwing, 3 thrown
function SWEP:SetupDataTablesAdd()
	self:NetworkVar("Int", 1, "State")
	self:NetworkVar("Bool", 1, "HasBeenDrawn")
	self:NetworkVar("Float", 2, "NextAction")
end

if CLIENT then
	-- the rig's own ball stays hidden: in SCP:SL's throw animations it stays behind the shoulder while the hand swings
	-- (off screen in first person), so the base draws w_018 on the player's hand instead (HandItem*)
	function SWEP:ApplyModelState(mdl)
		if mdl:GetBodygroup(0) ~= 1 then mdl:SetBodygroup(0, 1) end
	end

	-- in the hand until the server has thrown it (or shortly after the release point, if that update is late)
	function SWEP:ShowHandItem()
		if self:GetState() == 3 then return false end
		local anim = self:GetTAnim()
		local rel = self.ThrowRelease[anim]
		return not rel or CurTime() - self:GetTAnimStart() < rel + 0.15
	end
end

function SWEP:DeployAdd(owner)
	self:SetState(0)
	self:SetNextAction(CurTime() + 0.3)
	if not self:GetHasBeenDrawn() then
		self:SetHasBeenDrawn(true)
		self:PlayAnim("ready")
	else
		self:PlayAnim("draw")
	end
end

function SWEP:HolsterAdd()
	if SERVER and self:GetState() == 1 then self:SetState(0) end
	return true
end

if SERVER then
	function SWEP:ThrowBall(soft)
		local owner = self:GetOwner()
		if not IsValid(owner) then return end
		local start, dir = self:GetAimOrigin()
		local char = self:GetCharacter()
		local filter = {owner, char, self}

		local ent = ents.Create(self.BallEnt)
		if not IsValid(ent) then return end
		-- the thrown ball is the same size as the one in the hand
		local scale = (self.HandItemModelScale or 0.75) * (self.modelscale2 or 1) * (self.HandItemScale or 1)
		local radius = 2.12 * scale

		-- leave from where the hand is at the release point (the rig sits at the eyes, see HoldPos), never in a wall
		local eyeAng = owner:EyeAngles()
		local rigPos = start + eyeAng:Forward() * (self.HoldPos.x - 4) + eyeAng:Right() * self.HoldPos.y + eyeAng:Up() * self.HoldPos.z
		local _, rigAng = LocalToWorld(vector_origin, self.HoldAng, vector_origin, eyeAng)
		local lp = self.ThrowReleasePos[soft and "throwsoft" or "throw"] or Vector(20, 0, 0)
		local want = LocalToWorld(lp * (self.modelscale2 or 1), angle_zero, rigPos, rigAng)
		local mins, maxs = Vector(-radius, -radius, -radius), Vector(radius, radius, radius)
		local tr = util.TraceHull({start = start, endpos = want, mins = mins, maxs = maxs, filter = filter, mask = MASK_SOLID})
		local pos = tr.HitPos
		if tr.StartSolid then pos = start end

		-- fly at whatever the crosshair is on, not parallel to it from the hand
		local aim = util.TraceLine({start = start, endpos = start + dir * 4096, filter = filter, mask = MASK_SHOT})
		local throwDir = dir
		if aim.HitPos:DistToSqr(start) > 80 * 80 then throwDir = (aim.HitPos - pos):GetNormalized() end

		ent.BallScale = scale
		ent:SetPos(pos)
		ent:SetAngles(throwDir:Angle())
		ent.DamageDealer = owner
		ent:Spawn()
		ent:Activate()
		ent:SetPhysicsAttacker(owner, 10)

		local phys = ent:GetPhysicsObject()
		if IsValid(phys) then
			phys:SetVelocity(throwDir * (soft and self.SoftThrowVelocity or self.ThrowVelocity) + owner:GetVelocity() * 0.5)
		end
		owner:DoAnimationEvent(ACT_HL2MP_GESTURE_RANGE_ATTACK_GRENADE)
	end

	function SWEP:StartThrow(soft)
		self:SetState(2)
		local anim = soft and "throwsoft" or "throw"
		self:PlayAnim(anim)
		local serial = self:GetTAnimSerial()
		timer.Simple(self.ThrowRelease[anim] or 0.3, function()
			if not IsValid(self) or self:GetTAnimSerial() ~= serial or not IsValid(self:GetOwner()) then return end
			self:ThrowBall(soft)
			self:SetState(3)
		end)
	end

	function SWEP:ThinkAdd(owner)
		local now = CurTime()
		local state = self:GetState()
		local anim = self:GetTAnim()

		if state == 0 then
			if now < self:GetNextAction() or anim ~= "idle" then return end
			if owner:KeyDown(IN_ATTACK) then
				self:SetState(1)
				self:PlayAnim("aim")
			end
		elseif state == 1 then
			local wound = anim == "aimidle"
			if owner:KeyPressed(IN_RELOAD) then
				self:SetState(0)
				self:PlayAnim("cancel")
				self:SetNextAction(now + 0.5)
			elseif wound and owner:KeyDown(IN_ATTACK2) then
				self:StartThrow(true)
			elseif wound and not owner:KeyDown(IN_ATTACK) then
				self:StartThrow(false)
			end
		elseif state == 3 then
			if self:IsTAnimDone() then self:RemoveAndSwitch() end
		end
	end
end

-- edited while the server runs (Lua autorefresh): register the new version
if CHUD_SCPSL and CHUD_SCPSL.Registered and not CHUD_SCPSL._building then
	timer.Simple(0, function() CHUD_SCPSL.Register(true) end)
end

return SWEP
