-- Ballin', ported to Chudmorse / Z-City TPIK (needs weapon_tpik_base from the gamemode)
-- Uses the bugbait hand rig (same as the snowball) with the basketball in the hand.
AddCSLuaFile()
SWEP.Base = "weapon_tpik_base"

local ballModel = Model("models/basketball.mdl")

SWEP.PrintName = "Ballin'"
SWEP.Author = "Wontairr"
SWEP.Instructions = "Hold LMB to charge your throw, release to throw.\nHold RMB to charge your dunk, release to dunk.\nR to show off."
SWEP.Category = "Ballin'"
SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Slot = 4
SWEP.SlotPos = 5

SWEP.Primary.ClipSize = -1
SWEP.Primary.DefaultClip = -1
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "none"
SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"
SWEP.DrawAmmo = false
SWEP.DrawCrosshair = false

SWEP.HoldType = "slam"
SWEP.ViewModel = ""
SWEP.WorldModel = ballModel
SWEP.WorldModelReal = "models/mmod/weapons/c_slam.mdl" -- two-handed carry, same rig as the SLAM
SWEP.WorldModelExchange = ballModel
SWEP.WorkWithFake = true

SWEP.HoldPos = Vector(-6, 0, -2)
SWEP.HoldAng = Angle(-5, 0, 0)
SWEP.setlh = true
SWEP.setrh = true

-- ball sits between the two hands; offset is in view space (forward, left, up)
SWEP.weaponPos = Vector(3, 0, 1)
SWEP.weaponAng = Angle(0, 0, 0)
SWEP.modelscale = 0.8

-- charge tuning (same numbers as the original addon)
SWEP.chargeSpeed = 0.03          -- seconds per charge step
SWEP.chargeStart = 1
SWEP.chargeStepPrimary = 0.13
SWEP.chargeStepSecondary = 0.15
SWEP.maxChargePrimary = 4
SWEP.maxChargeSecondary = 5
SWEP.Primary.FireDelay = 0.4

-- jumping while charging a dunk launches you higher
SWEP.DunkJumpBoost = 320      -- extra upward speed added to the jump

-- the thrown ball ignores its thrower for this long (no bouncing back into you)
SWEP.BallIgnoreOwnerTime = 2

SWEP.ShootSound = "ballinthrow"
SWEP.BallEntity = "prop_physics"
SWEP.SingleUse = false

SWEP.AnimList = {
	-- { sequence, time, cycling, reverse }
	["deploy"] = { "tripmine_draw", 0.8, false, false },
	["idle"]   = { "tripmine_idle", 1, true, false },
	["pull"]   = { "tripmine_idle", 1, true, false },
	["throw"]  = { "tripmine_attach1", 0.5, false, false },
	["show"]   = { "tripmine_draw", 1, false, false },
}

if CLIENT then
	SWEP.WepSelectIcon = Material("vgui/entities/weapon_ballin")
	SWEP.IconOverride = "vgui/entities/weapon_ballin"
	SWEP.BounceWeaponIcon = false
end

function SWEP:SetupDataTables()
	self:NetworkVar("Float", 0, "BallHiddenUntil")
end

function SWEP:InitAdd()
	self.charging = nil
	self.nextReady = 0
	self.nextIdle = 0
end

function SWEP:Deploy()
	self:PlayAnim("deploy")
	self:SetHold(self.HoldType)
	self.charging = nil
	self.nextIdle = CurTime() + 0.6
	return true
end

function SWEP:JumpThink(owner)
	local onGround = owner:OnGround()
	if self.charging == "dunk" and self.wasOnGround and not onGround
		and owner:KeyDown(IN_JUMP) and owner:GetVelocity().z > 0 then
		owner:SetVelocity(Vector(0, 0, self.DunkJumpBoost))
		owner:EmitSound("ballinbounce")
	end
	self.wasOnGround = onGround
end

-- a player's own ball can't hit or hurt them for a moment after it's thrown
local function isOwnBall(ball, ply)
	return ball:GetNW2Float("ballinSafeUntil", 0) > CurTime() and ball:GetNW2Entity("ballinThrower") == ply
end
hook.Add("ShouldCollide", "ballin_own_ball", function(a, b)
	if a:IsPlayer() and isOwnBall(b, a) then return false end
	if b:IsPlayer() and isOwnBall(a, b) then return false end
end)

if SERVER then
	hook.Add("EntityTakeDamage", "ballin_own_ball", function(target, dmg)
		local inf, att = dmg:GetInflictor(), dmg:GetAttacker()
		if not target:IsPlayer() then
			local rag = hg and hg.RagdollOwner and hg.RagdollOwner(target)
			if not IsValid(rag) then return end
			target = rag
		end
		if (IsValid(inf) and isOwnBall(inf, target)) or (IsValid(att) and isOwnBall(att, target)) then
			return true
		end
	end)
