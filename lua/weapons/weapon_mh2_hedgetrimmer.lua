if SERVER then AddCSLuaFile() end

SWEP.Base = "weapon_hg_axe"
SWEP.PrintName = "Hedge Trimmer"
SWEP.Instructions = "Hedge shears. Plays the hedge trimmer executions.\n\nLMB to attack.\nRMB to block."
SWEP.Category = "Manhunt 2"
SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.MH2Z_Kind = "melee"
SWEP.WorldModelExchange = "models/miaushow/manhunt_zc_weapons/mh_w_hedgetrimmer.mdl"
SWEP.DontChangeDropped = true
SWEP.modelscale = 1
SWEP.modelscale2 = 1

SWEP.weaponPos = Vector(5.06, 1.92, -0.17)
SWEP.weaponAng = Angle(180, 177.9, -94.2)

SWEP.IconOverride = "entities/weapon_mh2_hedgetrimmer.png"

if CLIENT then
	SWEP.WepSelectIcon = Material("mh2z/hud/weapon_mh2_hedgetrimmer.png")
	SWEP.BounceWeaponIcon = false
end
