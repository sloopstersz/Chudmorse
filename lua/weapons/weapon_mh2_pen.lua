if SERVER then AddCSLuaFile() end

SWEP.Base = "weapon_pocketknife"
SWEP.PrintName = "Pen"
SWEP.Instructions = "A ballpoint pen, handled like a pocket knife. Plays the pen executions.\n\nLMB to attack.\nR + LMB to change attack mode.\nRMB to block."
SWEP.Category = "Manhunt 2"
SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.MH2Z_Kind = "melee"
SWEP.WorldModelExchange = "models/miaushow/manhunt_zc_weapons/mh_w_pen.mdl"
SWEP.DontChangeDropped = true
SWEP.modelscale = 1
SWEP.modelscale2 = 1

SWEP.weaponPos = Vector(-0.2, 0.08, 0.44)
SWEP.weaponAng = Angle(-10.5, 90, -14.7)
SWEP.basebone = 39
SWEP.MH2Z_HoldRev = 2

SWEP.IconOverride = "entities/weapon_mh2_pen.png"

if CLIENT then
	SWEP.WepSelectIcon = Material("mh2z/hud/weapon_mh2_pen.png")
	SWEP.BounceWeaponIcon = false
end
