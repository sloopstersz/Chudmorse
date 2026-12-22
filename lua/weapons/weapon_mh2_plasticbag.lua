if SERVER then AddCSLuaFile() end

SWEP.Base = "weapon_hg_tonfa"
SWEP.PrintName = "Plastic Bag"
SWEP.Instructions = "A plastic bag. Plays the plastic bag executions.\n\nLMB to attack.\nRMB to block."
SWEP.Category = "Manhunt 2"
SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.MH2Z_Kind = "melee"
SWEP.WorldModelExchange = "models/miaushow/manhunt_zc_weapons/mh_w_bag.mdl"
SWEP.DontChangeDropped = true
SWEP.modelscale = 1
SWEP.modelscale2 = 1

SWEP.weaponPos = Vector(1.57, 2.62, -1.92)
SWEP.weaponAng = Angle(-6.3, -10.5, 31.4)
SWEP.DamagePrimary = 1
SWEP.DamageSecondary = 1

SWEP.IconOverride = "entities/weapon_mh2_plasticbag.png"

if CLIENT then
	SWEP.WepSelectIcon = Material("mh2z/hud/weapon_mh2_plasticbag.png")
	SWEP.BounceWeaponIcon = false
end
