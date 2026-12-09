-- A thrown bottle of glue (weapon_chud_gluebottle). Breaks on the first thing it hits.
AddCSLuaFile()
ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "Glue Bottle"
ENT.Spawnable = false

if CLIENT then
    function ENT:Draw() self:DrawModel() end
    return
end

function ENT:Initialize()
    self:SetModel("models/props_lab/jar01b.mdl")
    self:PhysicsInit(SOLID_VPHYSICS)
    self:SetMoveType(MOVETYPE_VPHYSICS)
    self:SetSolid(SOLID_VPHYSICS)
    local phys = self:GetPhysicsObject()
    if IsValid(phys) then
        phys:SetMass(3)
        phys:Wake()
    end
    SafeRemoveEntityDelayed(self, 30)
end

function ENT:Break(pos)
    if self.Broken then return end
    self.Broken = true
    -- Not from inside the physics callback.
    timer.Simple(0, function()
        if not IsValid(self) then return end
        sound.Play("physics/glass/glass_bottle_break" .. math.random(1, 2) .. ".wav", pos, 80, math.random(95, 105))
        sound.Play("physics/flesh/flesh_squishy_impact_hard" .. math.random(1, 4) .. ".wav", pos, 80, 70)
        sound.Play("weapons/snowball/snowball_impact0" .. math.random(1, 2) .. ".wav", pos, 80, 80)
        for i = 1, 5 do -- the puff of the snowball, bigger
            local fx = EffectData()
            fx:SetOrigin(pos + Vector(math.Rand(-14, 14), math.Rand(-14, 14), 0))
            fx:SetScale(1.5)
            util.Effect("eff_jack_hmcd_poof", fx, true, true)
        end
        ChudNeighbor.Splash(pos, self.owner)
        self:Remove()
    end)
end

function ENT:PhysicsCollide(data)
    if data.Speed > 50 then self:Break(data.HitPos - data.HitNormal * 4) end
end

function ENT:OnTakeDamage() self:Break(self:GetPos()) end
