-- A puddle of glue: the splats of the snowball, many of them. Who is slowed down is worked out in lua/autorun/sh_chud_neighbor.lua
AddCSLuaFile()
ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "Glue"
ENT.Spawnable = false

if SERVER then
    function ENT:Initialize()
        self:SetModel("models/props_junk/popcan01a.mdl") -- never drawn, an entity just needs one
        self:SetMoveType(MOVETYPE_NONE)
        self:SetSolid(SOLID_NONE)
        self:DrawShadow(false)
    end
    return
end

local RINGS = {{0, 1}, {0.4, 6}, {0.8, 12}} -- how far out, how many

function ENT:Initialize()
    timer.Simple(0, function()
        if not IsValid(self) then return end
        local pos, ang = self:GetPos(), self:GetAngles()
        local up, forward, right = ang:Up(), ang:Forward(), ang:Right()
        for _, ring in ipairs(RINGS) do
            local radius = ring[1] * ChudNeighbor.GlueRadius
            for i = 1, ring[2] do
                local a = i / ring[2] * math.pi * 2
                local spot = pos + forward * math.cos(a) * radius + right * math.sin(a) * radius
                util.Decal("Splash.Large", spot + up * 6, spot - up * 12)
            end
        end
    end)
end

function ENT:Draw() end
