-- Water Balloons, ported to Chudmorse / Z-City TPIK (needs weapon_hg_bugbait from the gamemode).
-- Bugbait hands with a coloured balloon in them. You get a bag of balloons; each throw uses one.
-- Water balloons splash and put out fires (vFire too). Fire balloons (weapon_fireballoon) explode.
AddCSLuaFile()
SWEP.Base = "weapon_hg_bugbait"

local balloonModel = Model("models/maxofs2d/balloon_classic.mdl")

SWEP.PrintName = "Water Balloons"
SWEP.Author = "Sgt. Ownage"
SWEP.Instructions = "A bag of water balloons. They pop on impact and put out fires.\n\nHold LMB and release to throw.\nHold RMB and release to lob it underhand.\nR to pick a new colour."
SWEP.Category = "Weapons - Other"
SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Slot = 4
SWEP.SlotPos = 4

SWEP.WorldModel = balloonModel
SWEP.ENT = "ent_hg_waterballoon"
SWEP.timeToBoom = 5

-- in the hand (bugbait rig; tune with chud_tpik_wpos / wang / wscale)
SWEP.WorldModelReal = "models/mmod/weapons/c_bugbait.mdl"
SWEP.WorldModelExchange = balloonModel
SWEP.basebone = 39
SWEP.weaponPos = Vector(0, -0.5, -1.5)
SWEP.weaponAng = Angle(0, 0, 0)
SWEP.modelscale = 0.35
SWEP.setlh = false

SWEP.StartBalloons = 10   -- balloons in a fresh bag
SWEP.MaxBalloons = 20     -- picking up more bags stacks up to this
SWEP.ThrowCooldown = 1
SWEP.ColourChange = true  -- R cycles the colour
SWEP.FixedColour = nil    -- set to a Vector(0-1) to lock the colour

if CLIENT then
	SWEP.WepSelectIcon = Material("vgui/entities/weapon_waterballoon")
	SWEP.IconOverride = "vgui/entities/weapon_waterballoon"
	SWEP.BounceWeaponIcon = false
end

local function NextHue(v)
	local h = ColorToHSV(Color(v.x * 255, v.y * 255, v.z * 255))
	local c = HSVToColor((h + 20) % 360, 1, 1)
	return Vector(c.r / 255, c.g / 255, c.b / 255)
end

function SWEP:SetupDataTables()
	baseclass.Get("weapon_hg_bugbait").SetupDataTables(self)
	self:NetworkVar("Vector", 0, "BalloonColour")
	self:NetworkVar("Int", 0, "Balloons")
end

function SWEP:InitAdd()
	self.count = self.StartBalloons
	if SERVER then
		self:SetBalloons(self.count)
		self:SetBalloonColour(self.FixedColour or Vector(1, 0, 0))
	end
	self:PlayAnim("deploy")
end

-- picking up another bag adds its balloons
function SWEP:PickupFunc(ply)
	local wep = ply:GetWeapon(self:GetClass())
	if IsValid(wep) and wep ~= self and (wep.count or 0) < self.MaxBalloons then
		wep.count = math.min(wep.count + (self.count or 0), self.MaxBalloons)
		wep:SetBalloons(wep.count)
		self.count = 0
		self:Remove()
		return true
	end
	return false
end

local function StartThrow(self, anim)
	if self.ReadyToThrow or self.CoolDown > CurTime() then return end
	local owner = self:GetOwner()
	if not hg.CanUseLeftHand(owner) or not hg.CanUseRightHand(owner) then return end
	self.CoolDown = CurTime() + self.ThrowCooldown
	self:PlayAnim(anim)
	self.Thrower = owner
end
function SWEP:PrimaryAttack() StartThrow(self, "pullbackhigh") end
function SWEP:SecondaryAttack() StartThrow(self, "pullbacklow") end

