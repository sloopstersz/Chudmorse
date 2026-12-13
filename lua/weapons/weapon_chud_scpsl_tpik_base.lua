-- Chudmorse: TPIK base for the SCP:SL items (jailbird, SCP-018, Micro-HID).
--
-- The SCP:SL viewmodels carry ValveBiped hand/finger bones that follow the animation, so the viewmodel itself is
-- used as the TPIK rig (WorldModelReal): Z-City's weapon_tpik_base draws it at the eyes and copies its hand bones
-- onto the player's hands.
--
-- Animations are server-authoritative and networked as plain NetworkVars (name, start, length, loop, serial), so a
-- player who comes into view or joins mid-animation sees it at the right point. Clients never run gameplay; all
-- damage, durability, sounds and timing happen on the server (dedicated-server safe).
if SERVER then AddCSLuaFile() end

SWEP.Base = "weapon_tpik_base"
SWEP.PrintName = "SCP:SL TPIK Base"
SWEP.Category = "SCP: SL"
SWEP.Spawnable = false
SWEP.AdminOnly = true
SWEP.ChudSCPSLTPIK = true

SWEP.ViewModel = ""
SWEP.UseHands = false
SWEP.DrawCrosshair = false
SWEP.DrawAmmo = false
SWEP.WorkWithFake = true

SWEP.Primary.ClipSize = -1
SWEP.Primary.DefaultClip = -1
SWEP.Primary.Automatic = true
SWEP.Primary.Ammo = "none"
SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = true
SWEP.Secondary.Ammo = "none"

SWEP.setlh = true
SWEP.setrh = true

-- placement of the viewmodel rig in front of the eyes (Z-City convention: x forward, y right, z up)
SWEP.HoldPos = Vector(10, 0, -7)
SWEP.HoldAng = Angle(0, 0, 0)
SWEP.modelscale2 = 1 -- scale of the TPIK rig (SCP:SL viewmodels are ~1.6x HL2 hands)

SWEP.ViewPunchDiv = 80

-- extra hand placement on top of the animation (chud_scpsl_tpik_editor "Right hand"/"Left hand" tabs):
-- position is in view space (forward, right, up), rotation is around the hand itself (pitch, yaw, roll)
SWEP.HandRPos = Vector(0, 0, 0)
SWEP.HandRAng = Angle(0, 0, 0)
SWEP.HandLPos = Vector(0, 0, 0)
SWEP.HandLAng = Angle(0, 0, 0)

-- Optional separate model held in the player's real right hand (SWEP.HandItemModel), instead of the rig's own copy.
-- Hand space = the player's ValveBiped.Bip01_R_Hand: x = towards the fingertips, -y = the palm, +z = the pinky side.
--   HandItemGripPos/Ang  where the rig's animation holds it relative to its own R_Hand (rig units, x modelscale2)
--   HandItemAlign        turns the model's axes onto the rig's held part
--   HandItemCenter       the model's own centre (what lands on the grip point)
--   HandItemModelScale   model size relative to the rig's held part (x modelscale2 x HandItemScale)
--   HandItemPos/Ang/Scale  editor nudge on top ("Held item" tab)
SWEP.HandItemModel = nil
SWEP.HandItemGripPos = Vector(0, 0, 0)
SWEP.HandItemGripAng = Angle(0, 0, 0)
SWEP.HandItemAlign = Angle(0, 0, 0)
SWEP.HandItemCenter = Vector(0, 0, 0)
SWEP.HandItemModelScale = 1
SWEP.HandItemPos = Vector(0, 0, 0)
SWEP.HandItemAng = Angle(0, 0, 0)
SWEP.HandItemScale = 1
SWEP.TuneVersion = 1

-- true: fingers keep the player's own lengths and only take the bend from the rig. Off by default: on a scaled-up
-- rig the shorter fingers close into a fist beside the handle instead of wrapping it.
SWEP.KeepFingerLengths = false

