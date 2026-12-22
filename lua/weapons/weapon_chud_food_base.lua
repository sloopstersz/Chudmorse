if SERVER then AddCSLuaFile() end

-- Food/drink base (weapon_smallconsumable, weapon_bigconsumable).
-- Built on weapon_tpik_med_base, so the animation reaches every client through its NW2 "hgMedAnim" sync
-- (late joiners and players coming into view see the same point of the animation).
-- The item is chosen on the server (NW "FoodItem"); its data lives in lua/autorun/sh_chud_food.lua.
--
-- Use: hold left click. The first press takes it out and opens it, then every bite/sip plays while you
-- keep holding. Let go and the current bite finishes, then you just hold it; whatever is left stays in it
-- (also when you drop it or put it away). After the last bite it's put away and used up.

SWEP.Base = "weapon_tpik_med_base"
local BaseClass = baseclass.Get("weapon_tpik_med_base")

ChudFood = ChudFood or {}
SWEP.PrintName = "Food"
SWEP.Instructions = "Hold left click to eat or drink. Let go to stop; the rest stays for later."
SWEP.Category = "ZCity Other"
SWEP.Spawnable = false
SWEP.AdminOnly = false

SWEP.HoldType = "slam"
SWEP.ViewModel = ""
SWEP.WorldModel = "models/jordfood/canned_burger.mdl"
SWEP.WorldModelReal = "models/tarkov_inventory/meds/fp/v_food_beefstew.mdl"
SWEP.WorldModelExchange = false

if CLIENT then
	SWEP.WepSelectIcon = Material("vgui/wep_jack_hmcd_fooddrink")
	SWEP.IconOverride = "vgui/wep_jack_hmcd_fooddrink.png"
	SWEP.BounceWeaponIcon = false
end

SWEP.AutoSwitchTo = false
SWEP.AutoSwitchFrom = false
SWEP.Slot = 3
SWEP.SlotPos = 1
SWEP.WorkWithFake = true
SWEP.showstats = false

SWEP.Primary.ClipSize = -1
SWEP.Primary.DefaultClip = -1
SWEP.Primary.Automatic = true
SWEP.Primary.Ammo = "none"
SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Ammo = "none"

SWEP.setlh = true
SWEP.setrh = true

-- Where the animation model sits, from the eyes (see weapon_tpik_med_base: forward is HoldPos.x - 4).
-- The pack places these rigs about 2 units in front of the eyes and 1 to the left. A set can override it
-- with holdPos/holdAng. chud_tpik_holdpos / chud_tpik_holdang (cl_chud_tpik_tune.lua) work on these too.
SWEP.HoldPos = Vector(6.5, -1, -1)
SWEP.HoldAng = Angle(0, 0, 0)
SWEP.HoldClampMax = 50
SWEP.HoldClampMin = -50
SWEP.AnimBlendTime = 0.15
-- these rigs have no camera bone, so the base's view bob would follow the right hand: keep it off
SWEP.ViewPunchDiv = 1e9

SWEP.FallSnd = "snd_jack_hmcd_foodbounce.wav"
SWEP.DeploySnd = "snd_jack_hmcd_foodbounce.wav"

-- set by the class: which random list to pick from and how much satiety the whole item gives
SWEP.FoodPool = "small"
SWEP.FoodSatiety = 12

-- old fields other code still reads
SWEP.FoodModelsKCNNeutralizers = {}
SWEP.WaterModel = {}
SWEP.DoNotDropModels = {}
SWEP.Eating = 0

SWEP.AnimList = {
	["deploy"] = { "idle", 0.05, false },
	["idle"] = { "idle", 0.05, false },
}

function SWEP:SetupDataTables()
	self:NetworkVar("String", 0, "CurModel")
	self:NetworkVar("String", 1, "FoodItem")
	self:NetworkVar("Float", 0, "Holding")
	self:NetworkVar("Int", 0, "BitesLeft")
	self:NetworkVar("Bool", 0, "Opened")
end

local function UseTP()
	local cv = GetConVar("chud_food_tpseq")
	return not cv or cv:GetBool()
end

local function SeqName(entry)
	if not entry then return end
	if entry[3] and UseTP() then return entry[3] end
	return entry[1]
end

