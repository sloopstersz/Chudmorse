-- Boogie Bomb (by Framboise), ported to Chudmorse / Z-City TPIK. Held and thrown like the M67
-- grenade (same rig and animations, the grenade swapped for the bomb). One use: it's gone once thrown (picked-up extras stack, up to 3).
-- Everyone caught in the blast dances until the music stops or they get hit (lua/boogiebomb/).
AddCSLuaFile()
SWEP.Base = "weapon_hg_bugbait"

local bombModel = Model("models/boogiebomb/boogiebomb.mdl")

SWEP.PrintName = "Boogie Bomb"
SWEP.Author = "Framboise"
SWEP.Instructions = "Throw it and everyone caught in the blast has to dance until the music stops or they get hit.\n\nHold LMB and release to throw.\nHold RMB and release to lob it underhand."
SWEP.Category = "Weapons - Other"
SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Slot = 4
SWEP.SlotPos = 3

SWEP.WorldModel = bombModel
SWEP.ENT = "ent_hg_boogiebomb"
SWEP.timeToBoom = 10 -- skips the bugbait base looking this up from the entity

-- in the hand: the M67 grenade rig (bone 57 = the grenade, swapped for the bomb;
-- tune live with chud_tpik_wpos / chud_tpik_wang / chud_tpik_wscale)
SWEP.WorldModelReal = "models/weapons/zcity/c_m67.mdl"
SWEP.WorldModelExchange = bombModel
SWEP.basebone = 57
SWEP.weaponPos = Vector(0, 0, 0.9)
SWEP.weaponAng = Angle(0, 0, 0)
SWEP.modelscale = 0.5
SWEP.HoldType = "camera"
SWEP.HoldPos = Vector(2, 0.2, -1.5)
SWEP.HoldAng = Angle(0, 0, 0)
SWEP.ViewBobCamBase = "ValveBiped.Bip01_L_UpperArm"
SWEP.ViewBobCamBone = "ValveBiped.Bip01_R_Hand"
SWEP.ViewPunchDiv = 50
SWEP.CallbackTimeAdjust = 0.1
SWEP.setlh = true
SWEP.setrh = true
SWEP.ItemsBones = {
	["Grenade"] = {57},
	["Spoon"] = {58},
	["Pin"] = {59, 60, 61},
}
SWEP.MaxCount = 3

if CLIENT then
	SWEP.BounceWeaponIcon = false
end

-- after a throw: one fewer bomb; none left -> back to hands
local function UseUp(self)
	timer.Simple(0.35, function()
		if not IsValid(self) then return end
		self.count = (self.count or 1) - 1
		if self.count < 1 then
			local owner = self:GetOwner()
			if IsValid(owner) and owner:IsPlayer() then owner:SelectWeapon("weapon_hands_sh") end
			self:Remove()
			return
		end
		self:PlayAnim("deploy")
		self:SetShowGrenade(true)
		self:SetShowSpoon(true)
		self:SetShowPin(true)
	end)
end

local function DoThrow(self, force, posAdj, angAdj)
	local owner = self:GetOwner()
	local allowed = hook.Run("BoogieBomb_CanThrow", owner) ~= false
	if allowed then self:Throw(force, self.SpoonTime or CurTime(), nil, posAdj, angAdj) end
	self.InThrowing = false
	self.ReadyToThrow = false
	self.IsLowThrow = false
	self.SpoonTime = false
	self.Spoon = true
	if not allowed then return end
	hook.Run("BoogieBomb_Thrown", owner)
	UseUp(self)
end

-- the M67's animations
SWEP.AnimList = {
	["deploy"] = { "draw", 1, false },
	["attack"] = { "throw", 0.8, false, false, function(self)
		if CLIENT then return end
		DoThrow(self, 1300, Vector(2, 4, 0), Angle(-40, 0, 0))
	end, 0.65 },
	["attack2"] = { "lowthrow", 0.8, false, false, function(self)
		if CLIENT then return end
		DoThrow(self, 750, Vector(0, 4, -6), Angle(40, 0, 0))
	end, 0.6 },
	["pullbackhigh"] = { "pullbackhigh", 1.5, false, false, function(self)
		self:SetShowPin(false)
		self.ReadyToThrow = true
	end, 0.8 },
	["pullbacklow"] = { "pullbacklow", 1.5, false, false, function(self)
		self:SetShowPin(false)
		self.IsLowThrow = true
		self.ReadyToThrow = true
	end, 0.8 },
	["idle"] = { "draw", 1, false, false },
}

-- no squeeze / antlion call on R
function SWEP:Reload() end

-- picking up another one adds to the stack
function SWEP:PickupFunc(ply)
	local wep = ply:GetWeapon(self:GetClass())
	if IsValid(wep) and wep ~= self and (wep.count or 0) < self.MaxCount then
		wep.count = math.min(wep.count + (self.count or 1), self.MaxCount)
		self.count = 0
		self:Remove()
		return true
	end
	return false
end

-- ---------------------------------------------------------------------------
-- Thrown bomb (registered here so it exists as soon as this weapon loads)
-- ---------------------------------------------------------------------------
do
	local ENT = {}
	ENT.Type = "anim"
	ENT.Base = "base_anim"
	ENT.PrintName = "Boogie Bomb"
	ENT.Category = "ZCity Other"
	ENT.Spawnable = false
	ENT.DoNotDuplicate = true
	ENT.DisableDuplicator = true

	if CLIENT then
		function ENT:Draw() self:DrawModel() end
	end

	if SERVER then
		function ENT:Initialize()
			self:SetModel(bombModel)
			self:PhysicsInit(SOLID_VPHYSICS)
			self:SetMoveType(MOVETYPE_VPHYSICS)
			self:SetSolid(SOLID_VPHYSICS)
			self:DrawShadow(true)
			local phys = self:GetPhysicsObject()
			if IsValid(phys) then
				phys:Wake()
				phys:AddAngleVelocity(VectorRand() * 400)
			end
			local fuse = BoogieBomb and BoogieBomb.Config and BoogieBomb.Config.FuseMaxTime or 10
			self.DieTime = CurTime() + fuse
		end

		-- goes off on the first thing it touches
		function ENT:PhysicsCollide(data)
			if self.Exploded then return end
			self.Exploded = true
			self.ExplodePos = data.HitPos - data.HitNormal * 2
			self:NextThink(CurTime())
		end

		function ENT:OnTakeDamage()
			if self.Exploded then return end
			self.Exploded = true
			self:NextThink(CurTime())
		end

		function ENT:Think()
			if self.Exploded then
				if not self.Done then
					self.Done = true
					local thrower = self.owner
					if not (IsValid(thrower) and thrower:IsPlayer()) then
						local o = self:GetOwner()
						thrower = IsValid(o) and o:IsPlayer() and o or (hg and hg.RagdollOwner and IsValid(o) and hg.RagdollOwner(o)) or NULL
					end
					if BoogieBomb and BoogieBomb.Explode then
						BoogieBomb.Explode(self.ExplodePos or self:GetPos(), thrower)
					end
					if hg and hg.EmitAISound then hg.EmitAISound(self:GetPos(), 512, 8, 128) end
					self:Remove()
				end
				return
			end
			if CurTime() >= (self.DieTime or 0) then
				self.Exploded = true
				self.ExplodePos = self:GetPos()
			end
			self:NextThink(CurTime())
			return true
		end
	end

	scripted_ents.Register(ENT, "ent_hg_boogiebomb")
end
