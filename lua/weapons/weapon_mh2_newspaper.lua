if SERVER then AddCSLuaFile() end

SWEP.Base = "weapon_hg_tonfa"
SWEP.PrintName = "Newspaper"
SWEP.Instructions = "A rolled up newspaper. Plays the newspaper executions.\n\nLMB to attack.\nRMB to block."
SWEP.Category = "Manhunt 2"
SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.MH2Z_Kind = "melee"
SWEP.WorldModelExchange = "models/miaushow/manhunt_zc_weapons/mh_w_newspaper.mdl"
SWEP.DontChangeDropped = true
SWEP.modelscale = 1
SWEP.modelscale2 = 1

SWEP.weaponPos = Vector(0, 0, -1.92)
SWEP.weaponAng = Angle(106.7, -90, 0)
SWEP.DamagePrimary = 4
SWEP.DamageSecondary = 3

SWEP.IconOverride = "entities/weapon_mh2_newspaper.png"

if CLIENT then
	SWEP.WepSelectIcon = Material("mh2z/hud/weapon_mh2_newspaper.png")
	SWEP.BounceWeaponIcon = false
end
