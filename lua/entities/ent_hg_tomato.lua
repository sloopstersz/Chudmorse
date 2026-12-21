-- Thrown tomato: splats on impact like the bugbait, but red.
AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "Tomato"
ENT.Category = "ZCity Other"
ENT.Spawnable = true
ENT.AdminOnly = false
ENT.IconOverride = "vgui/entities/weapon_tomato"

if CLIENT then
	function ENT:Draw() self:DrawModel() end
	return
end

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