-- shown on the holder's body while it's put away (SWEP.DrawOnBack, editable for any weapon with the body_pos command);
-- position/rotation are in the bone's space, for the spine bones:
-- x = up the spine, y = towards the left side, +z = out of the back (negative = the chest)
SWEP.DrawOnBack = false
SWEP.BackBone = "ValveBiped.Bip01_Spine2"
SWEP.BackPos = Vector(0, 0, 9)
SWEP.BackAng = Angle(0, 0, 0)
SWEP.BackScale = 1

-- ["name"] = { "sequence", length, loop, "next anim when it ends" }
SWEP.AnimList = {}
SWEP.IdleAnim = "idle"

-- server events: [anim] = { {cycle, function(self) end}, ... }
SWEP.SVEvents = {}
-- client visual events (particles): [anim] = { {cycle, function(self, mdl) end}, ... }
SWEP.CLEvents = {}

function SWEP:SetupDataTables()
	self:NetworkVar("String", 0, "TAnim")
	self:NetworkVar("Float", 0, "TAnimStart")
	self:NetworkVar("Float", 1, "TAnimLen")
	self:NetworkVar("Bool", 0, "TAnimLoop")
	self:NetworkVar("Int", 0, "TAnimSerial")
	if self.SetupDataTablesAdd then self:SetupDataTablesAdd() end
end

function SWEP:SetHold(value)
	self:SetWeaponHoldType(value)
	self:SetHoldType(value)
	self.holdtype = value
end

function SWEP:Initialize()
	self:SetHold(self.HoldType)
	if self.InitAdd then self:InitAdd() end
end

function SWEP:OwnerChanged()
	if IsValid(self:GetOwner()) then self:SetHold(self.HoldType) end
end

-- what the item looks like right now (cycle 0..1 of the current animation)
function SWEP:GetTAnimCycle(now)
	local len = self:GetTAnimLen()
	if len <= 0 then return 1 end
	local t = (now or CurTime()) - self:GetTAnimStart()
	if self:GetTAnimLoop() then return (t % len) / len end
	return math.Clamp(t / len, 0, 1)
end

function SWEP:IsTAnimDone(now)
	return not self:GetTAnimLoop() and (now or CurTime()) >= self:GetTAnimStart() + self:GetTAnimLen()
end

function SWEP:GetTAnimElapsed()
	return CurTime() - self:GetTAnimStart()
end

-- PlayAnim(anim, time, loop): server only; clients follow the networked state.
function SWEP:PlayAnim(anim, time, loop)
	if CLIENT then return end
	local t = self.AnimList[anim]
	if not t then return end
	local len = time or t[2] or 1
	if loop == nil then loop = t[3] and true or false end
	self:SetTAnim(anim)
	self:SetTAnimStart(CurTime())
	self:SetTAnimLen(len)
	self:SetTAnimLoop(loop)
	self:SetTAnimSerial((self:GetTAnimSerial() + 1) % 2147483647)
	self._svEvAnim = nil
end

-- the server Think runs this every tick: events and auto-chaining to the next animation
function SWEP:ThinkAnims()
	local anim = self:GetTAnim()
	if anim == "" then return end
	local serial = self:GetTAnimSerial()
	local cyc = self:GetTAnimCycle()

	local evs = self.SVEvents[anim]
	if evs then
		if self._svEvAnim ~= serial then
			self._svEvAnim = serial
			self._svEvLast = -1
			self._svEvLoop = 0
		end
		-- loops: start over each lap
		if self:GetTAnimLoop() then
			local lap = math.floor((CurTime() - self:GetTAnimStart()) / math.max(self:GetTAnimLen(), 0.001))
			if lap ~= self._svEvLoop then self._svEvLoop = lap self._svEvLast = -1 end
		end
		for _, ev in ipairs(evs) do
			if ev[1] > self._svEvLast and ev[1] <= cyc then ev[2](self) end
		end
		self._svEvLast = cyc
	end

	local t = self.AnimList[anim]
	if t and t[4] and self:IsTAnimDone() then
		self:PlayAnim(t[4])
	end
