if SERVER then AddCSLuaFile() end

-- Vodka on the medical TPIK base, so the drinking animation is synced to other
-- players the same way as the medical items (painkillers, syringes, bandage).
-- Model: STALKER 2 vodka (chudmorse_content_pack). Its sequences are "idle" (a still
-- pose) and "use" (3.6s: unscrew the cap, drink, put it back down).
SWEP.Base           = "weapon_tpik_med_base"
SWEP.PrintName      = "Vodka"
SWEP.Instructions   = "Drink to clear current pain and depression. Causes intoxication; injuries can bring symptoms back."
SWEP.Category       = "ZCity Other"
SWEP.Spawnable      = true
SWEP.AdminOnly      = false

SWEP.HoldType       = "slam"
SWEP.ViewModel      = ""
SWEP.WorldModel     = "models/weapons/sweps/stalker2/vodka/w_item_vodka.mdl"
SWEP.WorldModelReal = "models/weapons/sweps/stalker2/vodka/v_item_vodka.mdl"
SWEP.WorldModelExchange = false

if CLIENT then
	SWEP.WepSelectIcon   = Material("entities/weapon_vodka_tpik.png", "smooth mips")
	SWEP.IconOverride    = "entities/weapon_vodka_tpik.png"
	SWEP.BounceWeaponIcon = false
end

SWEP.AutoSwitchTo   = false
SWEP.AutoSwitchFrom = false
SWEP.Slot           = 3
SWEP.SlotPos        = 1
SWEP.WorkWithFake   = true

SWEP.Primary.ClipSize = -1
SWEP.Primary.DefaultClip = -1
SWEP.Primary.Ammo = "none"
SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Ammo = "none"

SWEP.modeNames = {
	[1] = "vodka"
}
SWEP.modeValuesdef = {
	[1] = 1,
}
SWEP.showstats = false

SWEP.setlh = true
SWEP.setrh = true

SWEP.HoldPos = Vector(1, 0, 5)
SWEP.HoldAng = Angle(0, 0, 0)

-- The use sequence's own length. Played at its own speed.
SWEP.DrinkTime = 109 / 30
-- The drink takes effect this many seconds before the animation ends (85% through,
-- like the original STALKER 2 item: after the swig, while the bottle comes down).
SWEP.CallbackTimeAdjust = SWEP.DrinkTime * 0.15

SWEP.AnimList = {
	-- The model has no draw sequence, so deploy is the still idle pose.
	["deploy"] = { "idle", 0.3, false },
	["use"] = { "use", SWEP.DrinkTime, false, false, function(self)
		if CLIENT then return end
		if not self:Heal(self:GetOwner()) then
			self.drinking = false
			self:PlayAnim("idle")
		end
	end },
	["idle"] = { "idle", 1, true },
}

