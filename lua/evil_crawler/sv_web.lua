-- Chudmorse: silk cocoons. The crawler wraps a catch (Web.Begin/Wrap/Bind), hauls it up to the
-- ceiling (Web.Hoist) and leaves it hanging (Web.Hang). Whoever's inside can tear out by mashing
-- jump; anyone else can hold use on it, or shoot or burn the silk, to cut it down.
EvilCrawler = EvilCrawler or {}
local Web = EvilCrawler.Web or {}
EvilCrawler.Web = Web
local Victim = EvilCrawler.Victim

Web.cocoons = Web.cocoons or {}

local CEILING_RANGE = 900
local CEILING_MIN = 100
local CEILING_TRIES = { 0, 120, 240 }
local HANG_DROP = 34
local HOIST_SPEED = 260
local HOIST_CLOSE = 14
local WEB_HP = 35
local PRESS_RATE = 7
local PRESS_BURST = 3
local FREE_DECAY = 0.025
local BIND_PULL = 5
local CRY_GAP = { 4, 9 }
local SWAY_GAP = { 1.5, 4 }

local WRAP_SOUNDS = {
	"npc/barnacle/barnacle_tongue_pull1.wav",
	"npc/barnacle/barnacle_tongue_pull2.wav",
	"npc/barnacle/barnacle_tongue_pull3.wav",
}
local SHOOT_SOUND = "npc/barnacle/barnacle_bark1.wav"
local CREAK_SOUNDS = {
	"physics/cardboard/cardboard_box_impact_soft1.wav",
	"physics/cardboard/cardboard_box_impact_soft3.wav",
	"physics/cardboard/cardboard_box_impact_soft5.wav",
}
local TEAR_SOUNDS = { "physics/cardboard/cardboard_box_break1.wav", "physics/cardboard/cardboard_box_break3.wav" }

local BINDS = {
	{ "ValveBiped.Bip01_L_Hand", "ValveBiped.Bip01_Pelvis" },
	{ "ValveBiped.Bip01_R_Hand", "ValveBiped.Bip01_Pelvis" },
	{ "ValveBiped.Bip01_L_UpperArm", "ValveBiped.Bip01_Spine2" },
	{ "ValveBiped.Bip01_R_UpperArm", "ValveBiped.Bip01_Spine2" },
	{ "ValveBiped.Bip01_Head1", "ValveBiped.Bip01_Spine2" },
	{ "ValveBiped.Bip01_L_Thigh", "ValveBiped.Bip01_R_Thigh" },
	{ "ValveBiped.Bip01_L_Calf", "ValveBiped.Bip01_R_Calf" },
	{ "ValveBiped.Bip01_L_Foot", "ValveBiped.Bip01_R_Foot" },
}

local function PhysIndex(rag, name)
	local b = rag:LookupBone(name)
	local i = b and rag:TranslateBoneToPhysBone(b) or -1
	if i < 0 or i >= rag:GetPhysicsObjectCount() then return end
	return i
end

local function Phys(rag, name)
	local i = PhysIndex(rag, name)
	local phys = i and rag:GetPhysicsObjectNum(i)
	return IsValid(phys) and phys or nil
end