-- the thrown balloon picks up the colour of the one in your hand
local pendingColour
local function DoThrow(self, force, posAdj, angAdj)
	pendingColour = self:GetBalloonColour()
	self:Throw(force, self.SpoonTime or CurTime(), true, posAdj, angAdj)
	pendingColour = nil
	self:GetOwner():EmitSound("weapons/slam/throw.wav", 60, math.random(110, 125))
	self.InThrowing = false
	self.ReadyToThrow = false
	self.IsLowThrow = false
	self.SpoonTime = false
	self.Spoon = true

	timer.Simple(0.35, function()
		if not IsValid(self) then return end
		self.count = (self.count or 1) - 1
		self:SetBalloons(self.count)
		if self.count < 1 then
			local owner = self:GetOwner()
			if IsValid(owner) and owner:IsPlayer() then owner:SelectWeapon("weapon_hands_sh") end
			self:Remove()
			return
		end
		if self.ColourChange and not self.FixedColour then
			self:SetBalloonColour(NextHue(self:GetBalloonColour()))
		end
		self:PlayAnim("deploy")
		self:SetShowGrenade(true)
	end)
end

SWEP.AnimList = {
	["deploy"] = { "draw", 0.6, false, false },
	["attack"] = { "throw", 0.6, false, false, function(self)
		if CLIENT then return end
		DoThrow(self, 1100, Vector(2, 4, 0), Angle(-40, 0, 0))
	end, 0.65 },
	["attack2"] = { "throw", 0.6, false, false, function(self)
		if CLIENT then return end
		DoThrow(self, 650, Vector(-2, 4, 0), Angle(40, 0, 0))
	end, 0.6 },
	["pullbackhigh"] = { "drawback", 0.2, false, false, function(self)
		self:SetShowPin(false)
		self.ReadyToThrow = true
	end, 0.8 },
	["pullbacklow"] = { "drawback", 0.2, false, false, function(self)
		self:SetShowPin(false)
		self.IsLowThrow = true
		self.ReadyToThrow = true
	end, 0.8 },
	["idle"] = { "idle01", 1, true, false },
	["special"] = { "squeeze", 1, false, false },
}

-- R: new colour (squeeze animation, little rubbery squeak)
function SWEP:Reload()
	if not self.ColourChange or self.FixedColour then return end
	local time = CurTime()
	if (self.SqueezeCD or 0) > time or self.ReadyToThrow then return end
	self.SqueezeCD = time + 0.6
	self:PlayAnim("special", 0.6)
	if SERVER then
		self:SetBalloonColour(NextHue(self:GetBalloonColour()))
		self:EmitSound("garrysmod/balloon_pop_cute.wav", 50, 180, 0.3)
	end
end