end

function SWEP:Holster(wep)
	self.charging = nil
	return true
end

function SWEP:PrimaryAttack() end
function SWEP:SecondaryAttack() end

function SWEP:Reload()
	if CLIENT then return end
	local owner = self:GetOwner()
	if not IsValid(owner) or not owner:KeyPressed(IN_RELOAD) then return end
	if self.charging or CurTime() < (self.nextReady or 0) then return end
	self:PlayAnim("show")
	self.nextIdle = CurTime() + 1.2
end

function SWEP:GetCharge()
	if not self.charging then return self.chargeStart end
	local dunk = self.charging == "dunk"
	local steps = (CurTime() - self.chargeBegan) / math.max(self.chargeSpeed, 0.001)
	local step = dunk and self.chargeStepSecondary or self.chargeStepPrimary
	local max = dunk and self.maxChargeSecondary or self.maxChargePrimary
	return math.Clamp(self.chargeStart + steps * step, 0, max)
end

function SWEP:ThinkAdd()
	if CLIENT then return end
	local owner = self:GetOwner()
	if not IsValid(owner) or not owner:IsPlayer() then return end
	if self.Thrown then return end

	local now = CurTime()

	-- start charging
	if not self.charging and now >= (self.nextReady or 0) then
		if owner:KeyDown(IN_ATTACK) then
			self.charging = "throw"
		elseif owner:KeyDown(IN_ATTACK2) then
			self.charging = "dunk"
		end
		if self.charging then
			self.chargeBegan = now
			self:PlayAnim("pull")
			self.nextIdle = math.huge
		end
	end

	self:JumpThink(owner)

	-- release
	if self.charging then
		local key = self.charging == "dunk" and IN_ATTACK2 or IN_ATTACK
		if not owner:KeyDown(key) then
			local dunk = self.charging == "dunk"
			local mul = self:GetCharge()
			self.charging = nil
			self:PlayAnim("throw")
			self:ThrowBall(dunk, mul)
			owner:ViewPunch(dunk and Angle(-5, 0, 0) or Angle(2, 0, 0))
			self.nextReady = now + self.Primary.FireDelay + (dunk and 0.3 or 0)
			self.nextIdle = now + (dunk and 0.8 or 0.6)
		end
		return
	end

	if now >= (self.nextIdle or 0) then
		self:PlayAnim("idle")
		self.nextIdle = math.huge
	end
end

if CLIENT then
	-- The base would pin the ball to one bone of the SLAM rig. Instead hide that copy and
	-- draw the ball ourselves between the rig's two hands, like the SLAM is held.
	function SWEP:DrawWorldModel2()
		local scale = self.modelscale
		local owner = self:GetOwner()
		local held = IsValid(owner)
		if held then self.modelscale = 0.001 end
		baseclass.Get("weapon_tpik_base").DrawWorldModel2(self)
		self.modelscale = scale

		if not held or self:GetBallHiddenUntil() > CurTime() then return end
		if owner.NotSeen or not owner.shouldTransmit then return end
		local wm = self.worldModel
		if not IsValid(wm) or wm:GetModel() ~= self.WorldModelReal then return end

		local rb, lb = wm:LookupBone("ValveBiped.Bip01_R_Hand"), wm:LookupBone("ValveBiped.Bip01_L_Hand")
		local rm, lm = rb and wm:GetBoneMatrix(rb), lb and wm:GetBoneMatrix(lb)
		if not rm then return end
		local mid = lm and (rm:GetTranslation() + lm:GetTranslation()) * 0.5 or rm:GetTranslation()

		local pos, ang = LocalToWorld(self.weaponPos, self.weaponAng, mid, owner:EyeAngles())

		if not IsValid(self.heldBall) then
			self.heldBall = ClientsideModel(self.WorldModelExchange)
			self.heldBall:SetNoDraw(true)
			local ball = self.heldBall
			self:CallOnRemove("remove_heldball", function() if IsValid(ball) then ball:Remove() end end)
		end
		local ball = self.heldBall
		ball:SetModelScale(self.modelscale)
		ball:SetRenderOrigin(pos)
		ball:SetRenderAngles(ang)
		ball:SetupBones()
		ball:DrawModel()
	end
end

local function physCallback(ent, data)
	if ent.BouncePlayed then return end
	ent:EmitSound("ballinbounce")
	ent.BouncePlayed = true
	timer.Simple(0.2, function()
		if IsValid(ent) then ent.BouncePlayed = false end
	end)
end

