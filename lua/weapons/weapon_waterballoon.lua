-- Water Balloons, ported to Chudmorse / Z-City TPIK (needs weapon_hg_bugbait from the gamemode).
-- Bugbait hands with a coloured balloon in them. You get a bag of balloons; each throw uses one.
-- Water balloons splash and put out fires (vFire too). Fire balloons (weapon_fireballoon) explode.
-- Gas balloons (weapon_gasballoon) splash fuel that catches fire, no explosion; you fill them at gas props.
AddCSLuaFile()
SWEP.Base = "weapon_hg_bugbait"

local balloonModel = Model("models/maxofs2d/balloon_classic.mdl")

SWEP.PrintName = "Water Balloons"
SWEP.Author = "Sgt. Ownage"
SWEP.Instructions = "A bag of water balloons. They pop on impact and put out fires.\n\nHold LMB and release to throw.\nHold RMB and release to lob it underhand.\nR to pick a new colour.\nAim at a gas can or propane tank and hold R to fill them with gas (turns them into gas balloons)."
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
SWEP.CanGasFill = true    -- hold R on a gas prop to turn these into fire balloons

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
	self:NetworkVar("Float", 0, "GasFill")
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
	if self.CanGasFill and self:GasTarget() then return end -- holding R on a gas prop fills instead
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

-- ---------------------------------------------------------------------------
-- Filling with gas: aim at a gas prop and hold R. Every water balloon you're carrying becomes a gas
-- balloon (as many as fit in your gas balloon bag; any left over stay water balloons).
-- ---------------------------------------------------------------------------
ChudGasProps = ChudGasProps or {
	"gascan", "gas_can", "propane", "butane", "canister", "gaspump", "gas_pump", "gastank", "gas_tank",
}
function ChudIsGasProp(ent)
	if not IsValid(ent) or ent:IsPlayer() or ent:IsNPC() or ent:IsWeapon() then return false end
	local model = string.lower(ent:GetModel() or "")
	if model == "" then return false end
	for _, word in ipairs(ChudGasProps) do
		if string.find(model, word, 1, true) then return true end
	end
	return false
end

local GAS_RANGE = 90
local GAS_TIME = 2
local FIRE_CLASS = "weapon_gasballoon"

function SWEP:GasTarget()
	local owner = self:GetOwner()
	if not IsValid(owner) or not owner:IsPlayer() or not owner:Alive() then return end
	if IsValid(owner.FakeRagdoll) or IsValid(owner:GetNWEntity("FakeRagdoll")) then return end
	if self.ReadyToThrow or self.InThrowing then return end
	local eye = owner:EyePos()
	local tr = util.TraceLine({ start = eye, endpos = eye + owner:GetAimVector() * GAS_RANGE, filter = { owner, self } })
	if ChudIsGasProp(tr.Entity) then return tr.Entity end
end

-- how many gas balloons you'd get right now
function SWEP:GasYield()
	local have = self:GetBalloons()
	local stored = weapons.GetStored(FIRE_CLASS)
	local max = stored and stored.MaxBalloons or have
	local owner = self:GetOwner()
	local fire = IsValid(owner) and owner:GetWeapon(FIRE_CLASS)
	local already = IsValid(fire) and (fire.GetBalloons and fire:GetBalloons() or fire.count or 0) or 0
	return math.max(0, math.min(have, max - already)), already
end

if SERVER then
	local function StopHiss(self)
		if self.GasHiss then self.GasHiss:Stop() self.GasHiss = nil end
	end

	function SWEP:GasConvert(prop)
		local owner = self:GetOwner()
		local give = self:GasYield()
		if give < 1 then
			owner:EmitSound("buttons/button10.wav", 60)
			if owner.ChatPrint then owner:ChatPrint("Your gas balloon bag is full.") end
			return
		end
		local fire = owner:GetWeapon(FIRE_CLASS)
		if IsValid(fire) then
			fire.count = (fire.count or 0) + give
		else
			fire = owner:Give(FIRE_CLASS)
			if not IsValid(fire) then return end
			fire.count = give
		end
		fire:SetBalloons(fire.count)
		prop:EmitSound("ambient/gas/steam2.wav", 70, math.random(95, 110))
		owner:EmitSound("garrysmod/balloon_pop_cute.wav", 55, 70, 0.4)

		self.count = (self.count or 0) - give
		self:SetBalloons(math.max(0, self.count))
		if self.count < 1 then
			owner:SelectWeapon(FIRE_CLASS)
			self:Remove()
		end
	end

	function SWEP:GasThink()
		local owner = self:GetOwner()
		local target = IsValid(owner) and owner:IsPlayer() and owner:KeyDown(IN_RELOAD) and self:GasTarget()
		if not target or target ~= self.GasProp then
			self.GasProp, self.GasStart = target or nil, target and CurTime() or nil
			if not target then
				StopHiss(self)
				if self:GetGasFill() ~= 0 then self:SetGasFill(0) end
				return
			end
		end
		if not self.GasHiss then
			self.GasHiss = CreateSound(target, "ambient/gas/cannister_loop.wav")
			self.GasHiss:PlayEx(0.5, 130)
		end
		local k = math.Clamp((CurTime() - self.GasStart) / GAS_TIME, 0, 1)
		self:SetGasFill(k)
		if k >= 1 then
			StopHiss(self)
			self.GasProp, self.GasStart = nil, nil
			self:SetGasFill(0)
			self.SqueezeCD = CurTime() + 1
			self:GasConvert(target)
		end
	end

	function SWEP:OnRemove() StopHiss(self) end
	local base = baseclass.Get("weapon_hg_bugbait")
	function SWEP:Holster(...)
		StopHiss(self)
		self.GasProp, self.GasStart = nil, nil
		self:SetGasFill(0)
		return base.Holster(self, ...)
	end
