AddCSLuaFile("shared.lua")
AddCSLuaFile("cl_init.lua")
include("shared.lua")

ENT.CRISP = true

local MAX_SPEED = 200

function ENT:Initialize()
	self:SetModel(self.MH2Model or MH2Z.KILLER)
	self:SetSolid(SOLID_NONE)
	self:SetMoveType(MOVETYPE_NONE)
	self:DrawShadow(false)
	self.Last = CurTime()
	self.Prev, self.Vel = {}, {}
end

function ENT:Play(seq)
	local id = self:LookupSequence(seq)

	if not id or id < 0 then
		self:SetModel(self.MH2Model or MH2Z.KILLER)
		id = self:LookupSequence(seq)

		if id and id >= 0 then
			print("[Manhunt 2 Z-City] " .. tostring(seq) .. " was not found on the first try (" .. tostring(self:GetModel()) .. "), found on the second")
		end
	end

	if not id or id < 0 then
		return false
	end

	self:ResetSequence(id)
	self:SetCycle(0)
	self:SetPlaybackRate(1)

	return true
end

function ENT:Drive(rag)
	self.Rag = rag

	for i = 0, rag:GetPhysicsObjectCount() - 1 do
		local phys = rag:GetPhysicsObjectNum(i)

		if IsValid(phys) then
			phys:EnableMotion(not self.CRISP)
			phys:Wake()
			phys:SetDamping(0, 0)
		end
	end

	self:Pose(nil)
	self.Last = CurTime()
end

function ENT:Release()
	local rag = self.Rag

	if self.Released or not IsValid(rag) then
		return
	end

	self.Released = true

	for i = 0, rag:GetPhysicsObjectCount() - 1 do
		local phys = rag:GetPhysicsObjectNum(i)

		if IsValid(phys) then
			phys:EnableMotion(true)
			phys:Wake()

			local v = self.Vel[i]

			if v then
				if v:Length() > MAX_SPEED then
					v = v:GetNormalized() * MAX_SPEED
				end

				phys:SetVelocity(v)
			end
		end
	end
end

function ENT:OnRemove()
	self:Release()
end

function ENT:Pose(dt)
	local rag = self.Rag

	if not IsValid(rag) then
		return
	end

	if self.SetupBones then
		self:SetupBones()
	end

	local total, applied, lost = 0, 0, nil

	for i = 0, rag:GetPhysicsObjectCount() - 1 do
		local phys = rag:GetPhysicsObjectNum(i)

		if IsValid(phys) then
			total = total + 1

			if self.CRISP and not self.Released then
				if phys:IsMotionEnabled() then
					phys:EnableMotion(false)
				end

				phys:Wake()
			end

			local name = rag:GetBoneName(rag:TranslatePhysBoneToBone(i)) or ""
			local b = self:LookupBone(name)

			if b then
				local pos, ang = self:GetBonePosition(b)

				if pos then
					applied = applied + 1

					if dt and self.Prev[i] then
						self.Vel[i] = (pos - self.Prev[i]) / dt
					end

					self.Prev[i] = pos
					phys:SetPos(pos)
					phys:SetAngles(ang)
				end
			else
				lost = lost or name
			end
		end
	end

	if total > 0 and applied == 0 and not self.Told then
		self.Told = true
		print("[Manhunt 2 Z-City] the ragdoll (" .. tostring(rag:GetModel()) .. ") cannot follow the animation (" .. tostring(self:GetModel()) .. "): none of its " .. total .. " parts has a bone of that name in it, for example '" .. tostring(lost) .. "'")
	end

	self.Applied = applied
end

function ENT:Think()
	local rag = self.Rag

	if not IsValid(rag) then
		self:Remove()

		return
	end

	if not self.Checked then
		self.Checked = true

		local pel = self:LookupBone("ValveBiped.Bip01_Pelvis")
		local thigh = self:LookupBone("ValveBiped.Bip01_L_Thigh")

		if pel and thigh then
			local a, b = self:GetBonePosition(pel), self:GetBonePosition(thigh)

			if a and b and a:Distance(b) > 20 then
				print("[Manhunt 2 Z-City] the leg bones of " .. tostring(self:GetModel()) .. " are not calculated by the server: run compile_all.bat again (the animation models need the hitboxes of the new version).")
			end
		end
	end

	self:Pose(math.max(CurTime() - self.Last, 0.001))

	self.Last = CurTime()
	self:NextThink(CurTime())

	return true
end
