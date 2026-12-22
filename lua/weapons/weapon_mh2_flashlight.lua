if SERVER then AddCSLuaFile() end

SWEP.Base = "weapon_hg_tonfa"
SWEP.PrintName = "Flashlight"
SWEP.Instructions = "A heavy flashlight. Plays the flashlight executions.\n\nLMB to attack.\nRMB to block."
SWEP.Category = "Manhunt 2"
SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.MH2Z_Kind = "melee"
SWEP.WorldModelExchange = "models/miaushow/manhunt_zc_weapons/mh_w_flashlight.mdl"
SWEP.DontChangeDropped = true
SWEP.modelscale = 1
SWEP.modelscale2 = 1

SWEP.weaponPos = Vector(-0.33, 0.23, -2.24)
SWEP.weaponAng = Angle(101, -116.6, 0)
SWEP.DamagePrimary = 14
SWEP.DamageSecondary = 8

SWEP.IconOverride = "entities/weapon_mh2_flashlight.png"

if CLIENT then
	SWEP.WepSelectIcon = Material("mh2z/hud/weapon_mh2_flashlight.png")
	SWEP.BounceWeaponIcon = false
end