end

function SWEP:ThinkAdd()
	local base = baseclass.Get("weapon_hg_bugbait")
	if base.ThinkAdd then base.ThinkAdd(self) end
	if SERVER and self.CanGasFill then self:GasThink() end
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

		if not self.CanGasFill or not self:GasTarget() then return end
		local give, already = self:GasYield()
		local key = string.upper(input.LookupBinding("+reload") or "r")
		local text = give > 0 and string.format("Hold %s: fill with gas  (%d water -> %d gas balloon%s)", key, give, give, give == 1 and "" or "s")
			or "Your gas balloon bag is full"
		local x, y = ScrW() * 0.5, ScrH() * 0.62
		draw.SimpleTextOutlined(text, "DermaDefaultBold", x, y, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
		local k = self:GetGasFill()
		if k > 0 then
			surface.SetDrawColor(0, 0, 0, 180)
			surface.DrawRect(x - 101, y + 11, 202, 8)
			surface.SetDrawColor(255, 140, 40, 255)
			surface.DrawRect(x - 100, y + 12, 200 * k, 6)
		end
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
		local fuel = data:GetFlags() == 2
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
				if fuel then
					p:SetColor(255, math.random(140, 190), 40)
				else
					local w = 0.6
					p:SetColor(150 + 105 * col.x * (1 - w), 190 + 65 * col.y * (1 - w), 255)
				end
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
			eff:SetFlags(self.IsFire and 1 or self.IsFuel and 2 or 0)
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

-- Gas balloon: splashes fuel that catches fire. No explosion, no blast damage.
do
	local ENT = BalloonBase()
	ENT.PrintName = "Gas Balloon"
	ENT.IsFuel = true
	ENT.DefaultColour = Vector(1, 0.6, 0.1)
	local IGNITE_RADIUS = 130
	local BURN_TIME = 8
	local FLAMES = 4

	if SERVER then
		function ENT:HitPerson(ent)
			ent:Ignite(BURN_TIME, 0)
			local ply = ent:IsPlayer() and ent or (hg and hg.RagdollOwner and hg.RagdollOwner(ent))
			if IsValid(ply) and ply:IsPlayer() then
				ply:Ignite(BURN_TIME, 0)
				ply:ViewPunch(Angle(math.Rand(-6, -3), math.Rand(-4, 4), math.Rand(-4, 4)))
				ply:ScreenFade(SCREENFADE.IN, Color(255, 150, 40, 120), 0.8, 0)
			end
		end

		-- a patch of burning fuel on the floor
		local function Flame(pos, owner)
			local tr = util.TraceLine({ start = pos + Vector(0, 0, 16), endpos = pos - Vector(0, 0, 120), mask = MASK_SOLID_BRUSHONLY })
			if not tr.Hit then return end
			if CreateVFire then -- vFire installed
				CreateVFire(game.GetWorld(), tr.HitPos, tr.HitNormal, 25, owner)
				return
			end
			local fire = ents.Create("env_fire")
			if not IsValid(fire) then return end
			fire:SetPos(tr.HitPos)
			fire:SetKeyValue("health", tostring(BURN_TIME))
			fire:SetKeyValue("firesize", tostring(math.random(40, 64)))
			fire:SetKeyValue("fireattack", "1")
			fire:SetKeyValue("damagescale", "1")
			fire:SetKeyValue("spawnflags", "140") -- start on, start full, delete when out
			fire:Spawn()
			fire:Activate()
			fire:Fire("StartFire")
			if IsValid(owner) then fire:SetOwner(owner) end
			SafeRemoveEntityDelayed(fire, BURN_TIME + 2)
		end

		function ENT:Burst(pos, data)
			sound.Play("ambient/fire/ignite.wav", pos, 75, math.random(95, 110))
			sound.Play("ambient/water/water_splash" .. math.random(1, 3) .. ".wav", pos, 65, math.random(80, 95))
			if data then util.Decal("BeerSplash", data.HitPos + data.HitNormal, data.HitPos - data.HitNormal) end
			local owner = self:GetOwner()
			Flame(pos, owner)
			for i = 2, FLAMES do
				local a = math.rad(i * (360 / (FLAMES - 1)) + math.random(-20, 20))
				Flame(pos + Vector(math.cos(a), math.sin(a), 0) * math.random(30, 60), owner)
			end
			for _, ent in ipairs(ents.FindInSphere(pos, IGNITE_RADIUS)) do
				if IsValid(ent) and ent ~= self and not ent:IsWeapon() and not ent:IsWorld()
					and (ent:IsPlayer() or ent:IsNPC() or ent:GetClass() == "prop_ragdoll" or IsValid(ent:GetPhysicsObject())) then
					ent:Ignite(BURN_TIME, 0)
				end
			end
		end
	end
	scripted_ents.Register(ENT, "ent_hg_gasballoon")
end