end

if SERVER then
	function SWEP:Think()
		local owner = self:GetOwner()
		if not IsValid(owner) or owner:GetActiveWeapon() ~= self then return end
		self:SetHold(self.HoldType)
		self:ThinkAnims()
		if self.ThinkAdd then self:ThinkAdd(owner) end
		self:NextThink(CurTime())
		return true
	end
else
	function SWEP:Think()
		if self.ThinkAddClient then self:ThinkAddClient() end
	end
end

function SWEP:Deploy()
	self:SetHold(self.HoldType)
	if SERVER then
		if self.DeployAdd then
			self:DeployAdd(self:GetOwner())
		else
			self:PlayAnim(self.AnimList.draw and "draw" or self.IdleAnim)
		end
	end
	return true
end

function SWEP:Holster()
	if self.HolsterAdd then self:HolsterAdd() end
	if CLIENT then self:StopCLEffects() end
	return true
end

function SWEP:OnRemove()
	if self.OnRemoveAdd then self:OnRemoveAdd() end
	if CLIENT then
		self:StopCLEffects()
		if IsValid(self.worldModel) then self.worldModel:Remove() end
	end
end

function SWEP:PrimaryAttack() end
function SWEP:SecondaryAttack() end
function SWEP:Reload() end

-- eye trace that also works while ragdolled (Z-City fake)
-- Where the player is looking from and towards: Z-City's own eye trace (camera at the head, works while ragdolled),
-- so hits land on the crosshair exactly like Z-City's guns. Its direction is taken from the trace itself.
function SWEP:GetAimOrigin()
	local owner = self:GetOwner()
	if not IsValid(owner) then return self:GetPos(), self:GetForward() end
	if hg and hg.eyeTrace then
		local tr = hg.eyeTrace(owner, 100)
		if tr and tr.StartPos then
			local dir = tr.Normal
			if not dir or dir:IsZero() then dir = (tr.HitPos - tr.StartPos):GetNormalized() end
			if dir:IsZero() then dir = owner:GetAimVector() end
			return tr.StartPos, dir
		end
	end
	return owner:GetShootPos(), owner:GetAimVector()
end

function SWEP:GetCharacter()
	local owner = self:GetOwner()
	if not IsValid(owner) then return self end
	if hg and hg.GetCurrentCharacter then
		local ent = hg.GetCurrentCharacter(owner)
		if IsValid(ent) then return ent end
	end
	return owner
end

function SWEP:RemoveAndSwitch()
	if CLIENT or self._removing then return end
	self._removing = true
	local owner = self:GetOwner()
	if IsValid(owner) and owner:IsPlayer() then
		if owner:HasWeapon("weapon_hands_sh") then owner:SelectWeapon("weapon_hands_sh") end
	end
	self:Remove()
end

