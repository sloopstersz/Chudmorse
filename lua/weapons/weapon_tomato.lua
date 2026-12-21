-- Tomato, ported to Chudmorse / Z-City TPIK. Behaves like the bugbait (same hands, throw,
-- R to squeeze) but it's one use: once thrown it's gone. Picked-up extras stack (up to 3).
AddCSLuaFile()
SWEP.Base = "weapon_hg_bugbait"

local tomatoModel = Model("models/foodnhouseholditems/tomato.mdl")

SWEP.PrintName = "Tomato"
SWEP.Author = "( Bigby Wolf )"
SWEP.Instructions = "A ripe tomato. Throw it at someone you don't like.\n\nHold LMB and release to throw.\nHold RMB and release to lob it underhand.\nR to squeeze it."
SWEP.Category = "Weapons - Other"
SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.WorldModel = tomatoModel
SWEP.ENT = "ent_hg_tomato"
SWEP.timeToBoom = 5 -- skips the bugbait base looking this up from the entity (it errors if the entity isn't loaded yet)

-- in the hand (bugbait rig, bone 39 = the bugbait itself, hidden and swapped for the tomato)
SWEP.WorldModelReal = "models/mmod/weapons/c_bugbait.mdl"
SWEP.WorldModelExchange = tomatoModel
SWEP.basebone = 39
SWEP.weaponPos = Vector(0, -0.5, 0.5)
SWEP.weaponAng = Angle(0, 0, 0)
SWEP.modelscale = 0.8
SWEP.setlh = false

if CLIENT then
	SWEP.WepSelectIcon = Material("vgui/entities/weapon_tomato")
	SWEP.IconOverride = "vgui/entities/weapon_tomato"
	SWEP.BounceWeaponIcon = false
end

-- after a throw: one fewer tomato; out of tomatoes -> back to hands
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
	end)
end

SWEP.AnimList = {
	["deploy"] = { "draw", 0.6, false, false },
	["attack"] = { "throw", 0.6, false, false, function(self)
		if CLIENT then return end
		self:Throw(900, self.SpoonTime or CurTime(), nil, Vector(2, 4, 0), Angle(-40, 0, 0))
		self.InThrowing = false
		self.ReadyToThrow = false
		self.IsLowThrow = false
		self.SpoonTime = false
		self.Spoon = true
		UseUp(self)
	end, 0.65 },
	["attack2"] = { "throw", 0.6, false, false, function(self)
		if CLIENT then return end
		self:Throw(600, self.SpoonTime or CurTime(), nil, Vector(-2, 4, 0), Angle(40, 0, 0))
		self.InThrowing = false
		self.ReadyToThrow = false
		self.IsLowThrow = false
		self.SpoonTime = false
		self.Spoon = true
		UseUp(self)
	end, 0.6 },
	["pullbackhigh"] = { "drawback", 0.2, false, false, function(self)
		self:SetShowPin(false)
		self.ReadyToThrow = true
	end, 0.8 },
	["pullbacklow"] = { "drawback", 0.2, false, false, function(self)
		self:SetShowPin(false)
		self.IsLowThrow = true
		self.ReadyToThrow = true
	end, 0.8 },
	["idle"] = { "idle01", 1, true, false },
	["special"] = { "squeeze", 1, false, false },
}

-- R: squeeze it like the bugbait (just squishy, no antlion stuff)
local squishSounds = {
	"physics/flesh/flesh_squishy_impact_hard1.wav",
	"physics/flesh/flesh_squishy_impact_hard2.wav",
	"physics/flesh/flesh_squishy_impact_hard3.wav",
	"physics/flesh/flesh_squishy_impact_hard4.wav",
}

function SWEP:Reload()
	local time = CurTime()
	if (self.SqueezeCD or 0) > time then return end
	self.SqueezeCD = time + 2
	self:PlayAnim("special", 0.6)
	if SERVER then
		self:EmitSound(squishSounds[math.random(#squishSounds)], 65, math.random(110, 125))
	end
end


-- The thrown tomato entity is registered right here too, so it exists as soon as this weapon
-- loads (a brand-new entity file isn't picked up until the map restarts).
do
	-- Thrown tomato: splats on impact like the bugbait, but red.

	local ENT = {}
	ENT.Type = "anim"
	ENT.Base = "base_anim"
	ENT.PrintName = "Tomato"
	ENT.Category = "ZCity Other"
	ENT.Spawnable = true
	ENT.AdminOnly = false
	ENT.IconOverride = "vgui/entities/weapon_tomato"

	if CLIENT then
		function ENT:Draw() self:DrawModel() end
	end

	if SERVER then
	local splatSounds = {
		"physics/flesh/flesh_squishy_impact_hard1.wav",
		"physics/flesh/flesh_squishy_impact_hard2.wav",
		"physics/flesh/flesh_squishy_impact_hard3.wav",
		"physics/flesh/flesh_squishy_impact_hard4.wav",
	}

	function ENT:Initialize()
		self:SetModel("models/foodnhouseholditems/tomato.mdl")
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetMoveType(MOVETYPE_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:DrawShadow(true)
		self:SetUseType(USE_TOGGLE)
		self:SetCollisionGroup(COLLISION_GROUP_WEAPON)
		timer.Simple(0.1, function()
			if IsValid(self) then self:SetCollisionGroup(COLLISION_GROUP_NONE) end
		end)
		local phys = self:GetPhysicsObject()
		if IsValid(phys) then
			phys:SetMass(3)
			phys:Wake()
			phys:AddAngleVelocity(VectorRand() * 200)
		end
	end

	function ENT:PhysicsCollide(data, physobj)
		if data.DeltaTime > 0.2 and data.Speed > 120 then self:Detonate(data) end
	end

	function ENT:Use(ply)
		if self:IsPlayerHolding() then return end
		ply:PickupObject(self)
	end

	function ENT:OnTakeDamage(dmginfo)
		self:TakePhysicsDamage(dmginfo)
		if dmginfo:GetDamage() >= 1 then self:Detonate() end
	end

	function ENT:Think()
		if self:WaterLevel() > 0 then self:Detonate() end
		self:NextThink(CurTime() + 0.5)
		return true
	end

	function ENT:Detonate(data)
		if self.splatted then return end
		self.splatted = true
		local pos = self:LocalToWorld(self:OBBCenter())

		timer.Simple(0.01, function()
			if not IsValid(self) then return end
			-- bugbait-style goo burst, plus red juice
			local eff = EffectData()
			eff:SetOrigin(pos)
			eff:SetMagnitude(0.1)
			eff:SetScale(math.Rand(0.25, 0.65))
			eff:SetRadius(0.1)
			util.Effect("StriderBlood", eff)
			local red = EffectData()
			red:SetOrigin(pos)
			util.Effect("BloodImpact", red)
			if data then
				util.Decal("Blood", data.HitPos + data.HitNormal, data.HitPos - data.HitNormal)
			end
		end)

		if hg and hg.EmitAISound then hg.EmitAISound(pos, 256, 8, 128) end

		timer.Simple(0.02, function()
			if not IsValid(self) then return end
			sound.Play("weapons/mmod/bugbait/bugbait_impact" .. (math.random(2) == 1 and 1 or 3) .. ".wav", pos, 75, math.random(105, 120))
			sound.Play(splatSounds[math.random(#splatSounds)], pos, 75, math.random(95, 110))
		end)

		timer.Simple(0.06, function()
			if IsValid(self) then self:Remove() end
		end)
	end

	end

	scripted_ents.Register(ENT, "ent_hg_tomato")
end
