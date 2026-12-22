if SERVER then AddCSLuaFile() end
-- A random small food/drink item (list: ChudFood.Pools.small in lua/autorun/sh_chud_food.lua).
-- Everything else is in weapon_chud_food_base.
SWEP.Base = "weapon_chud_food_base"
SWEP.PrintName = "Small Consumable"
SWEP.Instructions = "A snack is always useful, regardless of the situation. Hold left click to eat or drink; let go to stop and keep the rest for later."
SWEP.Category = "ZCity Other"
SWEP.Spawnable = true

SWEP.FoodPool = "small"
-- satiety for the whole item, split over its bites (as before: 12)
SWEP.FoodSatiety = 12

-- defined here (not only in the base) so sh_roundsummary's consumable tracker can wrap it
function SWEP:Heal(ent)
	if SERVER then return self:FoodHeal(ent) end
end
