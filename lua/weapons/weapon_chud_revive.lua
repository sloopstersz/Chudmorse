if SERVER then AddCSLuaFile() end
-- Revive syringe: gets a downed player (unconscious, heart stopped or dying) back on their feet.
-- Works on anyone who's down but you, in every mode (Homicide has no teams); only the wording says
-- "teammate" in CO-OP.
-- Same EFT injector, NMRIH draw/idle and hold-to-inject as the adrenaline (ported from LAMENT's weapon_adrenaline),
-- on Chudmorse's medical tpik base. CO-OP medics spawn with it, 1 use (sh_rebel.lua).
-- Only works on someone else (RMB). Brings them all the way back: wounds, bleeding, broken bones, blood and organs are all healed.
SWEP.Base = "weapon_tpik_med_base"
SWEP.PrintName = "Revive Syringe"
SWEP.Instructions = "A heavy dose of stimulants for someone who is down or dead: knocked down, unconscious, in cardiac arrest, dying, or already a corpse. Brings them all the way back: wakes them (or brings the dead back in their own body, with what they carried), restarts the heart and heals every wound, broken bone and lost blood.\n\nHold RMB on them to inject. Let go early to stop. Doesn't work on yourself."

-- "a downed teammate" in CO-OP, "someone who's down" in every other mode
local function DownedWord()
	local round = CurrentRound and CurrentRound()
	if istable(round) and round.name == "coop" then return "a downed or dead teammate" end
	return "someone who's down or dead"
end
SWEP.Category = "ZCity Medicine"
SWEP.Spawnable = true
SWEP.AdminOnly = false

-- model/anims from weapon_eft_injectorpropital (Propital) (eftshit addon), skin 9
SWEP.WorldModel = "models/weapons/sweps/eft/injector/w_meds_injector.mdl"
-- deploy/idle: NMRIH gene therapy draw/idle (defchudimages), with the EFT injector held in the right fist
-- where the gene therapy injector would be (see InjectorFistPos and SWEP:DrawWorldModel2)
-- use: EFT injector injection anim (see SWEP:PlayAnim below)
SWEP.WorldModelReal = "models/weapons/nmrih/items/genetherapy/v_item_genetherapy.mdl"
SWEP.WorldModelExchange = "models/weapons/sweps/eft/injector/w_meds_injector.mdl"
SWEP.InjectorUseModel = "models/weapons/sweps/eft/injector/v_meds_injector.mdl"
SWEP.InjectorIdleModel = "models/weapons/nmrih/items/genetherapy/v_item_genetherapy.mdl"
SWEP.InjectorPropModel = "models/weapons/sweps/eft/injector/w_meds_injector.mdl"
-- the injector in the right fist, relative to ValveBiped.Bip01_R_Hand: lined up on the gene therapy injector
-- in the NMRIH idle, button end out of the thumb side (toward you), needle out of the little-finger side.
SWEP.InjectorFistPos = Vector(3.404, -1.323, 0.028) -- middle of the fist, on the injector's centre line
SWEP.InjectorGripAng = Angle(0.01, 2.45, -176.42)
SWEP.InjectorFistAt = 0.5 -- where the fist holds it, 0 = needle tip .. 1 = button end; lower = more of the button end sticks out
SWEP.InjectorScale = 0.9 -- 1 = the world model's own size, 1/1.3 = the size in EFT's first-person anims
-- the prop runs along its local Z, needle tip at 0.21 to button end at 8.17; size changes keep the fist in place
SWEP.InjectorHoldPos = SWEP.InjectorFistPos - SWEP.InjectorGripAng:Up() * ((0.21 + 7.96 * SWEP.InjectorFistAt) * SWEP.InjectorScale)
SWEP.weaponPos = SWEP.InjectorHoldPos
SWEP.weaponAng = SWEP.InjectorGripAng
SWEP.AnimBlendTime = 0.15
SWEP.WMSkin = 9
SWEP.WMSkinV = 9

if CLIENT then
	SWEP.WepSelectIcon = Material("vgui/wep_jack_hmcd_adrenaline")
	SWEP.IconOverride = "vgui/wep_jack_hmcd_adrenaline.png"
	SWEP.BounceWeaponIcon = false
end

SWEP.Slot = 5
SWEP.SlotPos = 1
SWEP.WorkWithFake = true

SWEP.Primary.ClipSize = -1
SWEP.Primary.DefaultClip = -1
SWEP.Primary.Ammo = "none"

SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Ammo = "none"

SWEP.setlh = true
SWEP.setrh = true

SWEP.healingOther = false

function SWEP:SetupDataTables()
	self:NetworkVar("Bool", 0, "HealingOther")
	self:NetworkVar("Float", 0, "InjStart")
end

SWEP.HoldPos = Vector(2, -1.5, -2) -- EFT use rig
SWEP.HoldAng = Angle(0, 0, 0)
SWEP.InjectorIdleHoldPos = Vector(1.5, -1, -0.5) -- NMRIH draw/idle rig, same as the other NMRIH items

-- the NMRIH and EFT rigs sit differently in front of the camera
function SWEP:GetTPIKHoldPos(holdPos)
	if self.WorldModelReal == self.InjectorIdleModel then return self.InjectorIdleHoldPos end
	return holdPos
end

SWEP.offsetVec = Vector(0, 0, 0)
SWEP.offsetAng = Angle(0, 0, 0)

SWEP.lpos = Vector(0, 0, 0)
SWEP.lang = Angle(0, 0, 0)

SWEP.handPosOffset = Vector(0, 0, 0)
SWEP.handAngOffset = Angle(0, 0, 0)

SWEP.modeNames = {
	[1] = "revive"
}

-- v_meds_injector "use" is ~2.03s native and plays at normal speed, with the needle held in so the
-- whole injection takes UseSpeed seconds. The button has to be held until the animation ends:
-- letting go at any point before that cancels it and no dose is given (see Think).
SWEP.UseSpeed = 2.5
SWEP.CallbackTimeAdjust = 0

SWEP.AnimList = {
	["deploy"] = { "Draw", 20 / 30, false }, -- NMRIH gene therapy rig, native speed
	["use"] = { "use", 3, false }, -- EFT injector rig; dose handled in Think when the animation finishes
	["idle"] = { "Idle", 401 / 30, true } -- NMRIH gene therapy rig, native speed
}

-- MedsInjector.* event times before the needle goes in (native speed);
-- the put-away sound plays when the needle comes out (see Think)
SWEP.TimedSoundsSelf = {
	{"weapons/eft/injector/item_injector_00_draw.wav", 0.20},
	{"weapons/eft/injector/item_injector_01_kolpachok.wav", 0.87},
	{"weapons/eft/injector/item_injector_02_injection.wav", 1.68},
}

SWEP.TimedSoundsOther = SWEP.TimedSoundsSelf

SWEP.modeValuesdef = {
	[1] = 1,
}

SWEP.showstats = false
SWEP.FallSnd = ""

SWEP.HoldType = "slam"

-- play the Tarkov injection on someone else too (the med base hides it by default)
SWEP.ShowAnimHealingOthers = true

-- swap the animated model per anim: EFT injector rig for "use", syringe rig + injector prop otherwise
function SWEP:SetInjectorAnimModel(anim)
	if anim == "use" then
		self.WorldModelReal = self.InjectorUseModel
		self.WorldModelExchange = false
	else
		self.WorldModelReal = self.InjectorIdleModel
		self.WorldModelExchange = self.InjectorPropModel
	end
end

-- "use" timing. Cycle points come from the MedsInjector.* events in the sequence:
-- 0 -> 0.417 draw + cap off, 0.417 -> 0.667 needle in, 0.667 -> 1 put away
local INJ_NATIVE = 61 / 30
local INJ_START, INJ_END = 0.417, 0.667
local INJ_PRE = INJ_START * INJ_NATIVE
local INJ_NEEDLE = (INJ_END - INJ_START) * INJ_NATIVE
local INJ_POST = (1 - INJ_END) * INJ_NATIVE
local INJ_RATE = (INJ_END - INJ_START) / INJ_NEEDLE
local INJ_PUTAWAY_SND = "weapons/eft/injector/item_injector_03_putaway.wav"

-- returns the "use" cycle at time t, and whether the animation has finished
function SWEP:GetInjectorCycleAt(t)
	local start = self:GetInjStart()
	if start <= 0 then return 0, false end


	local elapsed = t - start
	-- draw + cap off, native speed
	if elapsed <= INJ_PRE then
		return INJ_START * math.max(elapsed, 0) / INJ_PRE, false
	end

	-- needle in, native speed
	local needleIn = start + INJ_PRE + INJ_NEEDLE
	if t <= needleIn then
		return INJ_START + (t - start - INJ_PRE) * INJ_RATE, false
	end

	-- needle stays in until it's time to put it away (UseSpeed seconds in total)
	local release = math.max(start + (self.UseSpeed or 2.5) - INJ_POST, needleIn)
	if t <= release then return INJ_END, false end

	-- put away, native speed
	local p = (t - release) / INJ_POST
	if p < 1 then return Lerp(p, INJ_END, 1), false end
	return 1, true
end

function SWEP:IsForwardInjecting()
	return self.anim == "use" and not self.reverseanim and self:GetInjStart() > 0
end

-- used by the tpik base when drawing (client)
function SWEP:CustomTiming()
	if not self:IsForwardInjecting() then return end
	return (self:GetInjectorCycleAt(CurTime()))
end

-- keeps the release-to-reverse starting from the cycle actually on screen
function SWEP:GetCurrentAnimCycle(curTime)
	curTime = curTime or CurTime()
	if self:IsForwardInjecting() then
		return (self:GetInjectorCycleAt(curTime))
	end
	return self.BaseClass.GetCurrentAnimCycle(self, curTime)
end

function SWEP:PlayAnim(anim, ...)
	-- injecting somebody else shows no animation: the hands stay on the idle rig (weapon_tpik_med_base)
	local hidden = hg.TPIKMedShouldHideAnim and hg.TPIKMedShouldHideAnim(self, anim)
	self:SetInjectorAnimModel(hidden and "idle" or anim)
	return self.BaseClass.PlayAnim(self, anim, ...)
end

if CLIENT then
	-- ValveBiped.Bip01_R_Hand index per rig model (the rig swaps between the syringe and the EFT injector)
	local handBones = {}
	local function RightHandBone(mdl)
		local idx = handBones[mdl]
		if idx == nil then
			local tmp = ClientsideModel(mdl)
			idx = IsValid(tmp) and tmp:LookupBone("ValveBiped.Bip01_R_Hand") or false
			if IsValid(tmp) then tmp:Remove() end
			handBones[mdl] = idx
		end
		return idx or nil
	end

	-- same check the tpik base makes: the animated rig while standing, the ragdoll's hand while faking
	local function UsesRig(owner)
		return hg.GetTPIKCharacter(owner) == owner or hg.KeyDown(owner, IN_USE) or owner:GetNetVar("lastFake", 0) > CurTime()
	end

	-- the base draws the prop at weaponPos/weaponAng from the rig's self.basebone: point that at the right
	-- hand and hold the injector in the fist at InjectorScale (normal size once it's dropped)
	function SWEP:DrawWorldModel2(prepareOnly)
		if self.WorldModelExchange then
			local owner = self:GetOwner()
			if IsValid(owner) then
				self.basebone = UsesRig(owner) and RightHandBone(self.WorldModelReal) or 0
				self.modelscale = self.InjectorScale
				self.weaponPos = self.InjectorHoldPos
				self.weaponAng = self.InjectorGripAng
			else
				self.basebone = 0
				self.modelscale = 1
			end
		end
		return self.BaseClass.DrawWorldModel2(self, prepareOnly)
	end

	-- no cap on the injector during the Tarkov animation
	local capBones = { "bone_item_syringe_cap" }
	function SWEP:GetHideMeshBones()
		if self.WorldModelReal == self.InjectorUseModel then return capBones end
	end

	function SWEP:DrawPostWorldModel()
		local prop = self.worldModel2
		if IsValid(prop) and prop:GetSkin() ~= (self.WMSkin or 0) then
			prop:SetSkin(self.WMSkin or 0)
		end
	end
end

local hg_healanims = ConVarExists("hg_healanims") and GetConVar("hg_healanims") or CreateConVar("hg_healanims", 0, FCVAR_REPLICATED + FCVAR_ARCHIVE, "Toggle heal/food animations", 0, 1)

function SWEP:CanPrimaryAttack()
	return true
end

function SWEP:InitAdd()
	self.modeValues = {
		[1] = self.modeValues and self.modeValues[1] or 1
	}
end

function SWEP:SetUses(n)
	self.modeValues = self.modeValues or {}
	self.modeValues[1] = n
	self:SetNWInt("ReviveUses", n)
end

function SWEP:NPCHeal() end -- not for NPCs



function SWEP:Deploy()
	if self.DeploySounds and #self.DeploySounds > 0 then
		self.DeploySnd = self.DeploySounds[math.random(#self.DeploySounds)]
	end
	local snd = self.DeploySnd
	self.DeploySnd = ""
	local base = weapons.GetStored(self.Base)
	if base and base.Deploy then
		local ret = base.Deploy(self)
		if SERVER and snd and snd ~= "" and not self._deploySndPlayed and self:GetOwner() and not self:GetOwner().noSound then
			self._deploySndPlayed = true
			self:GetOwner():EmitSound(snd, 65, math.random(95, 105))
		end
		return ret
	end
	return true
end

function SWEP:Holster()
	self._deploySndPlayed = false
	if SERVER then
		self:SetInjStart(0)
	end
	self:SetHealingOther(false)
	self.setlh = true
	self._animStarted = false
	self.reverseanim = false

	if self.healing then
		self.healing = false
		self.callback = nil
		hook.Remove("Think", "AnimCallback" .. self:EntIndex())
		self._wasInUse = false
	end
	return true
end

function SWEP:Think()
	if hg.SWEPEditor_Apply then hg.SWEPEditor_Apply(self) end

	local curTime = CurTime()
	local anim = self.anim

	local inUse = anim == "use" and self.animtime and self.animtime > curTime

	if not IsFirstTimePredicted() then return end

	if inUse ~= self._wasInUse then
		self._wasInUse = inUse
		if inUse then
			self._timedApplied = {}
			self._soundIdx = 1

			self.TimedSounds = self:GetHealingOther() and self.TimedSoundsOther or self.TimedSoundsSelf
			self._timedSndCache = nil

			if self.TimedSounds and #self.TimedSounds > 0 then
				local sorted = {}
				for i, data in ipairs(self.TimedSounds) do
					if data[1] ~= "" then
						sorted[#sorted + 1] = {data[1], data[2]}
					end
				end
				table.sort(sorted, function(a, b) return a[2] < b[2] end)
				self._timedSndCache = sorted
				self._timedSndCount = #sorted
			end
		end
	end

	if inUse and self.animtime and self.animspeed then
		local elapsed = self.animspeed - (self.animtime - curTime)

		if self._timedSndCache then
			local idx = self._soundIdx or 1
			local cache = self._timedSndCache
			local count = self._timedSndCount
			while idx <= count and elapsed >= cache[idx][2] do
				local data = cache[idx]
				idx = idx + 1
				if CLIENT then
					local owner = self:GetOwner()
					if IsValid(owner) then
						owner:EmitSound(data[1], 60, math.random(95, 105), 1, CHAN_STATIC)
					end
				end
			end
			self._soundIdx = idx
		end
	end

	local owner = self:GetOwner()
	if not IsValid(owner) then return end

	if not self.healing and anim == "deploy" and self.animtime and self.animtime <= curTime then
		if SERVER then
			self:PlayAnim("idle")
		end
	end

	if self.healing and not self._animStarted then
		local buttonHeld = owner:KeyDown(IN_ATTACK) or owner:KeyDown(IN_ATTACK2)
		if buttonHeld and self.modeValues[1] > 0 then
			self._animStarted = true
			if SERVER then
				self:SetInjStart(curTime)
				self:PlayAnim("use", self.UseSpeed, false, nil, false)
			end
		elseif not buttonHeld then
			self.healing = false
			self:SetHealingOther(false)
			self.setlh = true
		end
	end

	local injStart = self:GetInjStart()
	local buttonDown = owner:KeyDown(IN_ATTACK) or owner:KeyDown(IN_ATTACK2)
	local needleIn = self.healing and self._animStarted and injStart > 0 and (curTime - injStart) > INJ_PRE

	-- put-away sound when the needle comes out
	if CLIENT and self:IsForwardInjecting() and self._putawaySndFor ~= injStart then
		local cycle = self:GetInjectorCycleAt(curTime)
		if cycle > INJ_END + 0.001 then
			self._putawaySndFor = injStart
			owner:EmitSound(INJ_PUTAWAY_SND, 60, math.random(95, 105), 1, CHAN_STATIC)
		end
	end

	-- dose lands at the end of the animation
	if SERVER and needleIn then
		local _, finished = self:GetInjectorCycleAt(curTime)
		if finished then
			self:SetInjStart(0)
			self._animStarted = false
			if self:GetHealingOther() and IsValid(self.healbuddy) then
				self:Heal(self.healbuddy)
			else
				self:Heal(owner)
			end
			if IsValid(self) and self.healing then
				self.healing = false
				self:SetHealingOther(false)
				self.setlh = true
				self:PlayAnim("idle")
			end
			return
		end
	end

	-- let go before the animation ended: cancel (no dose) and reverse back to idle
	if self.healing and self._animStarted and not buttonDown then
		self.healing = false
		self:SetHealingOther(false)
		self.setlh = true
		self._animStarted = false
		self.callback = nil
		hook.Remove("Think", "AnimCallback" .. self:EntIndex())
		if SERVER then
			if self.modeValues[1] > 0 and self.anim == "use" then
				self.animspeed = INJ_NATIVE
				self:ReverseAnimToIdle("use")
			else
				self:PlayAnim("idle")
			end
			self:SetInjStart(0)
		end
	end

	self:ThinkReverseAnimToIdle(curTime)
end

function SWEP:SetHandPos(noset)
	if self:GetHealingOther() then
		self.setlh = false
	else
		self.setlh = true
	end

	return self.BaseClass.SetHandPos(self, noset)
end

function SWEP:PostSetHandPos()
	local ply = self:GetOwner()
	if not IsValid(ply) then return end

	local ent = hg.GetCurrentCharacter(ply)
	if not IsValid(ent) then return end

	local rhBone = ent:LookupBone("ValveBiped.Bip01_R_Hand")
	if rhBone then
		local mat = ent:GetBoneMatrix(rhBone)
		if mat then
			local pos = mat:GetTranslation() + self.handPosOffset
			local ang = mat:GetAngles()
			ang.p = ang.p + self.handAngOffset.p
			ang.y = ang.y + self.handAngOffset.y
			ang.r = ang.r + self.handAngOffset.r
			mat:SetTranslation(pos)
			mat:SetAngles(ang)
			ent:SetBoneMatrix(rhBone, mat)
		end
	end

	if not self.lhandik then return end

	local lhBone = ent:LookupBone("ValveBiped.Bip01_L_Hand")
	if lhBone then
		local mat = ent:GetBoneMatrix(lhBone)
		if mat then
			local pos = mat:GetTranslation()
			local offset = self.handPosOffset
			pos.x = pos.x - offset.x
			pos.y = pos.y - offset.y
			pos.z = pos.z + offset.z
			local ang = mat:GetAngles()
			ang.p = ang.p - self.handAngOffset.p
			ang.y = ang.y - self.handAngOffset.y
			ang.r = ang.r + self.handAngOffset.r
			mat:SetTranslation(pos)
			mat:SetAngles(ang)
			ent:SetBoneMatrix(lhBone, mat)
		end
	end
end

if CLIENT then
	function SWEP:PrimaryAttack() end -- not on yourself

	function SWEP:DrawHUD()
		local base = weapons.GetStored(self.Base)
		if base and base.DrawHUD then base.DrawHUD(self) end
		local x, y = ScrW() / 2, ScrH() - 90 -- bottom of the screen
		local text = "Revive syringe: " .. self:GetNWInt("ReviveUses", 1) .. " left - hold RMB on " .. DownedWord()
		draw.SimpleText(text, "HomigradFont", x + 2, y + 2, color_black, TEXT_ALIGN_CENTER)
		draw.SimpleText(text, "HomigradFont", x, y, color_white, TEXT_ALIGN_CENTER)
	end
end

if SERVER then
	local REACH = 220 -- how far the patient may be when the dose lands
	-- how far you can aim at the patient: far enough to reach someone lying at your feet while standing
	-- (hg.eyeTrace's default 60 units falls short of a body on the floor)
	local AIM_DIST = 110

	-- shown as a thought; falls back to a notification for players who turned thoughts off
	local function SayThought(ply, msg, key)
		if not IsValid(ply) or not ply:IsPlayer() then return end
		if ply:GetInfoNum("hg_newthoughts", 0) > 0 then
			ply:Thought(msg, 1, key)
		elseif ply.Notify then
			ply:Notify(msg, 1, key)
		end
	end

	-- down = knocked over into a ragdoll, or the organism says they're out / dying
	local function IsDown(org, ply)
		if not org or not org.alive then return false end
		if IsValid(ply) and IsValid(ply.FakeRagdoll) then return true end
		return org.otrub or org.needotrub or org.incapacitated or org.heartstop or org.fibrillation or org.deathStateEnd ~= nil or org.deathStateKilled
	end

	-- the dead player a corpse belongs to (their death ragdoll)
	local function CorpseOwner(ent)
		if not IsValid(ent) or not ent:IsRagdoll() then return end
		for _, ply in player.Iterator() do
			if not ply:Alive() and (ply.RagdollDeath == ent or ply:GetNWEntity("RagdollDeath") == ent) then return ply end
		end
	end

	-- Back from the dead, the same way as the admin "Respawn Player": respawned into their own body
	-- with what it carried, then they get up where they died. A fresh spawn is fully healed.
	local function ReviveDead(ply, body)
		local team = ply:Team()
		ply.gottarespawn = true
		ply.CoopPossessing = true -- CO-OP: don't move them to the spawn or hand out new gear
		ply:Spawn()
		ply.CoopPossessing = nil
		if team ~= TEAM_SPECTATOR and team ~= 1001 then ply:SetTeam(team) end

		timer.Simple(0.1, function()
			if not IsValid(ply) or not ply:Alive() or not IsValid(body) then return end
			local inv = table.Copy(body.inventory or {})
			inv.Weapons, inv.Ammo = inv.Weapons or {}, inv.Ammo or {}
			inv.Armor, inv.Attachments = inv.Armor or {}, inv.Attachments or {}
			ply.inventory = inv
			ply:SetNetVar("Inventory", inv)
			ply:SetNetVar("Armor", body:GetNetVar("Armor", {}))
			ply:SetNetVar("HideArmorRender", body:GetNetVar("HideArmorRender", false))
			body:SetNetVar("Armor", {})
			body:SetNetVar("HideArmorRender", false)
			for _, wep in pairs(inv.Weapons) do
				if wep ~= true and IsValid(wep) then
					wep:SetParent(ply)
					wep:SetOwner(ply)
					wep:Use(ply)
				end
			end
			for ammo, amount in pairs(inv.Ammo) do ply:SetAmmo(amount, ammo) end
			ply:Give("weapon_hands_sh")
			-- the corpse's own dead organism goes; taking the body over gives it the living one
			if hg.organism and hg.organism.Remove then hg.organism.Remove(body) end
			hg.Fake(ply, body)
			if hg.LightStunPlayer then hg.LightStunPlayer(ply) end

			timer.Simple(0.1, function()
				if not IsValid(ply) or not IsValid(body) then return end
				if body.CurAppearance and hg.Appearance then
					local color = body:GetNWVector("PlayerColor", vector_origin)
					body.CurAppearance.AColor = Color(color[1] * 255, color[2] * 255, color[3] * 255)
					ply:SetPlayerColor(color)
					hg.Appearance.ForceApplyAppearance(ply, body.CurAppearance)
				end
				ply:SetModel(body:GetModel())
			end)

			ply:EmitSound("player/heartbeat1.wav", 70, 110)
			for i = 1, 3 do
				timer.Simple(1 + i * 0.75, function()
					if IsValid(ply) and ply:Alive() and IsValid(ply.FakeRagdoll) and hg.FakeUp then hg.FakeUp(ply, true) end
				end)
			end
		end)
		return true
	end

	-- the living player behind whatever the needle points at (the player or their ragdoll)
	local function Patient(ent)
		if not IsValid(ent) then return end
		local ply = ent:IsPlayer() and ent or hg.RagdollOwner(ent)
		if not IsValid(ply) or not ply:IsPlayer() or not ply:Alive() then return end
		return ply, ply.organism
	end

	-- The organism works out every tick whether someone is out cold, and the ragdoll takes a moment to get up:
	-- for a few seconds after the shot the patient is kept up here, before the organism's own think.
	local REVIVE_WINDOW = 5
	-- organism fields set by player classes, kept through the reset
	local KEEP = {"HEV", "recoilmul", "meleespeed", "CantCheckPulse", "bloodtype", "berserkActive2", "handcuffed", "fakePlayer"}
	local function Stabilize(org)
		org.otrub, org.needotrub, org.needfake, org.incapacitated = false, false, false, false
		org.heartstop, org.fibrillation, org.arrhythmia = false, false, 0
		org.lungsfunction = true
		org.heartbeat = math.max(org.heartbeat or 0, 90)
		org.pulse = math.max(org.pulse or 0, 90)
		org.bloodPressure = math.max(org.bloodPressure or 0, 100)
		org.cardiacOutput = math.max(org.cardiacOutput or 0, 1)
		org.myocardialOxygen = math.max(org.myocardialOxygen or 0, 0.7)
		org.consciousness = math.max(org.consciousness or 0, 0.8)
		org.shock = 0
		org.pain = math.min(org.pain or 0, 30)
		org.painadd = 0
		org.painUnconsciousTime = 0
		org.blood = math.max(org.blood or 0, 3200)
		local o2 = hg.organism.EnsureO2 and hg.organism.EnsureO2(org)
		if o2 then o2[1] = math.max(o2[1], o2.range * 0.8) end
		org.deathStateEnd, org.deathStateKilled = nil, nil
	end

	hook.Add("Org Think", "ChudReviveSyringe", function(owner, org)
		if not org or not org.chudReviveUntil then return end
		if org.chudReviveUntil < CurTime() or not org.alive or not IsValid(owner) or not owner:IsPlayer() or not owner:Alive() then
			org.chudReviveUntil = nil
			return
		end
		Stabilize(org)
	end, -1)

	-- injecting yourself does nothing, and says nothing
	function SWEP:PrimaryAttack() end

	function SWEP:SecondaryAttack()
		if self.healing then return end
		local owner = self:GetOwner()
		if not IsValid(owner) then return end
		if (self.modeValues[1] or 0) <= 0 then return end

		local tr = hg.eyeTrace(owner, AIM_DIST)
		if not tr then return end

		local ent = tr.Entity
		local chr = IsValid(ent) and hg.GetCurrentCharacter(ent)
		local patient, org
		if IsValid(ent) and chr ~= hg.GetCurrentCharacter(owner) then patient, org = Patient(ent) end
		self.reviveDead = nil

		-- a corpse: bring them back from the dead
		local dead = not patient and CorpseOwner(ent)
		if IsValid(dead) and dead ~= owner then
			self.reviveDead = dead
			self.healbuddy = ent
			self:SetHealingOther(true)
			self.setlh = false
			self.healing = true
			return
		end

		if not patient or patient == owner or not org then return end
		if not IsDown(org, patient) then
			if (self.nextNotDown or 0) < CurTime() then
				self.nextNotDown = CurTime() + 2
				SayThought(owner, patient:Nick() .. " isn't down. I should save this.", "chud_revive_notdown")
			end
			return
		end

		self.healbuddy = ent
		self:SetHealingOther(true)
		self.setlh = false
		self.healing = true
	end

	function SWEP:Heal(ent)
		self.healing = false
		self:SetHealingOther(false)
		self.setlh = true

		local owner = self:GetOwner()
		if not IsValid(owner) then return end

		-- a corpse: back from the dead
		local dead = self.reviveDead
		self.reviveDead = nil
		if IsValid(dead) then
			if dead:Alive() or not IsValid(ent) or dead == owner then return end
			if ent:GetPos():DistToSqr(owner:GetPos()) > REACH * REACH then return end
			if not ReviveDead(dead, ent) then return end
			self:SetUses((self.modeValues[1] or 1) - 1)
			if self.modeValues[1] <= 0 then
				owner:SelectWeapon("weapon_hands_sh")
				self:Remove()
			end
			return true
		end

		-- only ever someone else (Think calls Heal(owner) when there is no buddy)
		local patient, org = Patient(ent)
		if not patient or patient == owner or not org then return end
		local body = IsValid(patient.FakeRagdoll) and patient.FakeRagdoll or patient
		if body:GetPos():DistToSqr(owner:GetPos()) > REACH * REACH then return end
		if not IsDown(org, patient) then
			SayThought(owner, patient:Nick() .. " got up on their own. I should save this.", "chud_revive_notdown")
			return
		end

		-- All the way back: the organism is reset the way it is on spawn (wounds, bleeding, broken bones,
		-- blood, organs, brain, pain...). What the player's class put on the organism (Gordon's HEV, the
		-- blood type...) and handcuffs are kept.
		local keep = {}
		for _, key in ipairs(KEEP) do keep[key] = org[key] end
		hg.organism.Clear(org)
		for key, value in pairs(keep) do org[key] = value end
		if keep.handcuffed then patient:SetNetVar("handcuffed", true) end
		patient:SetHealth(math.max(patient:Health(), patient:GetMaxHealth()))
		org.adrenalineAdd = math.max(org.adrenalineAdd or 0, 2)
		Stabilize(org)
		org.chudReviveUntil = CurTime() + REVIVE_WINDOW
		org.defibDeathGrace = CurTime() + 45
		patient.fullsend = true

		body:EmitSound("player/heartbeat1.wav", 70, 110)
		-- stand them up (a couple of tries, the ragdoll may still be moving)
		for i = 1, 3 do
			timer.Simple(i * 0.75, function()
				if not IsValid(patient) or not patient:Alive() or org.otrub then return end
				if IsValid(patient.FakeRagdoll) and hg.FakeUp then hg.FakeUp(patient, true) end
			end)
		end

		self:SetUses((self.modeValues[1] or 1) - 1)
		if self.modeValues[1] <= 0 then
			owner:SelectWeapon("weapon_hands_sh")
			self:Remove()
		end
		return true
	end
end
