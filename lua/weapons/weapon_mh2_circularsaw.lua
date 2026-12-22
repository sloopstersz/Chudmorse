if SERVER then AddCSLuaFile() end

SWEP.Base = "weapon_hatchet"
SWEP.PrintName = "Circular Saw"
SWEP.Instructions = "A hand-held circular saw. Plays the circular saw executions.\n\nLMB to attack.\nRMB to block."
SWEP.Category = "Manhunt 2"
SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.MH2Z_Kind = "melee"
SWEP.WorldModelExchange = "models/miaushow/manhunt_zc_weapons/mh_w_circularsaw.mdl"
SWEP.DontChangeDropped = true
SWEP.modelscale = 1
SWEP.modelscale2 = 1

SWEP.weaponPos = Vector(0.69, -1.9, -4.97)
SWEP.weaponAng = Angle(47.2, -76.8, -73.6)

SWEP.IconOverride = "entities/weapon_mh2_circularsaw.png"

if CLIENT then
	SWEP.WepSelectIcon = Material("mh2z/hud/weapon_mh2_circularsaw.png")
	SWEP.BounceWeaponIcon = false
end
