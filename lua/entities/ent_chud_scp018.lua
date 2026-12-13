-- SCP-018 ball thrown by weapon_scpsl_018 (Chudmorse). Same behaviour as the SCP:SL items addon's scp018_deployed:
-- every bounce speeds it up and hits harder, and it blows up on bounce 200. Works without the SEF addon,
-- and cleans itself up once it has stopped moving.
AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "SCP-018"
ENT.Author = "Aaron (Chudmorse port)"
ENT.Category = "SCP: SL"
ENT.Spawnable = false

ENT.Model = "models/weapons/sweps/scpsl/018/w_018.mdl"
ENT.BallCenter = Vector(-0.013, 2.185, 0.168) -- w_018's ball centre (its origin is off to the side)
ENT.BallRadius = 2.12 -- at model scale 1

function ENT:SetupDataTables()
	self:NetworkVar("Float", 0, "BallScale")
end

if SERVER then
	function ENT:Initialize()
		self:SetModel(self.Model)
		-- size set by the thrower (matches the ball that was in the hand); a sphere on the entity origin, with the
		-- model drawn so its ball sits on that origin
		local scale = math.Clamp(tonumber(self.BallScale) or 1, 0.2, 3)
		self:SetBallScale(scale)
		self:SetModelScale(scale, 0)
		local r = self.BallRadius * scale
		self:PhysicsInitSphere(r, "gmod_bouncy")
		self:SetCollisionBounds(Vector(-r, -r, -r), Vector(r, r, r))
		self:SetMoveType(MOVETYPE_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)

		local phys = self:GetPhysicsObject()
		if IsValid(phys) then
			phys:Wake()
			phys:SetMaterial("gmod_bouncy")
			phys:SetMass(10)
			phys:EnableMotion(true)
			phys:EnableDrag(false)
			phys:SetDamping(0, 0)
		end
		self.Bounces = 0
		self.LastMoving = CurTime()
		util.SpriteTrail(self, 0, color_white, true, 4, 0, 0.5, 1 / 4 * 0.5, "effects/beam001_white")
	end

	function ENT:PhysicsCollide(data, phys)
		self.Bounces = self.Bounces + 1
		local n = self.Bounces
		local attacker = IsValid(self.DamageDealer) and self.DamageDealer or self
		local hit = data.HitEntity

		if IsValid(hit) then
			local dmg = DamageInfo()
			dmg:SetDamage(2 * n)
			dmg:SetAttacker(attacker)
			dmg:SetInflictor(self)
			dmg:SetDamageType(DMG_CLUB)
			dmg:SetDamageForce(data.OurOldVelocity)
			dmg:SetDamagePosition(data.HitPos)
			hit:TakeDamageInfo(dmg)
			if (hit:IsPlayer() or hit:IsNPC()) and hit.ApplyEffect then hit:ApplyEffect("Hindered", 2, 100) end
		end

		local mul, sndName
		if n <= 10 then mul, sndName = 100, "scpsl_018_low"
		elseif n <= 30 then mul, sndName = 50, "scpsl_018_low"
		elseif n <= 84 then mul, sndName = 30, "scpsl_018_med"
		else mul, sndName = 20, "scpsl_018_high" end
		self:EmitSound(sndName)

		-- set the new speed after the physics step (changing velocity inside the collision callback is unsafe)
		local speed = mul * n
		timer.Simple(0, function()
			if not IsValid(self) or not IsValid(phys) then return end
			local v = phys:GetVelocity()
			if v:LengthSqr() < 1 then v = data.HitNormal * -1 end
			phys:SetVelocity(v:GetNormalized() * speed)
		end)

		if n >= 200 and not self.Exploded then
			self.Exploded = true
			timer.Simple(0, function()
				if not IsValid(self) then return end
				local explosion = ents.Create("env_explosion")
				explosion:SetPos(self:GetPos())
				explosion:SetOwner(attacker)
				explosion:Spawn()
				explosion:SetKeyValue("iMagnitude", "300")
				explosion:Fire("Explode", 0, 0)
				self:Remove()
			end)
		end
	end

	function ENT:Think()
		local phys = self:GetPhysicsObject()
		if IsValid(phys) and phys:GetVelocity():LengthSqr() > 400 then self.LastMoving = CurTime() end
		if CurTime() - self.LastMoving > 15 then self:Remove() return end
		self:NextThink(CurTime() + 1)
		return true
	end
else
	function ENT:Draw()
		local scale = self:GetBallScale()
		if scale <= 0 then scale = 1 end
		local ang = self:GetAngles()
		self:SetRenderOrigin(LocalToWorld(-self.BallCenter * scale, angle_zero, self:GetPos(), ang))
		self:SetupBones()
		self:DrawModel()
		self:SetRenderOrigin()
	end
end