if CLIENT then
	local base = function() return weapons.GetStored("weapon_tpik_base") end

	-- bring the TPIK rig to the networked animation
	function SWEP:ApplyNetAnim()
		local mdl = self.worldModel
		if not IsValid(mdl) then return end
		local owner = self:GetOwner()
		if not IsValid(owner) then return end

		local anim = self:GetTAnim()
		if anim == "" then anim = self.IdleAnim end
		local t = self.AnimList[anim] or self.AnimList[self.IdleAnim]
		if not t then return end

		if mdl:GetModel() ~= self.WorldModelReal then mdl:SetModel(self.WorldModelReal) end
		local seq = mdl:LookupSequence(t[1])
		if seq and seq >= 0 and mdl:GetSequence() ~= seq then mdl:SetSequence(seq) end

		local len = self:GetTAnimLen()
		if self:GetTAnim() == "" then
			len = t[2] or 1
			self.animtime = CurTime() + len
			self.cycling = true
		else
			self.animtime = self:GetTAnimStart() + len
			self.cycling = self:GetTAnimLoop()
		end
		self.animspeed = math.max(len, 0.001)
		self.reverseanim = false
		self.callback = nil
		self.seq = t[1]
		self.anim = anim

		if self._lastAnimName ~= anim then
			if self._lastAnimName then self:StartBlend(mdl, anim) end
			self._lastAnimName = anim
		end
		self:InstallBlend(mdl)

		if self._clEvSerial ~= self:GetTAnimSerial() then
			self._clEvSerial = self:GetTAnimSerial()
			self._clEvLast = -1
			-- a late arrival skips events that already happened
			if CurTime() - self:GetTAnimStart() > 0.25 then self._clEvLast = self:GetTAnimCycle() end
		end
		local evs = self.CLEvents[self:GetTAnim()]
		if evs then
			local cyc = self:GetTAnimCycle()
			if cyc < self._clEvLast then self._clEvLast = -1 end
			for _, ev in ipairs(evs) do
				if ev[1] > self._clEvLast and ev[1] <= cyc then ev[2](self, mdl) end
			end
			self._clEvLast = cyc
		end
	end

	-- Animation blending: when the animation changes, the rig eases from its last pose into the new one over
	-- AnimBlendIn[anim] (or AnimBlendTime) seconds instead of snapping. Bone 0 never moves in these models, so poses
	-- are blended relative to it.
	local function m2q(m)
		local a, b, c = m:GetField(1, 1), m:GetField(2, 2), m:GetField(3, 3)
		local tr = a + b + c
		if tr > 0 then
			local s = math.sqrt(tr + 1) * 2
			return (m:GetField(3, 2) - m:GetField(2, 3)) / s, (m:GetField(1, 3) - m:GetField(3, 1)) / s, (m:GetField(2, 1) - m:GetField(1, 2)) / s, s / 4
		elseif a > b and a > c then
			local s = math.sqrt(1 + a - b - c) * 2
			return s / 4, (m:GetField(1, 2) + m:GetField(2, 1)) / s, (m:GetField(1, 3) + m:GetField(3, 1)) / s, (m:GetField(3, 2) - m:GetField(2, 3)) / s
		elseif b > c then
			local s = math.sqrt(1 + b - a - c) * 2
			return (m:GetField(1, 2) + m:GetField(2, 1)) / s, s / 4, (m:GetField(2, 3) + m:GetField(3, 2)) / s, (m:GetField(1, 3) - m:GetField(3, 1)) / s
		else
			local s = math.sqrt(1 + c - a - b) * 2
			return (m:GetField(1, 3) + m:GetField(3, 1)) / s, (m:GetField(2, 3) + m:GetField(3, 2)) / s, s / 4, (m:GetField(2, 1) - m:GetField(1, 2)) / s
		end
	end
	local function blendMatrix(a, b, t)
		local ax, ay, az, aw = m2q(a)
		local bx, by, bz, bw = m2q(b)
		local dot = ax * bx + ay * by + az * bz + aw * bw
		if dot < 0 then bx, by, bz, bw, dot = -bx, -by, -bz, -bw, -dot end
		local k0, k1 = 1 - t, t
		if dot < 0.9995 then
			local th = math.acos(math.min(dot, 1))
			local sn = math.sin(th)
			k0, k1 = math.sin((1 - t) * th) / sn, math.sin(t * th) / sn
		end
		local x, y, z, w = ax * k0 + bx * k1, ay * k0 + by * k1, az * k0 + bz * k1, aw * k0 + bw * k1
		local n = math.sqrt(x * x + y * y + z * z + w * w)
		x, y, z, w = x / n, y / n, z / n, w / n
		local m = Matrix()
		m:SetField(1, 1, 1 - 2 * (y * y + z * z)) m:SetField(1, 2, 2 * (x * y - z * w)) m:SetField(1, 3, 2 * (x * z + y * w))
		m:SetField(2, 1, 2 * (x * y + z * w)) m:SetField(2, 2, 1 - 2 * (x * x + z * z)) m:SetField(2, 3, 2 * (y * z - x * w))
		m:SetField(3, 1, 2 * (x * z - y * w)) m:SetField(3, 2, 2 * (y * z + x * w)) m:SetField(3, 3, 1 - 2 * (x * x + y * y))
		m:SetTranslation(LerpVector(t, a:GetTranslation(), b:GetTranslation()))
		return m
	end

	SWEP.AnimBlendTime = 0.15
	SWEP.AnimBlendIn = {}

	function SWEP:StartBlend(mdl, anim)
		local time = self.AnimBlendIn[anim]
		if time == nil then time = self.AnimBlendTime end
		if not time or time <= 0 then self._blendFrom = nil return end
		local root = mdl:GetBoneMatrix(0)
		if not root then return end
		local inv = root:GetInverse()
		local from = {}
		for i = 1, mdl:GetBoneCount() - 1 do
			local m = mdl:GetBoneMatrix(i)
			if m then from[i] = inv * m end
		end
		self._blendFrom, self._blendStart, self._blendLen = from, CurTime(), time
	end

	function SWEP:InstallBlend(mdl)
		if self._blendMdl == mdl then return end
		self._blendMdl = mdl
		local wep = self
		mdl:AddCallback("BuildBonePositions", function(ent, count)
			if not IsValid(wep) or not wep._blendFrom then return end
			local t = (CurTime() - wep._blendStart) / wep._blendLen
			if t >= 1 then wep._blendFrom = nil return end
			t = t * t * (3 - 2 * t) -- ease in/out
			local root = ent:GetBoneMatrix(0)
			if not root then return end
			local inv = root:GetInverse()
			for i = 1, count - 1 do
				local from, m = wep._blendFrom[i], ent:GetBoneMatrix(i)
				if from and m then ent:SetBoneMatrix(i, root * blendMatrix(from, inv * m, t)) end
			end
		end)
	end

	-- Z-City's SetHandPos has just copied the rig's hands onto the player; move each hand (and its fingers with it)
	-- by the hand offsets before the arms are solved to reach them.
	local function offsetHand(ent, bones, pos, ang, eyeAng)
		if (not pos or pos:IsZero()) and (not ang or ang:IsZero()) then return end
		local hi = ent:LookupBone(bones[1])
		local hm = hi and ent:GetBoneMatrix(hi)
		if not hm then return end
		local inv = hm:GetInverse()
		local nh = Matrix(hm)
		if ang and not ang:IsZero() then nh:Rotate(ang) end
		if pos and not pos:IsZero() then
			nh:SetTranslation(hm:GetTranslation() + eyeAng:Forward() * pos.x + eyeAng:Right() * pos.y + eyeAng:Up() * pos.z)
		end
		ent:SetBoneMatrix(hi, nh)
		for i = 2, #bones do
			local bi = ent:LookupBone(bones[i])
			local bm = bi and ent:GetBoneMatrix(bi)
			if bm then ent:SetBoneMatrix(bi, nh * (inv * bm)) end
		end
	end

	-- the player model's own finger joint offsets (parent space), per model, measured once
	local fingerCache = {}
	local function fingerOffsets(ent, bones)
		local mdl = ent:GetModel() or ""
		fingerCache[mdl] = fingerCache[mdl] or {}
		local cache = fingerCache[mdl]
		for i = 2, #bones do
			local name = bones[i]
			if cache[name] == nil then
				local bi = ent:LookupBone(name)
				local pi = bi and ent:GetBoneParent(bi)
				local bm, pm = bi and ent:GetBoneMatrix(bi), pi and pi >= 0 and ent:GetBoneMatrix(pi)
				if bm and pm then
					cache[name] = {parent = pi, bone = bi, offset = WorldToLocal(bm:GetTranslation(), angle_zero, pm:GetTranslation(), pm:GetAngles())}
				else
					cache[name] = false
				end
			end
		end
		return cache
	end

	function SWEP:SetHandPos(...)
		-- measure before Z-City overwrites the finger matrices with the rig's
		if self.KeepFingerLengths and hg.TPIKBonesRH then
			local ply = self:GetOwner()
			local ent = IsValid(ply) and hg.GetCurrentCharacter and hg.GetCurrentCharacter(ply)
			if IsValid(ent) then
				self._fingersR = fingerOffsets(ent, hg.TPIKBonesRH)
				self._fingersL = fingerOffsets(ent, hg.TPIKBonesLH)
			end
		end
		return weapons.GetStored("weapon_tpik_base").SetHandPos(self, ...)
	end

	local function restoreFingers(ent, bones, cache)
		if not cache then return end
		for i = 2, #bones do
			local c = cache[bones[i]]
			if c then
				local bm, pm = ent:GetBoneMatrix(c.bone), ent:GetBoneMatrix(c.parent)
				if bm and pm then
					bm:SetTranslation(LocalToWorld(c.offset, angle_zero, pm:GetTranslation(), pm:GetAngles()))
					ent:SetBoneMatrix(c.bone, bm)
				end
			end
		end
	end

	function SWEP:PostSetHandPos()
		local ply = self:GetOwner()
		if not IsValid(ply) then return end
		local ent = hg.GetCurrentCharacter and hg.GetCurrentCharacter(ply) or ply
		if not IsValid(ent) then return end
		local holding = ent == ply or (hg.KeyDown and hg.KeyDown(ply, IN_USE)) or (ply.GetNetVar and ply:GetNetVar("lastFake", 0) > CurTime())
		if not holding then return end
		if self.KeepFingerLengths then
			if self.rhandik and hg.TPIKBonesRH then restoreFingers(ent, hg.TPIKBonesRH, self._fingersR) end
			if self.lhandik and hg.TPIKBonesLH and (not hg.CanUseLeftHand or hg.CanUseLeftHand(ply)) then
				restoreFingers(ent, hg.TPIKBonesLH, self._fingersL)
			end
		end
		local eyeAng = ply:EyeAngles()
		if self.rhandik and hg.TPIKBonesRH then offsetHand(ent, hg.TPIKBonesRH, self.HandRPos, self.HandRAng, eyeAng) end
		-- the held item goes on this hand; reading the bone later in the frame can give the body animation's hand
		-- (down by the hip) instead, because Z-City only sets the TPIK hand during its own bone pass
		if self.HandItemModel and self.rhandik then
			local bi = ent:LookupBone("ValveBiped.Bip01_R_Hand")
			local m = bi and ent:GetBoneMatrix(bi)
			if m then self._rhMat, self._rhMatTime = Matrix(m), CurTime() end
		end
		if self.lhandik and hg.TPIKBonesLH and (not hg.CanUseLeftHand or hg.CanUseLeftHand(ply)) then
			offsetHand(ent, hg.TPIKBonesLH, self.HandLPos, self.HandLAng, eyeAng)
		end
	end

	-- put-away items on the body (SWEP.DrawOnBack): drawn by chud_scpsl/sh_bodypos.lua, for any weapon

	function SWEP:DrawWorldModel2(...)
		-- Z-City calls this right after it has solved the arms (hg.MainTPIKFunction -> hg.DoTPIK), so the player's
		-- right hand is final here; the base draw below re-runs the body's bones (via hg.eyeTrace) and loses it
		if self.HandItemModel then
			self._rhLive = nil
			local owner = self:GetOwner()
			local ent = IsValid(owner) and hg.GetCurrentCharacter and hg.GetCurrentCharacter(owner)
			local bi = IsValid(ent) and ent:LookupBone("ValveBiped.Bip01_R_Hand")
			local m = bi and ent:GetBoneMatrix(bi)
			if m then self._rhLive = Matrix(m) end
		end
		if IsValid(self:GetOwner()) then self:ApplyNetAnim() end
		if IsValid(self.worldModel) then
			if self.ApplyModelState then self:ApplyModelState(self.worldModel) end
		end
		local r = base().DrawWorldModel2(self, ...)
		self:DrawHandItem()
		return r
	end

	-- the separate held model (SWEP.HandItemModel) on the player's actual right hand, after TPIK has placed it
	function SWEP:DrawHandItem()
		if not self.HandItemModel then return end
		local owner = self:GetOwner()
		if not IsValid(owner) or owner:GetActiveWeapon() ~= self then return end
		if owner.NotSeen or owner.shouldTransmit == false then return end
		if self.ShowHandItem and not self:ShowHandItem() then return end
		-- the final hand (captured above, after Z-City's arm IK), else the one saved in PostSetHandPos, else the rig's
		local bm = self._rhLive or self._rhMat
		if not bm or (not self._rhLive and CurTime() - (self._rhMatTime or 0) > 0.25) then
			local rig = self.worldModel
			local bi = IsValid(rig) and rig:LookupBone("ValveBiped.Bip01_R_Hand")
			local rm = bi and rig:GetBoneMatrix(bi)
			if not rm then return end
			bm = Matrix()
			bm:SetTranslation(rm:GetTranslation())
			bm:SetAngles(rm:GetAngles())
		end
		local m = self._handItem
		if not IsValid(m) or m:GetModel() ~= self.HandItemModel then
			if IsValid(m) then m:Remove() end
			m = ClientsideModel(self.HandItemModel, RENDERGROUP_OPAQUE)
			if not IsValid(m) then return end
			m:SetNoDraw(true)
			self._handItem = m
			self:CallOnRemove("chud_scpsl_handitem", function() if IsValid(m) then m:Remove() end end)
		end
		local rs = self.modelscale2 or 1
		local scale = (self.HandItemModelScale or 1) * rs * (self.HandItemScale or 1)
		local _, grip = LocalToWorld(vector_origin, self.HandItemAng or angle_zero, vector_origin, self.HandItemGripAng or angle_zero)
		local centre, ang = LocalToWorld((self.HandItemGripPos or vector_origin) * rs + (self.HandItemPos or vector_origin), grip, bm:GetTranslation(), bm:GetAngles())
		_, ang = LocalToWorld(vector_origin, self.HandItemAlign or angle_zero, vector_origin, ang)
		local pos = LocalToWorld(-(self.HandItemCenter or vector_origin) * scale, angle_zero, centre, ang)
		m:SetModelScale(scale)
		m:SetRenderOrigin(pos)
		m:SetRenderAngles(ang)
		m:SetupBones()
		m:DrawModel()
	end

	-- particle helpers for the TPIK rig
	function SWEP:StartCLEffect(name, attachment)
		local mdl = self.worldModel
		if not IsValid(mdl) or not IsValid(self:GetOwner()) then return end
		local id = mdl:LookupAttachment(attachment or "")
		if not id or id <= 0 then return end
		local ok, fx = pcall(CreateParticleSystem, mdl, name, PATTACH_POINT_FOLLOW, id)
		if ok and fx then
			self._clFx = self._clFx or {}
			local list = {}
			for _, old in ipairs(self._clFx[name] or {}) do
				if old.IsValid and old:IsValid() then list[#list + 1] = old end
			end
			list[#list + 1] = fx
			self._clFx[name] = list
		end
	end

	function SWEP:StopCLEffect(name)
		if not self._clFx or not self._clFx[name] then return end
		for _, fx in ipairs(self._clFx[name]) do
			if fx and fx.IsValid and fx:IsValid() then fx:StopEmission() end
		end
		self._clFx[name] = nil
	end

	function SWEP:StopCLEffects()
		if not self._clFx then return end
		for name in pairs(self._clFx) do self:StopCLEffect(name) end
	end

end
