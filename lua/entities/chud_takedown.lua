-- Two people in a choke hold or an unarmed takedown (Professional). Rules: autorun/server/sv_chud_professional.lua.
-- Server: this entity is the victim's half of the animation, out of sight, and carries the victim's ragdoll along.
-- Client: both halves are played at one origin with one clock and put onto the two bodies (cl_chud_professional.lua).
AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "Takedown"
ENT.Spawnable = false

function ENT:SetupDataTables()
	self:NetworkVar("Entity", 0, "Attacker")
	self:NetworkVar("Entity", 1, "Victim")
	self:NetworkVar("Entity", 2, "Rag")
	self:NetworkVar("String", 0, "Clip")
	self:NetworkVar("String", 1, "Set")
	self:NetworkVar("Float", 0, "Start")
	self:NetworkVar("Float", 1, "Struggle") -- 0-1, how close the victim is to breaking free
	self:NetworkVar("Bool", 0, "Fighting")
	self:NetworkVar("Bool", 1, "Limp") -- the ragdoll is on its own from here on
	self:NetworkVar("Bool", 2, "Over") -- about to be removed
end

if CLIENT then
	function ENT:Draw() end
	function ENT:Initialize() self:DrawShadow(false) end

	function ENT:Think()
		if ChudPro.PairThink then ChudPro.PairThink(self) end
		self:SetNextClientThink(CurTime())
		return true
	end

	function ENT:OnRemove()
		if ChudPro.PairRemoved then ChudPro.PairRemoved(self) end
	end

	return
end

local P = ChudPro

function ENT:Initialize()
	self:SetModel(self.RigModel or P.Rigs.a)
	self:SetSolid(SOLID_NONE)
	self:SetMoveType(MOVETYPE_NONE)
	self:DrawShadow(false)
	self.From, self.Prev, self.Vel = {}, {}, {}
	self.Last = CurTime()
	self.Walked = 0
end

function ENT:UpdateTransmitState() return TRANSMIT_ALWAYS end

-- takes the ragdoll over from the pose it is in
function ENT:Hold(rag, ease)
	self:SetRag(rag)
	self.Ease, self.EaseT = CurTime(), ease or 0.3

	for i = 0, rag:GetPhysicsObjectCount() - 1 do
		local ph = rag:GetPhysicsObjectNum(i)
		if IsValid(ph) then
			self.From[i] = { ph:GetPos(), ph:GetAngles() }
			ph:EnableCollisions(false) -- a frozen body moved into the one who holds him would shove him away
			ph:EnableMotion(false)
		end
	end
end

function ENT:LetGo()
	local rag = self:GetRag()
	if self:GetLimp() then return end
	self:SetLimp(true)
	if not IsValid(rag) then return end

	for i = 0, rag:GetPhysicsObjectCount() - 1 do
		local ph = rag:GetPhysicsObjectNum(i)
		if IsValid(ph) then
			ph:EnableCollisions(true)
			ph:EnableMotion(true)
			ph:Wake()
			local v = self.Vel[i]
			if v then
				local len = v:Length()
				if len > 200 then v = v * (200 / len) end
				ph:SetVelocity(v)
			end
		end
	end
end

function ENT:Play(clip)
	self:SetClip(clip)
	self:SetStart(CurTime())
end

-- which sequence at which point, the same choice the clients make for themselves
function ENT:Now()
	local clip = self:GetClip()
	local t = CurTime() - self:GetStart()

	if clip ~= "hold" then return clip, math.Clamp(t / P.Duration(clip), 0, 0.999) end

	local speed = self:GetAttacker():GetVelocity():Length2D()
	if speed > 8 then
		self.Walked = (self.Walked + FrameTime() * speed / P.WALK / P.Duration("hold_walk")) % 1
		return "hold_walk", self.Walked
	end

	local seq = self:GetFighting() and "struggle" or "hold"
	return seq, (t / P.Duration(seq)) % 1
end

function ENT:Place()
	local ply, clip = self:GetAttacker(), self:GetClip()
	if not P.Free[clip] then return end -- a takedown stays where it was started
	local yaw = ply:EyeAngles().y
	self:SetPos(P.Origin(ply:GetPos(), yaw, clip, self:GetSet(), true))
	self:SetAngles(Angle(0, yaw, 0))
end

function ENT:Pose(dt)
	local rag = self:GetRag()
	if not IsValid(rag) or self:GetLimp() then return end

	local seq, cycle = self:Now()
	local id = self:LookupSequence(P.Sequence(seq, self:GetSet(), "victim"))
	if not id or id < 0 then return end
	if self:GetSequence() ~= id then
		self:ResetSequence(id)
		self:SetPlaybackRate(0)
	end
	self:SetCycle(cycle)

	-- The server keeps bone positions for up to a tenth of a second. Advancing the animation (by nothing, the playback rate is 0)
	-- makes it work them out again.
	self:FrameAdvance(0)

	local k = math.Clamp((CurTime() - self.Ease) / self.EaseT, 0, 1)
	k = k * k * (3 - 2 * k)

	for i = 0, rag:GetPhysicsObjectCount() - 1 do
		local ph = rag:GetPhysicsObjectNum(i)
		local b = IsValid(ph) and self:LookupBone(rag:GetBoneName(rag:TranslatePhysBoneToBone(i)) or "")
		if b then
			local pos, ang = self:GetBonePosition(b)
			if pos then
				local from = k < 1 and self.From[i]
				if from then pos, ang = LerpVector(k, from[1], pos), LerpAngle(k, from[2], ang) end
				if ph:IsMotionEnabled() then ph:EnableMotion(false) end
				ph:Wake() -- a sleeping body is not sent to the players again
				if dt and self.Prev[i] then self.Vel[i] = (pos - self.Prev[i]) / dt end
				self.Prev[i] = pos
				ph:SetPos(pos)
				ph:SetAngles(ang)
			end
		end
	end
end

function ENT:Think()
	if not IsValid(self:GetAttacker()) then
		self:Remove()
		return
	end

	local now = CurTime()
	self:Place()
	self:Pose(math.max(now - self.Last, 0.001))
	self.Last = now
	self:NextThink(now)
	return true
end

function ENT:OnRemove()
	self:LetGo()
end
