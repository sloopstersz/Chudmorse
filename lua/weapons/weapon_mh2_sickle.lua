if SERVER then AddCSLuaFile() end

SWEP.Base = "weapon_hatchet"
SWEP.PrintName = "Sickle"
SWEP.Instructions = "A sickle. Plays the sickle executions.\n\nLMB to attack.\nRMB to block."
SWEP.Category = "Manhunt 2"
SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.MH2Z_Kind = "melee"
SWEP.WorldModelExchange = "models/miaushow/manhunt_zc_weapons/mh_w_sickle.mdl"
SWEP.DontChangeDropped = true
SWEP.modelscale = 1
SWEP.modelscale2 = 1

SWEP.weaponPos = Vector(0, 0, -2.62)
SWEP.weaponAng = Angle(85.8, 169.5, 0)

SWEP.IconOverride = "entities/weapon_mh2_sickle.png"

if CLIENT then
	SWEP.WepSelectIcon = Material("mh2z/hud/weapon_mh2_sickle.png")
	SWEP.BounceWeaponIcon = false
end
