if SERVER then AddCSLuaFile() end

SWEP.Base = "weapon_hg_machete"
SWEP.PrintName = "Hacksaw"
SWEP.Instructions = "A hacksaw. Plays the hacksaw executions.\n\nLMB to attack.\nRMB to block."
SWEP.Category = "Manhunt 2"
SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.MH2Z_Kind = "melee"
SWEP.WorldModelExchange = "models/miaushow/manhunt_zc_weapons/mh_w_hacksaw.mdl"
SWEP.DontChangeDropped = true
SWEP.modelscale = 1
SWEP.modelscale2 = 1

SWEP.weaponPos = Vector(0, 0, 0)
SWEP.weaponAng = Angle(-94.2, 94.2, 180)
SWEP.DamagePrimary = 22
SWEP.DamageSecondary = 14

SWEP.IconOverride = "entities/weapon_mh2_hacksaw.png"

if CLIENT then
	SWEP.WepSelectIcon = Material("mh2z/hud/weapon_mh2_hacksaw.png")
	SWEP.BounceWeaponIcon = false
end
