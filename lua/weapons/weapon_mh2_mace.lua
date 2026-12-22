if SERVER then AddCSLuaFile() end

SWEP.Base = "weapon_leadpipe"
SWEP.PrintName = "Mace"
SWEP.Instructions = "A spiked club. Plays the mace executions.\n\nLMB to attack.\nRMB to block."
SWEP.Category = "Manhunt 2"
SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.MH2Z_Kind = "melee"
SWEP.WorldModelExchange = "models/miaushow/manhunt_zc_weapons/mh_w_mace.mdl"
SWEP.DontChangeDropped = true
SWEP.modelscale = 1
SWEP.modelscale2 = 1

SWEP.weaponPos = Vector(-0.87, -1.22, -5.41)
SWEP.weaponAng = Angle(69.1, -90, 0)

SWEP.IconOverride = "entities/weapon_mh2_mace.png"

if CLIENT then
	SWEP.WepSelectIcon = Material("mh2z/hud/weapon_mh2_mace.png")
	SWEP.BounceWeaponIcon = false
end
