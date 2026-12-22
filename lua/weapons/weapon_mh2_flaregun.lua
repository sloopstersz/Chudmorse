if SERVER then AddCSLuaFile() end

SWEP.Base = "weapon_flintlock"
SWEP.PrintName = "Flare Gun"
SWEP.Instructions = "A single-shot flare pistol. Plays the flare gun executions."
SWEP.Category = "Manhunt 2"
SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.MH2Z_Kind = "gun"
SWEP.MH2Z_Model = "models/miaushow/manhunt_zc_weapons/mh_w_flaregun.mdl"

SWEP.WorldPos = Vector(4.01, -0.52, -1.92)
SWEP.WorldAng = Angle(-90, 94.2, 0)

SWEP.IconOverride = "entities/weapon_mh2_flaregun.png"
SWEP.WepSelectIcon2box = false

if CLIENT then
	SWEP.WepSelectIcon2 = Material("mh2z/hud/weapon_mh2_flaregun.png")
	SWEP.BounceWeaponIcon = false
end

if CLIENT then
	function SWEP:ModelCreated(model)
		if IsValid(model) then
			model:SetModel(self.MH2Z_Model)
		end
	end
end