-- Sound events from the model, as {cycle of the use sequence, sound list, volume}.
-- (The model's own events don't fire on a TPIK model, so they're played from here.)
local liquid = {}
for i = 1, 8 do liquid[i] = "weapons/stalker2/drink/sfx_vodka_liquid_0" .. i .. ".mp3" end
local screw = {}
for i = 1, 6 do screw[i] = "weapons/stalker2/vodka/sfx_vodka_screw_0" .. i .. ".mp3" end
local capOn = {
	"weapons/stalker2/vodka/sfx_vodka_capon_01.mp3",
	"weapons/stalker2/vodka/sfx_vodka_capon_02.mp3",
	"weapons/stalker2/vodka/sfx_vodka_capon_03.mp3",
}
local capOff = {
	"weapons/stalker2/vodka/sfx_vodka_cap_01.mp3",
	"weapons/stalker2/vodka/sfx_vodka_cap_02.mp3",
	"weapons/stalker2/vodka/sfx_vodka_cap_03.mp3",
}
local cloth = {
	"weapons/stalker2/cloth/short/sfx_playerclothes_01.mp3",
	"weapons/stalker2/cloth/short/sfx_playerclothes_02.mp3",
	"weapons/stalker2/cloth/short/sfx_playerclothes_03.mp3",
	"weapons/stalker2/cloth/short/sfx_playerclothes_04.mp3",
}

SWEP.DrinkSounds = {
	{0.00, liquid, 0.5},
	{0.00, cloth, 0.4},
	{0.06, capOn, 0.5},
	{0.11, screw, 0.5},
	{0.31, screw, 0.5},
	{0.37, capOff, 0.5},
	{0.44, cloth, 0.4},
	{0.51, liquid, 0.5},
	{0.57, cloth, 0.4},
	{0.81, cloth, 0.4},
	{0.94, cloth, 0.4},
}

SWEP.DeploySnd = "snd_jack_hmcd_foodbounce.wav"
SWEP.FallSnd   = "snd_jack_hmcd_foodbounce.wav"

function SWEP:InitAdd()
	self.modeValues = {
		[1] = 1
	}
end

function SWEP:StopDrinking()
	self.drinking = false
	self.callback = nil
	self._drinkSoundIdx = nil
	hook.Remove("Think", "AnimCallback" .. self:EntIndex())
end

-- Putting the bottle away mid-drink cancels it (the drink no longer happens).
function SWEP:Holster()
	self:StopDrinking()
	return true
end

function SWEP:OnRemove()
	self:StopDrinking()
	local base = weapons.GetStored("weapon_tpik_med_base")
	if base and base.OnRemove then base.OnRemove(self) end
end

function SWEP:Think()
	local base = weapons.GetStored("weapon_tpik_med_base")
	if base and base.Think then base.Think(self) end
	if not SERVER then return end

	local owner = self:GetOwner()
	if not IsValid(owner) then return end
	local curTime = CurTime()

	-- Deploy has no animation of its own; settle into the looping idle afterwards.
	if not self.drinking and self.anim == "deploy" and self.animtime and self.animtime <= curTime then
		self:PlayAnim("idle")
		return
	end

	-- Drinking sounds, played by the server so everyone nearby hears them.
	if self.drinking and self.anim == "use" and self._drinkSoundIdx and self.animtime and self.animspeed then
		local cycle = 1 - math.Clamp((self.animtime - curTime) / math.max(self.animspeed, 0.001), 0, 1)
		local idx = self._drinkSoundIdx
		local list = self.DrinkSounds
		local sndEnt = IsValid(owner.FakeRagdoll) and owner.FakeRagdoll or owner
		while idx <= #list and cycle >= list[idx][1] do
			local data = list[idx]
			sndEnt:EmitSound(data[2][math.random(#data[2])], 60, math.random(95, 100), data[3] or 0.5, CHAN_STATIC)
			idx = idx + 1
		end
		self._drinkSoundIdx = idx
	end
end

if SERVER then
	function SWEP:PrimaryAttack()
		if self.drinking or self.Consumed then return end
		local owner = self:GetOwner()
		if not IsValid(owner) then return end

		self.drinking = true
		self._drinkSoundIdx = 1
		self:SetNextPrimaryFire(CurTime() + self.DrinkTime)
		self:PlayAnim("use", self.DrinkTime, false, nil, false)
	end

	function SWEP:Heal(ent, mode)
		local owner = self:GetOwner()
		if self.Consumed or not IsValid(owner) or not IsValid(ent) then return end
		if owner:IsPlayer() and not owner:Alive() then return end
		local org = ent.organism
		if not org or org.alive == false then return end
		if ent ~= owner and not org.otrub then return end
		self.Consumed = true
		self.drinking = false
		local entOwner = IsValid(owner.FakeRagdoll) and owner.FakeRagdoll or owner

		org.satiety = (org.satiety or 0) + 2
		org.disorientation = (org.disorientation or 0) + 20
		org.pain = 0
		org.avgpain = 0
		org.painadd = 0
		org.depression = 0
		org.depressionadd = 0
		org.depressionBlood = 0
		org.selfharmPendingUntil = nil
		org.selfharmNextEquip = nil
		local patient = IsValid(org.owner) and org.owner or ent
		if patient:IsPlayer() then
			patient:SetNWFloat("rem_selfharm_pending", 0)
			if patient.selfharming and hg and hg.organism and hg.organism.EndSelfHarm then
				hg.organism.EndSelfHarm(patient)
			end
		end

		entOwner:EmitSound("snd_jack_hmcd_drink" .. math.random(3) .. ".wav", 60, math.random(95, 105))

		if apply_drgs_eff then
			apply_drgs_eff(ent, "effect17", 10)
			apply_drgs_eff(ent, "effect37", 10)
		end

		owner:SelectWeapon("weapon_hands_sh")
		self:Remove()

		return true
	end
end
