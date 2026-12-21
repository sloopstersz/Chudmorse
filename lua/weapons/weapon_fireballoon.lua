-- Fire Balloons: the water balloon's evil twin. Black balloons that explode and set things on fire.
AddCSLuaFile()
SWEP.Base = "weapon_waterballoon"

SWEP.PrintName = "Fire Balloons"
SWEP.Instructions = "A bag of fire balloons. They explode on impact and set everything nearby on fire.\n\nHold LMB and release to throw.\nHold RMB and release to lob it underhand."
SWEP.Category = "Weapons - Other"
SWEP.Spawnable = true
SWEP.AdminOnly = true

SWEP.ENT = "ent_hg_fireballoon"
SWEP.StartBalloons = 5
SWEP.MaxBalloons = 10
SWEP.CanGasFill = false
SWEP.ColourChange = false
SWEP.FixedColour = Vector(0.05, 0.05, 0.05)

if CLIENT then
	SWEP.WepSelectIcon = Material("vgui/entities/weapon_waterballoon")
	SWEP.IconOverride = "vgui/entities/weapon_waterballoon"
end
