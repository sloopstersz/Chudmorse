AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "Ballin' Pickupable"
ENT.Spawnable = true
ENT.Category = "Other"

ENT.CanTouch = 0
ENT.Dunk = false
ENT.PickedUp = false
ENT.FirstOver = false

function ENT:Draw() self:DrawModel() end

function ENT:Initialize()
	self:SetModel("models/basketball.mdl")
	if CLIENT then return end
	self:PhysicsInit(SOLID_VPHYSICS)
	self:SetMoveType(MOVETYPE_VPHYSICS)
	self:SetSolid(SOLID_VPHYSICS)
	self:SetUseType(SIMPLE_USE)
	self.BouncePlayed = false
	self.CanTouch = CurTime() + 1
	local phys = self:GetPhysicsObject()
	if IsValid(phys) then phys:Wake() end
end

function ENT:PhysicsCollide(data)
	if self.BouncePlayed then return end
	if self.Dunk and not self.FirstOver then
		self:EmitSound("ballindunk")
	else
		self:EmitSound("ballinbounce")
	end
	self.FirstOver = true
	self.BouncePlayed = true
	timer.Simple(0.2, function()
		if IsValid(self) then self.BouncePlayed = false end
	end)
end

local function GiveBall(self, ply)
	if self.PickedUp then return end
	if not IsValid(ply) or not ply:IsPlayer() then return end
	if ply:HasWeapon("weapon_ballin_pickup") or ply:HasWeapon("weapon_ballin") then return end
	self.PickedUp = true
	ply:Give("weapon_ballin_pickup")
	ply:SelectWeapon("weapon_ballin_pickup")
	self:Remove()
end

function ENT:Touch(ent)
	if CurTime() > self.CanTouch then GiveBall(self, ent) end
end

function ENT:Use(act)
	GiveBall(self, act)
end
