-- Zeus x27: the taser with the SLUGCAT's trigger and magazine (352525 rounds, full auto).
-- Everything else (model, how it's held, stun, ragdoll, wires, shaking) is the X26 taser's, inherited from weapon_taser.
SWEP.Base = "weapon_taser"
SWEP.Spawnable = true
SWEP.AdminOnly = true
SWEP.PrintName = "Zeus x27"
SWEP.Author = "chudmorse"
SWEP.Instructions = "A taser that never runs dry. Hold the trigger to keep them on the floor. Hold it long enough and there won't be anything left."
SWEP.Category = "Weapons - Other"

SWEP.WepSelectIcon2 = Material("vgui/wep_chud_zeus.png")
SWEP.IconOverride = "vgui/wep_chud_zeus.png"

-- SLUGCAT magazine and trigger.
SWEP.Primary.ClipSize = 352525
SWEP.Primary.DefaultClip = 352525
SWEP.Primary.Automatic = true
SWEP.Primary.Wait = 0.01
SWEP.norecoil = true

if CLIENT then
	hook.Remove("PostDrawOpaqueRenderables", "ChudZeusModel") -- the old CS:GO model overlay
end

-- Server ------------------------------------------------------------------------------------------

-- How long before the current shock runs out the trigger can start a fresh one.
local RETASE_WINDOW = 0.5

local Tase
if SERVER then

-- Shocked this long without a real break, they're gone.
local disintegrateAfter = CreateConVar("zb_zeus_disintegrate_time", "30", FCVAR_ARCHIVE, "Zeus x27: seconds of shock (without a 10 s break) before the target disintegrates", 5, 600)
local SHOCK_BREAK = 10

local function Disintegrate(victim, ent)
	timer.Remove("Tasering" .. ent:EntIndex())
	victim.ChudZeusTotal, victim.ChudZeusUntil = nil, nil

	local body = ent
	if victim:IsPlayer() then
		body = IsValid(victim.FakeRagdoll) and victim.FakeRagdoll or ent
		if victim:Alive() then victim:Kill() end
	end

	timer.Simple(0, function()
		local target = body
		if not IsValid(target) or target:IsPlayer() then
			target = IsValid(victim) and victim:IsPlayer() and (IsValid(victim.FakeRagdoll) and victim.FakeRagdoll or victim:GetRagdollEntity()) or nil
		end
		if not IsValid(target) then return end

		local name = "chud_zeus_dissolve" .. target:EntIndex()
		target:SetName(name)
		local dissolver = ents.Create("env_entity_dissolver")
		if not IsValid(dissolver) then return end
		dissolver:SetKeyValue("dissolvetype", "0")
		dissolver:SetKeyValue("magnitude", "0")
		dissolver:SetPos(target:GetPos())
		dissolver:Spawn()
		dissolver:Fire("Dissolve", name, 0)
		dissolver:Fire("Kill", "", 0.2)
		target:EmitSound("ambient/energy/zap" .. math.random(1, 3) .. ".wav", 90)
	end)
end

function Tase(self, owner, ent, tr)
	local ply = ent
	if ent:IsRagdoll() then ply = hg.RagdollOwner(ent) or ent end

	local drugged = ply.organism and (ply.organism.analgesia or 0) > 0.5
	local time = math.random(5, 7) * (drugged and 0.2 or 1)

	-- Running total of shock on this target; a real break resets it.
	local now = CurTime()
	if now > (ply.ChudZeusUntil or 0) + SHOCK_BREAK then ply.ChudZeusTotal = 0 end
	ply.ChudZeusTotal = (ply.ChudZeusTotal or 0) + time
	ply.ChudZeusUntil = now + time
	if ply.ChudZeusTotal > disintegrateAfter:GetFloat() then
		Disintegrate(ply, ent)
		return
	end

	local d = DamageInfo()
	d:SetDamage(5)
	d:SetAttacker(owner)
	d:SetInflictor(self)
	d:SetDamageType(DMG_SLASH)
	d:SetDamagePosition(tr.HitPos)
	d:SetDamageForce(tr.Normal * 50)
	ent:TakeDamageInfo(d)

	if ply.InVehicle and ply:InVehicle() then ply:ExitVehicle() end

	hg.StunPlayer(ply, time + 3 * (drugged and 0.2 or 1))
	if IsValid(ply) and ply:IsPlayer() and ply:Alive() and ply.organism then
		ply.organism.tasered = now + time
	end

	ent:EmitSound("tazer.wav")
	local ragdoll = (IsValid(ply) and ply:IsPlayer() and ply:Alive()) and ply.FakeRagdoll or ent

	timer.Simple(0.1, function()
		if not IsValid(ent) or not IsValid(self) or not IsValid(self:GetWM()) then return end
		local char = hg.GetCurrentCharacter(ent)
		for i = 0, 1 do
			local phys = char:GetPhysicsObjectNum(tr.PhysicsBone or 0)
			local localpos = WorldToLocal(tr.HitPos + tr.Normal * 5, angle_zero, IsValid(phys) and phys:GetPos() or char:GetPos(), IsValid(phys) and phys:GetAngles() or angle_zero)
			local lpos2 = WorldToLocal(tr.StartPos, angle_zero, self:GetWM():GetPos(), self:GetWM():GetAngles())
			local cons = constraint.CreateKeyframeRope(tr.HitPos, 0.1, "cable/cable2", nil, char, localpos + VectorRand(-0.5, 0.5), tr.PhysicsBone, self:GetWM(), lpos2, 0, {
				["Slack"] = 200 - char:GetPos():Distance(self:GetPos()),
				["Collide"] = 1,
			})
			-- A full-auto taser would leave a pile of wires; drop each pair once its shock is over.
			timer.Simple(time + 1, function()
				if IsValid(cons) then cons:Remove() end
			end)
		end
	end)

	local i = 1
	local max = math.Round(time * 80)
	timer.Create("Tasering" .. ent:EntIndex(), 0.01, max, function()
		i = i + 1
		if not IsValid(ragdoll) or not ragdoll.organism then return end

		if IsValid(self) and IsValid(self:GetWM()) and IsValid(owner) and owner:GetActiveWeapon() ~= self then
			self:GetWM():SetPos(owner:HasWeapon(self:GetClass()) and owner:EyePos() or self:GetPos())
			self:GetWM():SetAngles(owner:HasWeapon(self:GetClass()) and owner:EyeAngles() or self:GetAngles())
		end

		local spine2 = ragdoll:GetPhysicsObjectNum(ragdoll:TranslateBoneToPhysBone(ragdoll:LookupBone("ValveBiped.Bip01_Spine2") or 0))
		if IsValid(spine2) then
			local ang = spine2:GetAngles()
			ang:Add(AngleRand(-5, 5))
			ang:RotateAroundAxis(ang:Up(), 180)
			local mul = 1000 * ragdoll.organism.pulse / 70
			for _, bone in ipairs({2, 3, 4, 5, 6, 7, 8, 9, 11, 12}) do
				hg.ShadowControl(ragdoll, bone, 0.001, ang, mul, 50, vector_origin, 0, 0)
			end
		end

		if IsValid(ent) and ent:IsPlayer() and ent.organism then
			ent.organism.avgpain = ent.organism.avgpain + 0.02
			if math.random(10000) == 1 then ent.organism.heartstop = not ent.organism.heartstop end
		end

		if i == max then
			if IsValid(ragdoll) then ragdoll:StopSound("tazer.wav") end
			if IsValid(ent) then ent:StopSound("tazer.wav") end
		end
	end)
end
end

function SWEP:Shoot(override)
	if not self:CanPrimaryAttack() then return false end
	if not self:CanUse() then return false end
	if self:Clip1() == 0 then return end
	local primary = self.Primary
	if not self.drawBullet then
		self.LastPrimaryDryFire = CurTime()
		self:PrimaryShootEmpty()
		primary.Automatic = false
		return false
	end

	local owner = self:GetOwner()
	local _, pos, ang = self:GetTrace(true)

	if primary.Next > CurTime() then return false end
	if (primary.NextFire or 0) > CurTime() then return false end
	primary.Next = CurTime() + primary.Wait
	self:SetLastShootTime(CurTime())
	primary.Automatic = true

	self:TakePrimaryAmmo(1)
	self:EmitShoot()
	self:PrimarySpread()
	if not SERVER then return end

	local isPly = owner:IsPlayer()
	if isPly then owner:LagCompensation(true) else primary.Wait = 0.5 end
	local tr = util.TraceLine({
		start = pos,
		endpos = pos + ang:Forward() * 220,
		filter = isPly and {self} or {self, owner},
		mask = MASK_SHOT
	})
	if isPly then owner:LagCompensation(false) end

	local ent = tr.Entity
	if not IsValid(ent) or (not ent:IsPlayer() and not ent:IsRagdoll()) then return end
	if IsValid(ent.FakeRagdoll) then return end

	-- Holding the trigger keeps the shock going without stacking damage and wires every 0.01 s.
	local ply = ent:IsRagdoll() and (hg.RagdollOwner(ent) or ent) or ent
	local org = ply.organism
	if org and org.tasered and org.tasered > CurTime() + RETASE_WINDOW then return end
	if (ent.ChudZeusNext or 0) > CurTime() then return end
	ent.ChudZeusNext = CurTime() + RETASE_WINDOW

	Tase(self, owner, ent, tr)
end
