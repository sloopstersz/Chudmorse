-- Bear trap of the Neighbor (lua/autorun/sh_chud_neighbor.lua). The model comes with Garry's Mod.
AddCSLuaFile()
ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "Bear Trap"
ENT.Spawnable = false

local MODEL = "models/maxofs2d/hover_plate.mdl"
local SCALE = 2
local ARM_TIME = 1.5
local RANGE = 30
local MAX_HOLD = 60 -- nobody sits in it for the whole round

function ENT:SetupDataTables()
    self:NetworkVar("Bool", 0, "Sprung")
end

if CLIENT then
    function ENT:Draw() self:DrawModel() end
    return
end

function ENT:Initialize()
    self:SetModel(MODEL)
    self:SetModelScale(SCALE)
    self:PhysicsInit(SOLID_VPHYSICS)
    self:SetMoveType(MOVETYPE_VPHYSICS)
    self:SetSolid(SOLID_VPHYSICS)
    self:SetCollisionGroup(COLLISION_GROUP_WORLD)
    self:SetUseType(SIMPLE_USE)
    -- Where it was put down. Everything is measured from here: how high the model sits must not matter.
    self.Floor = self:GetPos()
    local phys = self:GetPhysicsObject()
    if IsValid(phys) then
        local mins = phys:GetAABB()
        local lift = mins and math.Clamp(-mins.z * SCALE, 0, 5) or 0
        self:SetPos(self.Floor + self:GetUp() * lift)
        phys:EnableMotion(false)
    end
    self.ArmedAt = CurTime() + ARM_TIME
    self:EmitSound("physics/metal/metal_box_impact_soft" .. math.random(1, 3) .. ".wav", 55)
end

local function CanStepIn(ply)
    return ply:IsPlayer() and ply:Alive() and not ChudNeighbor.IsNeighbor(ply) and not ply:InVehicle() and not IsValid(ply.FakeRagdoll)
        and not IsValid(ply.ChudTrap) and (ply.ChudTrapSafe or 0) < CurTime() and ply:GetMoveType() == MOVETYPE_WALK
end

function ENT:Think()
    self:NextThink(CurTime() + 0.05)
    local victim = self.Victim
    if self:GetSprung() then
        if not IsValid(victim) or victim.ChudTrap ~= self then self:Remove() return true end
        local body = IsValid(victim.FakeRagdoll) and victim.FakeRagdoll or victim
        -- Teleported, dragged off by an admin, or held long enough.
        if CurTime() - self.SprungAt > MAX_HOLD or body:GetPos():DistToSqr(self.Floor) > 150 * 150 then ChudNeighbor.Free(victim) end
        return true
    end
    if CurTime() < self.ArmedAt then return true end

    local pos = self.Floor
    for _, ply in player.Iterator() do
        if CanStepIn(ply) then
            local d = ply:GetPos() - pos
            if math.abs(d.z) < 24 and d.x * d.x + d.y * d.y < RANGE * RANGE and ChudNeighbor.Catch(ply, self) then
                self.Victim = ply
                self.SprungAt = CurTime()
                self:SetSprung(true)
                self:SetColor(Color(200, 60, 60))
                self:PullIn(ply)
                self:EmitSound("physics/metal/sawblade_stick" .. math.random(1, 3) .. ".wav", 85, 90)
                self:EmitSound("physics/body/body_medium_break" .. math.random(2, 4) .. ".wav", 75)
                break
            end
        end
    end
    return true
end

-- A running player is past it by the time it shuts. Put their foot where the trap is.
function ENT:PullIn(ply)
    local spot = self.Floor + Vector(0, 0, 2)
    local mins, maxs = ply:GetHull()
    local tr = util.TraceHull({start = spot, endpos = spot, mins = mins, maxs = maxs, mask = MASK_PLAYERSOLID, filter = {ply, self}})
    if not tr.Hit and not tr.StartSolid then ply:SetPos(spot) end
    ply:SetLocalVelocity(vector_origin)
end

-- Somebody else can open it.
function ENT:Use(ply)
    if self:GetSprung() and IsValid(self.Victim) and ply ~= self.Victim then ChudNeighbor.Free(self.Victim) end
end

function ENT:OnRemove()
    local victim = self.Victim
    if IsValid(victim) and victim.ChudTrap == self then
        victim.ChudTrap = nil
        victim:SetNW2Bool("ChudTrapped", false)
    end
end
