AddCSLuaFile()
SWEP.Base = "weapon_ballin"
SWEP.Category = "Ballin'"
SWEP.PrintName = "Admin Ballin'"
SWEP.Spawnable = true
SWEP.AdminOnly = true

SWEP.chargeStart = 2.2
SWEP.chargeSpeed = 0.01
SWEP.maxChargePrimary = 15
SWEP.maxChargeSecondary = 25
SWEP.Primary.FireDelay = 0.05

if CLIENT then
	SWEP.WepSelectIcon = Material("vgui/entities/weapon_ballinadmin")
	SWEP.IconOverride = "vgui/entities/weapon_ballinadmin"
end