-- one AnimList per set (shared by all items with that set)
local animListCache = {}
local function BuildAnimList(setId, set)
	local key = setId .. (UseTP() and "_tp" or "_fp")
	if animListCache[key] then return animListCache[key] end

	local list = {}
	local rate = set.loopRate or 1
	list.open = { SeqName(set.start), set.start[2], false }
	if set.once then
		for i, e in ipairs(set.once) do list["bite" .. i] = { SeqName(e), e[2], false } end
	elseif set.loops then
		local e = set.loops[1]
		list.bite1 = { SeqName(e), e[2] / rate, false }
	end
	list.finish = { SeqName(set.finish), set.finish[2], false }
	list.deploy = { SeqName(set.start), 0.05, false }
	list.idle = list.deploy

	animListCache[key] = list
	return list
end

function SWEP:GetFoodData()
	local id = self:GetFoodItem()
	local items = ChudFood and ChudFood.Items
	if not items then return end
	local item = items[id]
	if not item then
		-- not networked yet (client) or an old id: fall back to the class's fixed item or the first of its pool
		item = self.ForceFoodItem and items[self.ForceFoodItem]
		if not item then
			local pool = ChudFood.Pools[self.FoodPool]
			item = pool and items[pool[1]]
		end
	end
	if not item then return end
	return item, ChudFood.Sets[item.set]
end

-- Applies the chosen item to this weapon (both sides; cheap when nothing changed).
function SWEP:ApplyFoodItem()
	local item, set = self:GetFoodData()
	if not item or not set then return end
	local tpKey = UseTP()
	if self.FoodApplied == item and self.FoodAppliedTP == tpKey then return item, set end
	self.FoodApplied, self.FoodAppliedTP = item, tpKey

	self.FoodItemData, self.FoodSet = item, set
	self.WorldModel = item.model
	self.WorldModelReal = set.model
	self.WMSkin = item.skin or 0
	self.WMSkinV = 0
	self.HoldPos = set.holdPos or self.HoldPos
	self.HoldAng = set.holdAng or self.HoldAng
	self.AnimList = BuildAnimList(item.set, set)
	self.FoodSwap = item.swap and set.fit or nil
	self.FoodModelsKCNNeutralizers = item.kcn and { [item.model] = item.kcn } or {}
	self.WaterModel = item.drink and { [item.model] = true } or {}
	self.DoNotDropModels = item.garbage == false and { [item.model] = true } or {}

	if CLIENT and IsValid(self.worldModel) and not IsValid(self:GetOwner()) then
		self.worldModel:SetModel(self.WorldModel)
	end
	return item, set
end

