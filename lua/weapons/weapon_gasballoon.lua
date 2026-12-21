-- Gas Balloons: water balloons filled with fuel at a gas can or propane tank (hold R on one while
-- holding water balloons). They splash burning fuel and set people and things on fire. No explosion.
AddCSLuaFile()
SWEP.Base = "weapon_waterballoon"

SWEP.PrintName = "Gas Balloons"
SWEP.Instructions = "Water balloons full of fuel. They splash on impact and set everything they hit on fire.\n\nHold LMB and release to throw.\nHold RMB and release to lob it underhand.\nFill water balloons at a gas can or propane tank to get more."
SWEP.Category = "Weapons - Other"
SWEP.Spawnable = true
SWEP.AdminOnly = true

SWEP.ENT = "ent_hg_gasballoon"
SWEP.StartBalloons = 5
SWEP.MaxBalloons = 20     -- same as water balloons, so a full water bag fills a full gas bag
SWEP.ColourChange = false
SWEP.FixedColour = Vector(1, 0.6, 0.1)
SWEP.CanGasFill = false

if CLIENT then
	SWEP.WepSelectIcon = Material("vgui/entities/weapon_waterballoon")
	SWEP.IconOverride = "vgui/entities/weapon_waterballoon"
end
