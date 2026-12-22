if SERVER then AddCSLuaFile() end

SWEP.Base = "weapon_hg_machete"
SWEP.PrintName = "Katana"
SWEP.Instructions = "A katana. Plays the katana executions.\n\nLMB to attack.\nRMB to block."
SWEP.Category = "Manhunt 2"
SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.MH2Z_Kind = "melee"
SWEP.WorldModelExchange = "models/miaushow/manhunt_zc_weapons/mh_w_katana.mdl"
SWEP.DontChangeDropped = true
SWEP.modelscale = 1
SWEP.modelscale2 = 1

SWEP.weaponPos = Vector(1.57, 1.92, -0.17)
SWEP.weaponAng = Angle(-6.3, 180, -2.1)

SWEP.IconOverride = "entities/weapon_mh2_katana.png"

if CLIENT then
	SWEP.WepSelectIcon = Material("mh2z/hud/weapon_mh2_katana.png")
	SWEP.BounceWeaponIcon = false
end