function SWEP:PickFoodItem()
	if self.ForceFoodItem and ChudFood.Items[self.ForceFoodItem] then return self.ForceFoodItem end
	local pool = ChudFood.Pools[self.FoodPool] or ChudFood.Pools.small
	return pool[math.random(#pool)]
end

function SWEP:SetFood(id)
	local item = ChudFood.Items[id]
	if not item then return end
	self:SetFoodItem(id)
	self:SetCurModel(item.model)
	self:SetBitesLeft(ChudFood.Bites(item))
	self:SetOpened(false)
	self.Eating = 0
	self:ApplyFoodItem()
	if SERVER then
		self:SetModel(item.model)
		self:SetSkin(item.skin or 0)
		self:PhysicsInit(SOLID_VPHYSICS)
		local phys = self:GetPhysicsObject()
		if IsValid(phys) then phys:Wake() end
	end
end

function SWEP:InitAdd()
	self:SetHold(self.HoldType)
	if SERVER and ChudFood then
		local id = self:PickFoodItem()
		-- after this tick, so a spawner can still set ForceFoodItem / call SetFood itself
		self:SetFood(id)
		timer.Simple(0, function()
			if IsValid(self) and self.ForceFoodItem and self.ForceFoodItem ~= self:GetFoodItem() and not IsValid(self:GetOwner()) then
				self:SetFood(self.ForceFoodItem)
			end
		end)
	end
end

----------------------------------------------------------------------------------------------------
-- Server: eating
----------------------------------------------------------------------------------------------------

local function Holding(owner)
	if hg and hg.KeyDown then return hg.KeyDown(owner, IN_ATTACK) end
	return owner:KeyDown(IN_ATTACK)
end

if SERVER then
	-- Sounds are played by the server so everyone nearby hears them (the TPIK model's own events don't fire).
	function SWEP:FoodQueueSounds(entry, playTime)
		self.FoodSnds = nil
		local set = self.FoodSet
		local list = set and set.snd and entry and set.snd[entry[1]]
		if not list then return end
		local speed = playTime / math.max(entry[2], 0.001)
		local now = CurTime()
		local q = {}
		for _, s in ipairs(list) do q[#q + 1] = { now + s[1] * speed, s[2] } end
		self.FoodSnds = q
	end

	function SWEP:FoodRunSounds(now)
		local q = self.FoodSnds
		if not q then return end
		local owner = self:GetOwner()
		local src = IsValid(owner) and (hg and hg.GetCurrentCharacter and hg.GetCurrentCharacter(owner) or owner) or self
		if not IsValid(src) then src = self end
		for i = #q, 1, -1 do
			if q[i][1] <= now then
				src:EmitSound(string.format(ChudFood.SoundPath, q[i][2]), 60, math.random(97, 103))
				table.remove(q, i)
			end
		end
		if #q == 0 then self.FoodSnds = nil end
	end

	-- the still pose while holding it: the start of the opening when it's closed, otherwise the end of
	-- whatever was last played (the end of a bite is where the next one starts)
	function SWEP:FoodPose()
		local set = self.FoodSet
		if not set then return end
		if self:GetOpened() then
			local anim = "open"
			if set.once then
				local eaten = #set.once - self:GetBitesLeft()
				if eaten > 0 then anim = "bite" .. math.min(eaten, #set.once) end
			elseif not set.loops then
				anim = "open"
			end
			self:PlayAnim(anim, 0.05, false, nil, false, nil, 1, 1)
		else
			self:PlayAnim("open", 0.05, false, nil, false, nil, 0, 0)
		end
	end

	function SWEP:FoodStart(phase, anim, entry, time)
		self.FoodPhase = phase
		self.FoodPhaseEnd = CurTime() + time
		self:PlayAnim(anim, time, false)
		self:FoodQueueSounds(entry, time)
	end

	function SWEP:FoodNextBite()
		local set = self.FoodSet
		local left = self:GetBitesLeft()
		if left <= 0 then return self:FoodFinish() end
		if set.once then
			local i = math.Clamp(#set.once - left + 1, 1, #set.once)
			self:FoodStart("bite", "bite" .. i, set.once[i], set.once[i][2])
		elseif set.loops then
			local e = set.loops[1]
			self:FoodStart("bite", "bite1", e, e[2] / (set.loopRate or 1))
		else
			-- nothing to open: the "start" is the eating
			self:FoodStart("bite", "open", set.start, set.start[2])
		end
	end

	function SWEP:FoodFinish()
		local set = self.FoodSet
		self:FoodStart("finish", "finish", set.finish, math.max(set.finish[2], 0.1))
	end

	function SWEP:FoodUsedUp()
		local owner = self:GetOwner()
		local item = self.FoodItemData
		self.FoodPhase = nil
		if IsValid(owner) and owner:IsPlayer() then
			if item and item.garbage ~= false then self:SpawnGarbage(item.model, item.skin) end
			owner:SelectWeapon("weapon_hands_sh")
		end
		self:Remove()
	end

	-- one bite/sip done (the class wraps this as SWEP:Heal, which the round summary tracker hooks)
	function SWEP:FoodHeal(ent)
		if not IsValid(ent) then return end
		local org = ent.organism
		if not org then return end
		local item = self.FoodItemData
		local total = item and ChudFood.Bites(item) or 1
		local satiety = (item and item.satiety) or self.FoodSatiety

		org.satiety = (org.satiety or 0) + satiety / total

		-- poison (KCN) the same way the old consumables did, once per item
		if not self.FoodPoisonChecked then
			self.FoodPoisonChecked = true
			local bandage = weapons.GetStored("weapon_bandage_sh")
			if bandage and bandage.PostHeal then bandage.PostHeal(self, ent) end
		end

		local left = math.max(self:GetBitesLeft() - 1, 0)
		self:SetBitesLeft(left)
		-- 6 = finished (the old consumables counted to 6; sh_roundsummary checks for > 5)
		self.Eating = left <= 0 and 6 or math.min(total - left, 5)

		local owner = self:GetOwner()
		if IsValid(owner) and owner:IsPlayer() then owner:ViewPunch(Angle(1.5, 0, 0)) end
		return true
	end

	function SWEP:PoisonKCNOrganism(org)
		local bandage = weapons.GetStored("weapon_bandage_sh")
		if bandage and bandage.PoisonKCNOrganism then return bandage.PoisonKCNOrganism(self, org) end
	end

	function SWEP:FoodThink()
		local owner = self:GetOwner()
		if not IsValid(owner) or not owner:IsPlayer() or owner:GetActiveWeapon() ~= self then return end
		local item, set = self:ApplyFoodItem()
		if not item then return end

		local now = CurTime()
		self:FoodRunSounds(now)

		local phase = self.FoodPhase
		if phase and now < (self.FoodPhaseEnd or 0) then return end
		local held = Holding(owner)

		if phase == "open" then
			self.FoodPhase = nil
			self:SetOpened(true)
			if held then self:FoodNextBite() else self:FoodPose() end
			return
		elseif phase == "bite" then
			self.FoodPhase = nil
			self:SetOpened(true)
			self:Heal(hg and hg.GetCurrentCharacter and hg.GetCurrentCharacter(owner) or owner)
			if not IsValid(self) then return end
			if self:GetBitesLeft() <= 0 then
				self:FoodFinish()
			elseif held then
				self:FoodNextBite()
			else
				self:FoodPose()
			end
			return
		elseif phase == "finish" then
			self:FoodUsedUp()
			return
		end

		if not held then return end
		if (self.FoodNextUse or 0) > now then return end
		self.FoodNextUse = now + 0.2

		if self:GetBitesLeft() <= 0 then return self:FoodFinish() end
		if not self:GetOpened() and (set.loops or set.once) then
			self:FoodStart("open", "open", set.start, set.start[2])
		else
			self:FoodNextBite()
		end
	end

	function SWEP:FoodCancel()
		local phase = self.FoodPhase
		self.FoodPhase = nil
		self.FoodSnds = nil
		if phase == "finish" then
			-- every bite was already taken: it's used up
			timer.Simple(0, function() if IsValid(self) then self:FoodUsedUp() end end)
		end
	end
end

-- one bite (the classes define Heal again, so sh_roundsummary's consumable tracker finds it on them)
function SWEP:Heal(ent)
	if SERVER then return self:FoodHeal(ent) end
end

function SWEP:ThinkAdd()
	if SERVER then self:FoodThink() end
end

function SWEP:PrimaryAttack()
end

function SWEP:SecondaryAttack()
end

function SWEP:Deploy()
	self:ApplyFoodItem()
	self:SetHold(self.HoldType)
	if SERVER then
		local owner = self:GetOwner()
		if self.Initialzed and IsValid(owner) and not owner.noSound then owner:EmitSound(self.DeploySnd, 65) end
		self.Initialzed = true
		self.FoodPhase = nil
		self.FoodSnds = nil
		self.FoodNextUse = CurTime() + 0.3
		self:FoodPose()
	end
	return true
end

function SWEP:Holster(wep)
	if SERVER then self:FoodCancel() end
	return true
end

function SWEP:OwnerChanged()
	local owner = self:GetOwner()
	if IsValid(owner) and owner:IsNPC() then
		-- NPCs just eat it straight away (as before)
		if SERVER then
			self:ApplyFoodItem()
			local item = self.FoodItemData
			if item and item.garbage ~= false then self:SpawnGarbage(item.model, item.skin) end
			self:NPCHeal(owner, 0.2, (item and item.drink) and ("snd_jack_hmcd_drink" .. math.random(3) .. ".wav") or ("snd_jack_hmcd_eat" .. math.random(4) .. ".wav"))
		end
		return
	end
	if IsValid(owner) and owner:IsPlayer() then
		self:SetHold(self.HoldType)
		if SERVER then
			self:ApplyFoodItem()
			self:FoodPose()
		end
		timer.Simple(0, function() if IsValid(self) then self.picked = true end end)
	else
		if SERVER then self.FoodPhase = nil self.FoodSnds = nil end
		timer.Simple(0, function() if IsValid(self) then self.picked = nil end end)
	end
end

function SWEP:PlayAnim(...)
	self:ApplyFoodItem()
	return BaseClass.PlayAnim(self, ...)
end

----------------------------------------------------------------------------------------------------
-- Client: our own model in the hand (swap items)
----------------------------------------------------------------------------------------------------

if CLIENT then
	local tiny = Vector(0.0001, 0.0001, 0.0001)

	ChudFood.Tune = ChudFood.Tune or {}

	-- Where our model goes, in the space of the set's item bone. Worked out from the model's bounds:
	-- its up axis (+Z unless the item says otherwise) along the set's up, its flat side along the set's
	-- thin axis, scaled so its height roughly matches, centred on the pack item's centre.
	local fitCache = {}
	function ChudFood.GetFit(item, set, ent)
		local tune = ChudFood.Tune[item.id]
		local key = item.id .. "|" .. item.set
		local fit = fitCache[key]
		if not fit then
			local mins, maxs = ent:GetModelBounds()
			if not mins then return end
			local size = maxs - mins
			local center = (mins + maxs) * 0.5

			local mUp = item.up or Vector(0, 0, 1)
			local mThin = item.thin
			if not mThin then
				mThin = math.abs(size.x) <= math.abs(size.y) and Vector(1, 0, 0) or Vector(0, 1, 0)
			end
			local mSide = mUp:Cross(mThin)

			local f = set.fit
			local bUp, bThin = f.up, f.thin
			local bSide = bUp:Cross(bThin)

			-- rotation taking the model's axes onto the bone's: R(v) = bUp (mUp.v) + bThin (mThin.v) + bSide (mSide.v)
			local function R(v) return bUp * mUp:Dot(v) + bThin * mThin:Dot(v) + bSide * mSide:Dot(v) end
			local m = Matrix()
			m:SetForward(R(Vector(1, 0, 0)))
			m:SetRight(-R(Vector(0, 1, 0)))
			m:SetUp(R(Vector(0, 0, 1)))
			local ang = m:GetAngles()

			local height = math.abs(size:Dot(mUp))
			local scale = item.scale or (f.height and height > 0.01 and math.Clamp(f.height / height, 0.6, 1.4)) or 1

			local pos = f.center - R(center * scale)
			fit = { pos = pos, ang = ang, scale = scale }
			fitCache[key] = fit
		end

		local pos, ang, scale = fit.pos, fit.ang, fit.scale
		local ofs, angOfs = item.ofs, item.ang
		if tune then ofs, angOfs, scale = tune.ofs or ofs, tune.ang or angOfs, tune.scale or scale end
		if ofs then pos = pos + ofs end
		if angOfs then
			local _, a = LocalToWorld(vector_origin, angOfs, vector_origin, ang)
			ang = a
		end
		return pos, ang, scale
	end

	function ChudFood.ClearFitCache() fitCache = {} end

	function SWEP:DrawFoodSwap(wm)
		local swap = self.FoodSwap
		local item = self.FoodItemData
		local bone = wm:LookupBone(swap.bone)
		local matrix = bone and wm:GetBoneMatrix(bone)
		local bonePos, boneAng
		if matrix then bonePos, boneAng = matrix:GetTranslation(), matrix:GetAngles() end

		for _, name in ipairs(swap.hide) do
			local i = wm:LookupBone(name)
			local mm = i and wm:GetBoneMatrix(i)
			if mm then
				mm:SetScale(tiny)
				wm:SetBoneMatrix(i, mm)
			end
		end
		wm:DrawModel()
		if not bonePos then return end

		if not IsValid(self.foodModel) or self.foodModel:GetModel() ~= item.model then
			if IsValid(self.foodModel) then self.foodModel:Remove() end
			self.foodModel = ClientsideModel(item.model)
			if not IsValid(self.foodModel) then return end
			self.foodModel:SetNoDraw(true)
			local mdl = self.foodModel
			self:CallOnRemove("remove_foodmodel", function() if IsValid(mdl) then mdl:Remove() end end)
		end
		local fm = self.foodModel
		fm:SetSkin(item.skin or 0)

		local pos, ang, scale = ChudFood.GetFit(item, self.FoodSet, fm)
		if not pos then return end
		local wpos, wang = LocalToWorld(pos, ang, bonePos, boneAng)
		if item.pulse then scale = scale * (math.abs(math.sin(CurTime() * 2)) + 0.4) end
		fm:SetModelScale(scale)
		fm:SetRenderOrigin(wpos)
		fm:SetRenderAngles(wang)
		fm:SetupBones()
		if item.tint then render.SetColorModulation(item.tint[1], item.tint[2], item.tint[3]) end
		fm:DrawModel()
		if item.tint then render.SetColorModulation(1, 1, 1) end
	end

	function SWEP:DrawWorldModel2(prepareOnly)
		self:ApplyFoodItem()
		if not self.FoodSwap then return BaseClass.DrawWorldModel2(self, prepareOnly) end

		-- let the base place and animate the rig without drawing it, then draw it ourselves
		BaseClass.DrawWorldModel2(self, true)
		if prepareOnly then return end

		local wm = self.worldModel
		if not IsValid(wm) then return end
		local owner = self:GetOwner()
		if IsValid(owner) and (not owner.shouldTransmit or owner.NotSeen) then return end
		if not IsValid(owner) and (not self.shouldTransmit or self.NotSeen) then return end

		if wm:GetModel() ~= self.WorldModelReal then
			wm:DrawModel() -- on the ground: just our model
			return
		end
		self:DrawFoodSwap(wm)
	end

	function SWEP:OnRemove()
		hook.Remove("Think", "AnimCallback" .. self:EntIndex())
		if IsValid(self.worldModel) then self.worldModel:Remove() end
		if IsValid(self.foodModel) then self.foodModel:Remove() end
	end
end