function SWEP:ThrowBall(throwDown, chargeMultiplier)
	local owner = self:GetOwner()
	if not IsValid(owner) then return end

	owner:SetAnimation(PLAYER_ATTACK1)
	self:EmitSound(self.ShootSound)
	self:SetBallHiddenUntil(CurTime() + (self.SingleUse and 999 or 0.5))

	if CLIENT then return end

	local entThrown = ents.Create(self.BallEntity)
	if not IsValid(entThrown) then return end
	if self.BallEntity == "prop_physics" then entThrown:SetModel(ballModel) end
	entThrown:SetModelScale(ballin_ballsize:GetFloat())
	entThrown.BasketBall = true

	local aimvec = owner:GetAimVector()
	local lookingDown = owner:EyeAngles().p > 25
	local eyePos = owner:EyePos()
	local pos
	if owner:GetEyeTrace().HitPos:Distance(eyePos) > 45 then
		pos = eyePos + aimvec * (throwDown and 50 or 30)
	else
		pos = eyePos + aimvec * 0.9
	end

	entThrown:SetPos(pos)
	entThrown:SetAngles(owner:EyeAngles())
	entThrown:SetOwner(owner)
	entThrown:SetNW2Entity("ballinThrower", owner)
	entThrown:SetNW2Float("ballinSafeUntil", CurTime() + self.BallIgnoreOwnerTime)
	entThrown:SetCustomCollisionCheck(true)
	entThrown:Spawn()
	timer.Simple(self.BallIgnoreOwnerTime + 0.05, function()
		if IsValid(entThrown) then entThrown:CollisionRulesChanged() end
	end)

	local c = string.Split(ballin_trailcolor:GetString(), " ")
	local r, g, b = tonumber(c[1]) or 255, tonumber(c[2]) or 255, tonumber(c[3]) or 255
	if throwDown then
		util.SpriteTrail(entThrown, 0, Color(r, g, b, 100), false, 10, 1, 1.2, 1 / 16 * 0.5, "trails/smoke")
	else
		util.SpriteTrail(entThrown, 0, Color(r, g, b, 60), false, 10, 1, 0.7, 1 / 16 * 0.5, "trails/smoke")
	end

	if self.SingleUse then
		entThrown.Dunk = throwDown
	elseif throwDown then
		local callbackID
		local admin = self:GetClass() == "weapon_ballinadmin"
		callbackID = entThrown:AddCallback("PhysicsCollide", function()
			entThrown:EmitSound(admin and "ballindunkadmin" or "ballindunk")
			entThrown:RemoveCallback("PhysicsCollide", callbackID)
		end)
	else
		entThrown:AddCallback("PhysicsCollide", physCallback)
		entThrown.BouncePlayed = false
	end

	local phys = entThrown:GetPhysicsObject()
	if not IsValid(phys) then entThrown:Remove() return end
	phys:SetMaterial("gmod_bouncy")
	phys:SetMass(55 * ballin_ballmass:GetFloat())

	local forceMul = ballin_ballforce_multiplier:GetFloat()
	if not throwDown then
		phys:ApplyForceCenter(aimvec * (25000 * chargeMultiplier * forceMul))
		if lookingDown then
			owner:SetVelocity(-aimvec * 300 * ballin_jumpforce_multiplier:GetFloat())
		end
	else
		local down = Vector(0, 0, -25000 * chargeMultiplier * forceMul)
		phys:ApplyForceCenter(aimvec * 48000 + down)
		phys:ApplyForceCenter(down)
		owner:SetVelocity(Vector(0, 0, -300 * chargeMultiplier * forceMul))

		-- dunk stop: freeze for a moment if something is right around you
		local hull = Vector(90, 90, 90)
		local tr = util.TraceHull({
			start = owner:GetPos(),
			endpos = owner:GetPos(),
			mins = -hull,
			maxs = hull,
			filter = function(ent) return not (ent.BasketBall or ent == owner or ent == entThrown) end
		})
		if tr.Hit then
			owner:SetMoveType(MOVETYPE_NONE)
			owner:ViewPunch(Angle(50, 0, 0))
			timer.Simple(0.2, function()
				if IsValid(owner) then owner:SetMoveType(MOVETYPE_WALK) end
			end)
		end
	end

	cleanup.Add(owner, "props", entThrown)
	undo.Create("Thrown Ball")
		undo.AddEntity(entThrown)
		undo.SetPlayer(owner)
	undo.Finish()

	if self.SingleUse then
		self.Thrown = true
		local cls = self:GetClass()
		timer.Simple(0.3, function()
			if not IsValid(owner) then return end
			owner:StripWeapon(cls)
			owner:SelectWeapon("weapon_hands_sh")
		end)
		return
	end

	timer.Simple(10, function()
		if not IsValid(entThrown) then return end
		local effectData = EffectData()
		effectData:SetOrigin(entThrown:GetPos())
		util.Effect("balloon_pop", effectData)
		entThrown:Remove()
	end)
end
