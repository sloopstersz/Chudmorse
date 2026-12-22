if SERVER then AddCSLuaFile() end

SWEP.Base = "weapon_hg_tonfa"
SWEP.PrintName = "Pliers"
SWEP.Instructions = "A pair of pliers. Plays the pliers executions.\n\nLMB to attack.\nRMB to block."
SWEP.Category = "Manhunt 2"
SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.MH2Z_Kind = "melee"
SWEP.WorldModelExchange = "models/miaushow/manhunt_zc_weapons/mh_w_pliers.mdl"
SWEP.DontChangeDropped = true
SWEP.modelscale = 1
SWEP.modelscale2 = 1

SWEP.weaponPos = Vector(-0.88, 0.85, -3.02)
SWEP.weaponAng = Angle(77.4, -90, 0)
SWEP.DamagePrimary = 15
SWEP.DamageSecondary = 10

SWEP.IconOverride = "entities/weapon_mh2_pliers.png"

if CLIENT then
	SWEP.WepSelectIcon = Material("mh2z/hud/weapon_mh2_pliers.png")
	SWEP.BounceWeaponIcon = false
end