local function Feet(rag)
	local out, seen = {}, {}
	for _, name in ipairs({ "ValveBiped.Bip01_L_Foot", "ValveBiped.Bip01_R_Foot", "ValveBiped.Bip01_L_Calf", "ValveBiped.Bip01_R_Calf" }) do
		local i = PhysIndex(rag, name)
		if i and not seen[i] then
			seen[i] = true
			out[#out + 1] = i
			if #out == 2 then break end
		end
	end
	if #out == 0 then out[1] = 0 end
	return out
end

local function Owner(rag)
	local owner = rag.EvilCrawlerOwner
	return IsValid(owner) and owner or nil
end

local function Pull(phys, target, k)
	local p = phys:GetPos()
	phys:SetVelocity(LerpVector(0.35, phys:GetVelocity(), (target - p) * BIND_PULL * k))
end

local function Puff(pos, n)
	local fx = EffectData()
	fx:SetOrigin(pos)
	fx:SetScale(n or 1)
	util.Effect("WheelDust", fx)
end

-- A world ceiling over (or near) pos, high enough to hang someone from.
function Web.Ceiling(pos, quick)
	local up = Vector(0, 0, 1)
	for _, r in ipairs(CEILING_TRIES) do
		local n = r == 0 and 1 or 8
		for i = 1, n do
			local a = math.rad(i * 45)
			local start = pos + up * 8 + Vector(math.cos(a) * r, math.sin(a) * r, 0)
			local clear = r == 0 or not util.TraceLine({ start = pos + up * 8, endpos = start, mask = MASK_SOLID_BRUSHONLY }).Hit
			if clear then
				local tr = util.TraceLine({ start = start, endpos = start + up * CEILING_RANGE, mask = MASK_SOLID_BRUSHONLY })
				if tr.Hit and tr.HitWorld and not tr.HitSky and tr.HitNormal.z < -0.7 then
					local floor = util.TraceLine({ start = start, endpos = start - up * 300, mask = MASK_SOLID_BRUSHONLY })
					if tr.HitPos.z - floor.HitPos.z >= CEILING_MIN then return tr.HitPos - up * 2 end
				end
			end
		end
		if quick then return end
	end
end

function Web.Begin(rag, by)
	rag.EvilWebbing = by
	rag.EvilWebSound = 0
	rag:SetNW2Float(Web.PROGRESS_VAR, 0.02)
	local owner = Owner(rag)
	rag:SetNW2Entity(Web.OWNER_VAR, owner and owner:IsPlayer() and owner or NULL)
end

-- Called every tick while it spins silk round the body; k runs 0..1.
function Web.Wrap(rag, k, by)
	rag:SetNW2Float(Web.PROGRESS_VAR, math.max(0.02, k))
	local now = CurTime()
	if now >= (rag.EvilWebSound or 0) then
		rag.EvilWebSound = now + math.Rand(0.35, 0.7)
		sound.Play(WRAP_SOUNDS[math.random(#WRAP_SOUNDS)], rag:GetPos(), 65, math.random(130, 165), 0.6)
	end
	-- Turn it over and over as it wraps, and draw the limbs in against the body.
	local chest, pelvis = Phys(rag, "ValveBiped.Bip01_Spine2"), Phys(rag, "ValveBiped.Bip01_Pelvis")
	if not (chest and pelvis) then return end
	local axis = (chest:GetPos() - pelvis:GetPos()):GetNormalized()
	chest:AddAngleVelocity(chest:WorldToLocalVector(axis) * 160 - chest:GetAngleVelocity() * 0.1)
	local bind = math.Clamp((k - 0.15) / 0.6, 0, 1)
	if bind <= 0 then return end
	local la, ra = Phys(rag, "ValveBiped.Bip01_L_UpperArm"), Phys(rag, "ValveBiped.Bip01_R_UpperArm")
	local side = la and ra and (la:GetPos() - ra:GetPos()):GetNormalized() or chest:GetAngles():Right()
	local mid = (chest:GetPos() + pelvis:GetPos()) * 0.5
	local hip = pelvis:GetPos()
	local targets = {
		{ "ValveBiped.Bip01_L_Hand", hip + side * 7 }, { "ValveBiped.Bip01_R_Hand", hip - side * 7 },
		{ "ValveBiped.Bip01_L_Forearm", mid + side * 8 }, { "ValveBiped.Bip01_R_Forearm", mid - side * 8 },
	}
	for _, t in ipairs(targets) do
		local phys = Phys(rag, t[1])
		if phys then Pull(phys, t[2], bind) end
	end
	local lf, rf = Phys(rag, "ValveBiped.Bip01_L_Foot"), Phys(rag, "ValveBiped.Bip01_R_Foot")
	if lf and rf then
		local feet = (lf:GetPos() + rf:GetPos()) * 0.5
		Pull(lf, feet + side * 3, bind)
		Pull(rf, feet - side * 3, bind)
	end
	local lc, rc = Phys(rag, "ValveBiped.Bip01_L_Calf"), Phys(rag, "ValveBiped.Bip01_R_Calf")
	if lc and rc then
		local knees = (lc:GetPos() + rc:GetPos()) * 0.5
		Pull(lc, knees + side * 3.5, bind)
		Pull(rc, knees - side * 3.5, bind)
	end
end

-- Lock the wrapped body into one stiff bundle.
function Web.Bind(rag)
	local welds = {}
	for _, pair in ipairs(BINDS) do
		local a, b = PhysIndex(rag, pair[1]), PhysIndex(rag, pair[2])
		if a and b and a ~= b then
			local weld = constraint.Weld(rag, rag, a, b, 0, false, false)
			if IsValid(weld) then welds[#welds + 1] = weld end
		end
	end
	rag.EvilWebWelds = welds
	return welds
end

local function Unbind(rag)
	for _, weld in ipairs(rag.EvilWebWelds or {}) do SafeRemoveEntity(weld) end
	rag.EvilWebWelds = nil
end

-- Haul it up by the ankles. True once the feet are up at the strand.
function Web.Hoist(rag, anchor)
	local target = anchor - Vector(0, 0, HANG_DROP)
	local done = true
	for _, i in ipairs(Feet(rag)) do
		local phys = rag:GetPhysicsObjectNum(i)
		if IsValid(phys) then
			local to = target - phys:GetPos()
			local dist = to:Length()
			if dist > HOIST_CLOSE then done = false end
			phys:SetVelocity(to:GetNormalized() * math.min(HOIST_SPEED, dist * 5))
		end
	end
	return done
end

function Web.Shoot(rag, anchor)
	sound.Play(SHOOT_SOUND, rag:GetPos(), 70, math.random(150, 175), 0.7)
	rag:SetNW2Vector(Web.ANCHOR_VAR, anchor)
	rag:SetNW2Bool(Web.HUNG_VAR, true)
end

function Web.Hang(rag, anchor, by)
	if rag.EvilWeb then return end
	local ropes = {}
	if anchor then
		for _, i in ipairs(Feet(rag)) do
			local phys = rag:GetPhysicsObjectNum(i)
			if IsValid(phys) then
				local len = math.max(12, anchor:Distance(phys:GetPos()))
				local rope = constraint.Rope(game.GetWorld(), rag, 0, i, anchor, vector_origin, len, 0, 0, 0, "cable/rope", false)
				if IsValid(rope) then ropes[#ropes + 1] = rope end
			end
		end
		Web.Shoot(rag, anchor)
	end
	if not rag.EvilWebWelds then Web.Bind(rag) end

	local now = CurTime()
	local owner = Owner(rag)
	local air = EvilCrawler.Setting("web_time")
	local w = {
		anchor = anchor, ropes = ropes, welds = rag.EvilWebWelds, hp = WEB_HP, by = by, since = now, free = 0,
		dieAt = owner and air > 0 and now + air or nil,
		nextCry = now + math.Rand(CRY_GAP[1], CRY_GAP[2]), nextSway = now + math.Rand(SWAY_GAP[1], SWAY_GAP[2]),
	}
	rag.EvilWeb, rag.EvilWebbing = w, nil
	Web.cocoons[rag] = true
	rag:SetNW2Float(Web.PROGRESS_VAR, 1)
	rag:SetNW2Float(Web.DIE_VAR, w.dieAt or 0)
	if owner and owner:IsPlayer() then
		owner:SetNW2Entity(Web.TRAPPED_VAR, rag)
		owner:SetNW2Float(Web.FREE_VAR, 0)
		rag.Sedation = 0.5
	elseif owner then
		rag.Sedation = 1
	end
	Puff(Web.Center(rag), 1)
	hook.Run("EvilCrawlerWebbed", by, rag)
end

local function Clear(rag)
	rag.EvilWebbing = nil
	Unbind(rag)
	rag:SetNW2Float(Web.PROGRESS_VAR, 0)
	rag:SetNW2Bool(Web.HUNG_VAR, false)
	rag:SetNW2Float(Web.DIE_VAR, 0)
	local ply = rag:GetNW2Entity(Web.OWNER_VAR)
	if IsValid(ply) and ply:GetNW2Entity(Web.TRAPPED_VAR) == rag then
		ply:SetNW2Entity(Web.TRAPPED_VAR, NULL)
		ply:SetNW2Float(Web.FREE_VAR, 0)
	end
end

-- The crawler was interrupted before it finished: the silk comes away.
function Web.Abort(rag)
	if not IsValid(rag) or rag.EvilWeb then return end
	Clear(rag)
end

function Web.Cut(rag, by)
	local w = rag.EvilWeb
	if not w then return end
	for _, rope in ipairs(w.ropes) do SafeRemoveEntity(rope) end
	rag.EvilWeb = nil
	Web.cocoons[rag] = nil
	Clear(rag)

	local center = Web.Center(rag)
	sound.Play(TEAR_SOUNDS[math.random(#TEAR_SOUNDS)], center, 75, math.random(90, 110))
	Puff(center, 2)
	local owner = Owner(rag)
	if owner and Victim.Alive(rag) then
		rag.Sedation = math.min(rag.Sedation or 0, 0.2)
		rag.LetGoAt = CurTime()
		if Evil.Scare then Evil.Scare(owner, 30) end
	end
	hook.Run("EvilCrawlerCutDown", rag, by)
end

function Web.Struggle(ply, rag)
	local w = rag.EvilWeb
	if not w or not Victim.Alive(rag) then return end
	local now = CurTime()
	local credit = math.min(PRESS_BURST, (ply.EvilWebCredit or PRESS_BURST) + (now - (ply.EvilWebPressAt or now)) * PRESS_RATE)
	ply.EvilWebPressAt = now
	ply.EvilWebCredit = math.max(0, credit - 1)
	if credit < 1 then return end

	w.free = w.free + 1 / math.max(1, EvilCrawler.Setting("web_break"))
	ply:SetNW2Float(Web.FREE_VAR, math.min(1, w.free))
	local chest = Phys(rag, "ValveBiped.Bip01_Spine2")
	if chest then chest:ApplyForceCenter(VectorRand() * chest:GetMass() * 180) end
	if math.random() < 0.5 then
		sound.Play(CREAK_SOUNDS[math.random(#CREAK_SOUNDS)], Web.Center(rag), 65, math.random(90, 120), 0.7)
	end
	if w.free >= 1 then Web.Cut(rag, ply) end
end

local function Tick(rag, now)
	local w = rag.EvilWeb
	if not w then
		Web.cocoons[rag] = nil
		return
	end
	if w.free > 0 then
		w.free = math.max(0, w.free - FREE_DECAY * FrameTime())
		local ply = rag:GetNW2Entity(Web.OWNER_VAR)
		if IsValid(ply) then ply:SetNW2Float(Web.FREE_VAR, w.free) end
	end
	if not Victim.Alive(rag) then return end
	if w.dieAt and now >= w.dieAt then
		w.dieAt = nil
		rag:SetNW2Float(Web.DIE_VAR, 0)
		rag.Sedation = 1
		Victim.Kill(rag, IsValid(w.by) and w.by or game.GetWorld())
		return
	end
	if now >= w.nextCry then
		w.nextCry = now + math.Rand(CRY_GAP[1], CRY_GAP[2])
		if Victim.Say then Victim.Say(rag, math.random() < 0.6 and "help" or "pain", 58) end
	end
	if now >= w.nextSway then
		w.nextSway = now + math.Rand(SWAY_GAP[1], SWAY_GAP[2])
		local chest = Phys(rag, "ValveBiped.Bip01_Spine2")
		if chest then chest:ApplyForceCenter(VectorRand() * chest:GetMass() * 120) end
	end
end

local function Cutting(ply, now, dt)
	local target
	if ply:Alive() and ply:KeyDown(IN_USE) and not Web.Trapped(ply) and not EvilCrawler.Fake(ply) then
		target = Web.Aimed(ply, Web.cocoons)
	end
	if not target or target ~= ply.EvilWebCutting then
		ply.EvilWebCutting, ply.EvilWebCut = target, 0
		if ply:GetNW2Float(Web.CUT_VAR, 0) ~= 0 then ply:SetNW2Float(Web.CUT_VAR, 0) end
		return
	end
	ply.EvilWebCut = ply.EvilWebCut + dt / Web.CUT_TIME
	ply:SetNW2Float(Web.CUT_VAR, math.min(1, ply.EvilWebCut))
	if now >= (ply.EvilWebCutSound or 0) then
		ply.EvilWebCutSound = now + math.Rand(0.3, 0.55)
		sound.Play(CREAK_SOUNDS[math.random(#CREAK_SOUNDS)], Web.Center(target), 60, math.random(110, 140), 0.6)
	end
	if ply.EvilWebCut >= 1 then
		ply.EvilWebCutting, ply.EvilWebCut = nil, 0
		ply:SetNW2Float(Web.CUT_VAR, 0)
		Web.Cut(target, ply)
	end
end

hook.Add("Think", "EvilCrawlerWeb", function()
	if next(Web.cocoons) == nil then return end
	local now, dt = CurTime(), FrameTime()
	for rag in pairs(Web.cocoons) do
		if IsValid(rag) then Tick(rag, now) else Web.cocoons[rag] = nil end
	end
	for _, ply in ipairs(player.GetAll()) do Cutting(ply, now, dt) end
end)

hook.Add("StartCommand", "EvilCrawlerWeb", function(ply, cmd)
	local rag = Web.Trapped(ply)
	if not rag or not rag.EvilWeb then
		ply.EvilWebJump = nil
		return
	end
	local jump = cmd:KeyDown(IN_JUMP)
	if jump and not ply.EvilWebJump then Web.Struggle(ply, rag) end
	ply.EvilWebJump = jump
end)

-- Post hook so it still runs when Z-City's damage handler has already answered for the body.
hook.Add("PostEntityTakeDamage", "EvilCrawlerWeb", function(ent, dmg)
	local w = ent.EvilWeb
	if not w then return end
	local attacker = dmg:GetAttacker()
	if IsValid(attacker) and (attacker == ent.EvilCrawlerOwner or attacker:GetClass() == "evil_crawler") then return end
	local amount = dmg:GetDamage()
	if dmg:IsDamageType(DMG_BURN) or dmg:IsDamageType(DMG_BLAST) then
		amount = WEB_HP
	elseif dmg:IsDamageType(DMG_CRUSH) and amount < 30 then
		return
	end
	w.hp = w.hp - amount
	if w.hp <= 0 then
		timer.Simple(0, function()
			if IsValid(ent) then Web.Cut(ent, attacker) end
		end)
	end
end)

hook.Add("CanControlFake", "EvilCrawlerWeb", function(ply, rag)
	if IsValid(rag) and (rag.EvilWeb or rag.EvilWebbing) then return true end
end)

hook.Add("Should Fake Up", "EvilCrawlerWeb", function(ply)
	local rag = Web.Trapped(ply)
	if rag and rag.EvilWeb then return true end
end)

hook.Add("EntityRemoved", "EvilCrawlerWeb", function(ent)
	Web.cocoons[ent] = nil
end)

-- If Z-City swaps the body for a fresh corpse when they die, string the corpse up in its place.
hook.Add("PostPlayerDeath", "EvilCrawlerWeb", function(ply)
	local rag = ply:GetNW2Entity(Web.TRAPPED_VAR)
	ply:SetNW2Entity(Web.TRAPPED_VAR, NULL)
	ply:SetNW2Float(Web.FREE_VAR, 0)
	local w = IsValid(rag) and rag.EvilWeb
	local anchor, by = w and w.anchor, w and w.by
	timer.Simple(0.2, function()
		if not IsValid(ply) then return end
		local corpse = EvilCrawler.Own(ply, "RagdollDeath")
		if not (IsValid(corpse) and corpse ~= rag and corpse:GetClass() == "prop_ragdoll") then return end
		if IsValid(rag) and rag.EvilWeb then return end
		if not w or corpse.EvilWeb then return end
		corpse:SetNW2Entity(Web.OWNER_VAR, NULL)
		Web.Bind(corpse)
		Web.Hang(corpse, anchor, by)
	end)
end)

hook.Add("PlayerSpawn", "EvilCrawlerWeb", function(ply)
	if OverrideSpawn then return end -- Z-City standing up from a ragdoll, not a respawn
	ply:SetNW2Entity(Web.TRAPPED_VAR, NULL)
	ply:SetNW2Float(Web.FREE_VAR, 0)
	ply:SetNW2Float(Web.CUT_VAR, 0)
end)
