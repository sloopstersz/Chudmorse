if SERVER then AddCSLuaFile() end
-- The Neighbor's glue bottles. Held and thrown like the Combine grenade, with a jar in the hand.
SWEP.Base = "weapon_hg_hl2nade_tpik"
SWEP.PrintName = "Glue Bottle"
SWEP.Instructions = "A glass bottle full of glue. Breaks where it lands and leaves a puddle that slows down everyone who walks through it.\n\nLMB - Throw\nRMB - Throw low"
SWEP.Category = "ZCity Other"
SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.ENT = "ent_chud_gluebottle"

if CLIENT then
    SWEP.WepSelectIcon = Material("vgui/wep_jack_hmcd_molotov")
    SWEP.IconOverride = "vgui/wep_jack_hmcd_molotov.png"
end

-- The grenade itself is not drawn, the jar takes the place of its body (bone 39).
SWEP.WorldModel = "models/props_lab/jar01b.mdl"
SWEP.WorldModelExchange = "models/props_lab/jar01b.mdl"
SWEP.basebone = 39
-- Where the jar sits in the hand.
SWEP.weaponPos = Vector(0, 0, 0)
SWEP.weaponAng = Angle(0, 0, 0)
SWEP.modelscale = 0.8

SWEP.throwsound = "weapons/slam/throw.wav"
SWEP.AnimsEvents = {["draw"] = false} -- no pin to pull. false, because anything left out is filled in from the grenade
SWEP.spoon = false
SWEP.timeToBoom = 100000 -- no fuse, it can be held as long as you like

function SWEP:AddStep() end -- no ticking
function SWEP:Reload() end -- no pin to put back, switch weapons to not throw it

function SWEP:InitAdd()
    self.count = 3
    self:PlayAnim("deploy")
end

if SERVER then
    -- A grenade falls out of the hand when it is put away ready to throw, and takes the spare ones with it.
    local function PutBack(self)
        self.ReadyToThrow, self.InThrowing, self.IsLowThrow, self.SpoonTime, self.Spoon = false, false, false, false, true
        self:SetShowSpoon(true)
        self:SetShowGrenade(true)
        self:SetShowPin(true)
    end
    function SWEP:Holster()
        PutBack(self)
        return true
    end
    function SWEP:OnDrop() PutBack(self) end
end
