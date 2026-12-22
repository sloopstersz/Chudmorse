if SERVER then AddCSLuaFile() end
-- Pluviska on the TPIK food base: the sausage-biting animation with the spine swapped in, still red and throbbing.
-- Item data: "pluviska" in lua/autorun/sh_chud_food.lua.
SWEP.Base = "weapon_chud_food_base"
SWEP.PrintName = "Pluviska"
SWEP.Instructions = "PluvTown's Finest. A true delicacy. Hold left click to eat."
SWEP.Category = "ZCity Other"
SWEP.Spawnable = true

SWEP.ForceFoodItem = "pluviska"
SWEP.FoodPool = "special"
SWEP.FoodSatiety = 25
SWEP.WorldModel = "models/gibs/hgibs_spine.mdl"

if CLIENT then
	SWEP.WepSelectIcon = Material("pluv/pluv.png")
	SWEP.IconOverride = "pluv/pluv.png"
	SWEP.BounceWeaponIcon = true
end