if CLIENT then
	local base = baseclass.Get("weapon_hg_bugbait")

	function SWEP:DrawWorldModel2(...)
		local c = self:GetBalloonColour()
		render.SetColorModulation(c.x, c.y, c.z)
		local ok, err = pcall(base.DrawWorldModel2, self, ...)
		render.SetColorModulation(1, 1, 1)
		if not ok then ErrorNoHalt(err) end
	end

	function SWEP:DrawHUD()
		base.DrawHUD(self)
		draw.SimpleTextOutlined("Balloons: " .. self:GetBalloons(), "DermaDefaultBold", ScrW() * 0.5, ScrH() * 0.92,
			color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
	end
end

-- ---------------------------------------------------------------------------
-- Thrown balloons (registered here so they exist as soon as this weapon loads)
-- ---------------------------------------------------------------------------
-- splash you can actually see (the stock "watersplash" effect only shows on water surfaces)
if CLIENT then
	local EFFECT = {}
	function EFFECT:Init(data)
		local pos = data:GetOrigin()
		local col = data:GetStart() -- balloon colour 0-1
		local fire = data:GetFlags() == 1
		local em = ParticleEmitter(pos)
		if not em then return end
		for i = 1, (fire and 10 or 40) do
			local p = em:Add(fire and "particles/smokey" or "effects/splash2", pos + VectorRand() * 4)
			if p then
				local dir = VectorRand()
				dir.z = math.abs(dir.z) * 0.8
				p:SetVelocity(dir * math.Rand(120, 280))
				p:SetGravity(Vector(0, 0, -600))
				p:SetDieTime(math.Rand(0.4, 0.9))
				p:SetStartAlpha(220)
				p:SetEndAlpha(0)
				p:SetStartSize(math.Rand(3, 6))
				p:SetEndSize(math.Rand(8, 14))
				p:SetRoll(math.Rand(0, 360))
				p:SetCollide(true)
				p:SetBounce(0.2)
				local w = 0.6
				p:SetColor(150 + 105 * col.x * (1 - w), 190 + 65 * col.y * (1 - w), 255)
			end
		end
		for i = 1, 6 do -- bits of rubber
			local p = em:Add("effects/fleck_cement" .. math.random(1, 2), pos)
			if p then
				p:SetVelocity(VectorRand() * 150)
				p:SetGravity(Vector(0, 0, -600))
				p:SetDieTime(1)
				p:SetStartAlpha(255)
				p:SetEndAlpha(0)
				p:SetStartSize(1.5)
				p:SetEndSize(1)
				p:SetCollide(true)
				p:SetColor(col.x * 255, col.y * 255, col.z * 255)
			end
		end
		em:Finish()
	end
	function EFFECT:Think() return false end
	function EFFECT:Render() end
	effects.Register(EFFECT, "chud_balloon_splash")
end

local function BalloonBase()
	local ENT = {}
	ENT.Type = "anim"
	ENT.Base = "base_anim"
	ENT.Category = "ZCity Other"
	ENT.Spawnable = false
	ENT.DoNotDuplicate = true
	ENT.DisableDuplicator = true

	if CLIENT then
		function ENT:Draw() self:DrawModel() end
	end

	if SERVER then
		function ENT:Initialize()
			self:SetModel(balloonModel)
			self:PhysicsInit(SOLID_VPHYSICS)
			self:SetMoveType(MOVETYPE_VPHYSICS)
			self:SetSolid(SOLID_VPHYSICS)
			self:SetModelScale(0.5, 0)
			self:Activate()
			self:DrawShadow(true)
			local c = pendingColour or self.DefaultColour or Vector(1, 0, 0)
			self:SetColor(Color(c.x * 255, c.y * 255, c.z * 255, 255))
			local phys = self:GetPhysicsObject()
			if IsValid(phys) then
				phys:SetMass(2)
				phys:SetBuoyancyRatio(0.03)
				phys:Wake()
				phys:AddAngleVelocity(VectorRand() * 150)
			end

			-- the grenade throw code makes it pass through players for a moment; undo that
			timer.Simple(0.2, function()
				if IsValid(self) then self:SetCollisionGroup(COLLISION_GROUP_NONE) end
			end)
			self.lastPos = self:GetPos()
			self.thrownAt = CurTime()
		end

		function ENT:PhysicsCollide(data)
			self:Pop(data, data.HitEntity)
		end

		-- swept check every tick so fast balloons don't skip through people
		function ENT:Think()
			if self.popped then return end
			local pos = self:GetPos()
			local owner = self:GetOwner()
			local tr = util.TraceHull({
				start = self.lastPos or pos,
				endpos = pos,
				mins = Vector(-5, -5, -5),
				maxs = Vector(5, 5, 5),
				filter = function(ent)
					if ent == self then return false end
					if CurTime() - (self.thrownAt or 0) < 0.3 and (ent == owner or (IsValid(owner) and ent == owner.FakeRagdoll)) then return false end
					return ent:IsPlayer() or ent:IsNPC() or ent:GetClass() == "prop_ragdoll"
				end,
			})
			self.lastPos = pos
			if tr.Hit and IsValid(tr.Entity) then
				self:Pop({HitPos = tr.HitPos, HitNormal = tr.HitNormal}, tr.Entity)
				return
			end
			self:NextThink(CurTime())
			return true
		end

		function ENT:OnTakeDamage() self:Pop() end

		function ENT:Pop(data, hitEnt)
			if self.popped then return end
			self.popped = true
			local pos = self:GetPos()
			local c = self:GetColor()
			local eff = EffectData()
			eff:SetOrigin(pos)
			eff:SetStart(Vector(c.r / 255, c.g / 255, c.b / 255))
			eff:SetFlags(self.IsFire and 1 or 0)
			util.Effect("chud_balloon_splash", eff, true, true)
			if IsValid(hitEnt) and self.HitPerson then self:HitPerson(hitEnt) end
			self:Burst(pos, data)
			sound.Play("garrysmod/balloon_pop_cute.wav", pos, 75, math.random(95, 110))
			if hg and hg.EmitAISound then hg.EmitAISound(pos, 256, 8, 128) end
			timer.Simple(0, function() if IsValid(self) then self:Remove() end end)
		end
	end
	return ENT
end

do
	local ENT = BalloonBase()
	ENT.PrintName = "Water Balloon"
	if SERVER then
		function ENT:HitPerson(ent)
			local ply = ent:IsPlayer() and ent or (hg and hg.RagdollOwner and hg.RagdollOwner(ent))
			local vel = self:GetVelocity()
			if IsValid(ply) and ply:IsPlayer() then
				ply:ViewPunch(Angle(math.Rand(-6, -3), math.Rand(-4, 4), math.Rand(-4, 4)))
				ply:ScreenFade(SCREENFADE.IN, Color(140, 180, 255, 110), 0.8, 0)
				ply:SetVelocity(vel:GetNormalized() * 60)
				if ply:IsOnFire() then ply:Extinguish() end
				ply:EmitSound("player/pl_wade" .. math.random(1, 4) .. ".wav", 70)
			end
			local phys = ent:GetPhysicsObject()
			if ent:GetClass() == "prop_ragdoll" and IsValid(phys) then phys:ApplyForceCenter(vel * 2) end
			if ent:IsOnFire() then ent:Extinguish() end
		end

		function ENT:Burst(pos, data)
			-- the big HL2 water burst (what the original addon used)
			local splash = EffectData()
			splash:SetOrigin(pos)
			splash:SetNormal(Vector(0, 0, 1))
			splash:SetScale(12)
			splash:SetFlags(0)
			util.Effect("watersplash", splash, true, true)
			sound.Play("ambient/water/water_splash" .. math.random(1, 3) .. ".wav", pos, 70, math.random(100, 115))
			if data then util.Decal("BeerSplash", data.HitPos + data.HitNormal, data.HitPos - data.HitNormal) end

			for _, ent in ipairs(ents.FindInSphere(pos, 100)) do
				if IsValid(ent) then
					local cls = ent:GetClass()
					if ent:IsOnFire() then ent:Extinguish() end
					if cls == "env_fire" then
						ent:Fire("Extinguish")
					elseif cls == "vfire" then
						ent.life = (ent.life or 0) - 15
						if ent.life < 2 then ent:Remove() end
					elseif cls == "npc_manhack" or cls == "npc_cscanner" or cls == "npc_clawscanner"
						or cls == "npc_rollermine" or cls == "npc_turret_floor" or cls == "npc_combine_camera" then
						local sparks = EffectData()
						sparks:SetOrigin(ent:GetPos())
						util.Effect("ManhackSparks", sparks)
						ent:EmitSound("ambient/energy/zap1.wav", 60)
						ent:TakeDamage(25, ent, ent)
					end
				end
			end
		end
	end
	scripted_ents.Register(ENT, "ent_hg_waterballoon")
end

do
	local ENT = BalloonBase()
	ENT.PrintName = "Fire Balloon"
	ENT.IsFire = true
	ENT.DefaultColour = Vector(0.05, 0.05, 0.05)
	if SERVER then
		function ENT:Burst(pos, data)
			local eff = EffectData()
			eff:SetOrigin(pos)
			util.Effect("Explosion", eff)
			local owner = IsValid(self:GetOwner()) and self:GetOwner() or self
			util.BlastDamage(self, owner, pos, 250, 100)
			for _, ent in ipairs(ents.FindInSphere(pos, 250)) do
				if IsValid(ent) and ent ~= self and not ent:IsWeapon() and not ent:IsWorld() then
					ent:Ignite(10, 0)
				end
			end
		end
	end
	scripted_ents.Register(ENT, "ent_hg_fireballoon")
end
