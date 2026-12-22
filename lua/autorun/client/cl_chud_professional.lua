-- Professional, client side: poses the two people of a choke hold / unarmed takedown, the view, the sounds and the HUD.
-- See lua/autorun/sh_chud_professional.lua.
if not CLIENT then return end

ChudPro = ChudPro or {}
local P = ChudPro
local volume = CreateClientConVar("chud_prof_volume", "1", true, false, "Volume of the choke hold and takedown sounds", 0, 1)

local V = "ValveBiped.Bip01_"
local HEAD = V .. "Head1"
local EASE = 0.25 -- seconds to get in and out of the animation

local function smooth(k)
	k = math.Clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

local function matrix(pos, ang)
	local m = Matrix()
	m:SetTranslation(pos)
	m:SetAngles(ang)
	return m
end
P.Matrix = matrix

-- from a to b; directions are blended, not angles, those jump when a bone points straight up
local function mix(a, b, k)
	if k <= 0 then return a end
	if k >= 1 then return b end
	local m = Matrix()
	m:SetTranslation(LerpVector(k, a:GetTranslation(), b:GetTranslation()))
	local f, u = LerpVector(k, a:GetForward(), b:GetForward()), LerpVector(k, a:GetUp(), b:GetUp())
	m:SetAngles(f:LengthSqr() > 0.01 and f:AngleEx(u) or b:GetAngles())
	return m
end

------------------------------------------------------------------------------------------------------------------------
-- The two rigs, never drawn: they only play the animation
------------------------------------------------------------------------------------------------------------------------
local function newRig(model)
	if not file.Exists(model, "GAME") then return end
	local m = ClientsideModel(model)
	if not IsValid(m) then return end
	m:SetNoDraw(true)
	m:DrawShadow(false)
	m:SetPlaybackRate(0)
	return m
end

local function dropRigs(e)
	if IsValid(e.RigA) then e.RigA:Remove() end
	if IsValid(e.RigV) then e.RigV:Remove() end
	e.RigA, e.RigV = nil, nil
end

local function rigs(e)
	local set = e:GetSet()
	if IsValid(e.RigA) and IsValid(e.RigV) and e.RigSet == set then return true end
	if e.NoRigs then return false end
	local a, v = P.Sides(set)
	e.RigSet = set
	dropRigs(e)
	e.RigA, e.RigV = newRig(P.Rigs[a]), newRig(P.Rigs[v])
	if IsValid(e.RigA) and IsValid(e.RigV) then return true end

	-- content missing on this computer: the victim's ragdoll still moves (the server does that), only the arms do not
	e.NoRigs = true
	dropRigs(e)
	return false
end

-- where every bone of the rig is, by name; s remembers the last pose so that a new clip is blended in
local function pose(rig, s, seq, cycle, base)
	local id = rig:LookupSequence(seq)
	if not id or id < 0 then return s.now end

	if s.id ~= id then
		s.old, s.since = s.now and s.rel, RealTime()
		s.id = id
		rig:ResetSequence(id)
		rig:SetPlaybackRate(0)
	end

	rig:SetCycle(cycle)
	rig:SetPos(base:GetTranslation())
	rig:SetAngles(base:GetAngles())
	rig:InvalidateBoneCache()
	rig:SetupBones()

	local k = s.old and smooth((RealTime() - s.since) / 0.2) or 1
	local inv, now, rel = base:GetInverseTR(), {}, {}

	s.names = s.names or {}
	for b = 0, rig:GetBoneCount() - 1 do
		local name = s.names[b]
		if name == nil then
			name = rig:GetBoneName(b) or false
			if name and string.sub(name, 1, #V) ~= V then name = false end
			s.names[b] = name
		end

		local m = name and rig:GetBoneMatrix(b)
		if m then
			m = matrix(m:GetTranslation(), m:GetAngles())
			if k < 1 and s.old[name] then m = mix(base * s.old[name], m, k) end
			now[name], rel[name] = m, inv * m
		end
	end

	if not next(now) then return s.now end
	s.now, s.rel = now, rel
	return now
end

------------------------------------------------------------------------------------------------------------------------
-- Putting a pose onto somebody
------------------------------------------------------------------------------------------------------------------------
-- hands have to be where the animation has them, but everybody keeps his own fingers
local function isFinger(name) return string.find(name, "Finger", 1, true) ~= nil end
local BORROW = { Finger3 = "Finger2", Finger4 = "Finger2" } -- the rigs have two or three fingers modelled

function P.ApplyPose(ent, mats, k)
	if k <= 0 or not mats then return end
	local names = ent.ChudProBones
	if not names or names.model ~= ent:GetModel() then
		names = { model = ent:GetModel() }
		for b = 0, ent:GetBoneCount() - 1 do names[b] = ent:GetBoneName(b) or "" end
		ent.ChudProBones = names
	end

	local was, now = {}, {}
	for b = 0, ent:GetBoneCount() - 1 do
		local m = ent:GetBoneMatrix(b)
		if m then
			local plain = matrix(m:GetTranslation(), m:GetAngles())
			local scale = m:GetScale()
			was[b] = plain

			local name, up = names[b], ent:GetBoneParent(b)
			local linked = up and up >= 0 and now[up] and (now[up] * (was[up]:GetInverseTR() * plain)) or nil
			local to = mats[name]

			if not to and isFinger(name) then
				for miss, use in pairs(BORROW) do
					to = to or string.find(name, miss, 1, true) and mats[(string.gsub(name, miss, use))]
				end
			end

			local new
			if to and linked and isFinger(name) then
				new = matrix(linked:GetTranslation(), k < 1 and mix(plain, to, k):GetAngles() or to:GetAngles())
			elseif to then
				new = mix(plain, to, k)
			else
				new = linked or plain
			end

			now[b] = new
			local out = matrix(new:GetTranslation(), new:GetAngles())
			out:SetScale(scale)
			ent:SetBoneMatrix(b, out)
		end
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Every frame
------------------------------------------------------------------------------------------------------------------------
local function hear(e, clip, cycle)
	local list = P.Sounds and P.Sounds[clip]
	if clip ~= e.HeardClip then e.HeardClip, e.Heard = clip, -1 end
	if not list then return end

	local f, was = cycle * (P.Clip(clip).n - 1), e.Heard
	if f < was - 5 then was = -1 elseif f < was then return end

	for _, s in ipairs(list) do
		if s[1] > was and s[1] <= f then
			local mats = s[3] == "a" and e.PoseA or e.PoseV
			local at = mats and mats[V .. "Spine2"] and mats[V .. "Spine2"]:GetTranslation() or e:GetPos()
			local file = string.format("chudmorse/professional/%s_%d.wav", s[2], math.random(P.SoundCount[s[2]] or 1))
			sound.Play(file, at, 68, 100 + math.random(-3, 3), volume:GetFloat() * (string.find(s[2], "foley", 1, true) and 0.6 or 1))
		end
	end

	e.Heard = f
end

-- brings the pair up to date, once per frame no matter who asks first
local function update(e)
	if e.Frame == FrameNumber() then return e.PoseA ~= nil end
	e.Frame = FrameNumber()

	local ply, clip, set = e:GetAttacker(), e:GetClip(), e:GetSet()
	if not IsValid(ply) or not P.Clip(clip) or not rigs(e) then return false end

	if clip ~= e.LastClip then
		e.LastClip, e.FromPos, e.FromYaw, e.Moved = clip, e.DrawPos, e.DrawYaw, RealTime()
	end

	local pos, yaw
	if P.Free[clip] then
		yaw = ply:EyeAngles().y
		pos = P.Origin(ply:GetPos(), yaw, clip, set, true)
	else
		yaw = e:GetNetworkAngles().y
		pos = e:GetNetworkOrigin()
	end

	local k = smooth((RealTime() - e.Moved) / EASE)
	if e.FromPos and k < 1 then pos, yaw = LerpVector(k, e.FromPos, pos), e.FromYaw + math.AngleDifference(yaw, e.FromYaw) * k end
	e.DrawPos, e.DrawYaw = pos, yaw

	local t, seq, cycle = math.max(CurTime() - e:GetStart(), 0), clip, 0
	if clip == "hold" then
		local speed = ply:GetVelocity():Length2D()
		if speed > 8 then
			e.Walked = ((e.Walked or 0) + RealFrameTime() * speed / P.WALK / P.Duration("hold_walk")) % 1
			seq, cycle, e.Still = "hold_walk", e.Walked, CurTime()
		else
			seq = e:GetFighting() and "struggle" or "hold"
			t = math.max(CurTime() - math.max(e.Still or 0, e:GetStart()), 0)
			cycle = (t / P.Duration(seq)) % 1
		end
	else
		cycle = math.Clamp(t / P.Duration(clip), 0, 0.999)
	end

	local base = matrix(pos, Angle(0, yaw, 0))
	e.StateA, e.StateV = e.StateA or {}, e.StateV or {}
	e.PoseA = pose(e.RigA, e.StateA, P.Sequence(seq, set, "attacker"), cycle, base)
	e.PoseV = pose(e.RigV, e.StateV, P.Sequence(seq, set, "victim"), cycle, base)
	if not e.PoseA or not e.PoseV then return false end

	e.Born = e.Born or RealTime()
	if e:GetLimp() then e.LimpAt = e.LimpAt or RealTime() end
	hear(e, seq, cycle)
	return true
end

local pairsNow, fading = {}, {}

function P.PairThink(e)
	pairsNow[e] = true
	-- Think runs before the frame is drawn, the view may still turn: only make sure that it is heard when it is out of sight
	if e.Frame ~= FrameNumber() and (e.Frame or 0) < FrameNumber() - 1 then update(e) end
end

function P.PairRemoved(e)
	pairsNow[e] = nil
	local ply = e.GetAttacker and e:GetAttacker()

	-- he eases back into his own pose
	if IsValid(ply) and e.PoseA then
		local inv, rel = matrix(ply:GetPos(), Angle(0, ply:EyeAngles().y, 0)):GetInverseTR(), {}
		for name, m in pairs(e.PoseA) do rel[name] = inv * m end
		fading[ply] = { rel = rel, t = RealTime() }
	end

	dropRigs(e)
end

local function fade(ply)
	local f = fading[ply]
	if not f then return end
	local k = 1 - smooth((RealTime() - f.t) / EASE)
	if k <= 0 then fading[ply] = nil return end

	if f.frame ~= FrameNumber() then
		f.frame, f.mats = FrameNumber(), {}
		local base = matrix(ply:GetPos(), Angle(0, ply:EyeAngles().y, 0))
		for name, m in pairs(f.rel) do f.mats[name] = base * m end
	end
	return f.mats, k
end

-- called for every player and every ragdoll when its bones are ready (see miaushow_mh2z_client.lua); true: Z-City's own hands stay off
function P.PoseBody(ent, ply)
	for e in pairs(pairsNow) do
		if not IsValid(e) then
			pairsNow[e] = nil
		elseif e.GetAttacker then
			if ent == ply and e:GetAttacker() == ply then
				if not update(e) then return false end
				P.ApplyPose(ent, e.PoseA, smooth((RealTime() - e.Born) / EASE))
				return true
			elseif e:GetRag() == ent and IsValid(ent) then
				if not update(e) then return false end
				local k = smooth((RealTime() - e.Born) / 0.35)
				if e.LimpAt then k = k * (1 - smooth((RealTime() - e.LimpAt) / 0.2)) end
				P.ApplyPose(ent, e.PoseV, k)
				return true
			end
		end
	end

	if ent == ply and fading[ply] then
		local mats, k = fade(ply)
		if mats then
			P.ApplyPose(ent, mats, k)
			return true
		end
	end
	return false
end

------------------------------------------------------------------------------------------------------------------------
-- The attacker's own view
------------------------------------------------------------------------------------------------------------------------
local function thirdPerson()
	local cv = GetConVar("hg_thirdperson")
	return cv and cv:GetBool() or hg.ExternalViewActive or GetViewEntity() ~= LocalPlayer()
end

local function eyes(mats, yaw)
	local m = mats[HEAD]
	return m and m:GetTranslation() + m:GetForward() * 3.5 + Angle(0, yaw, 0):Forward() * 3
end

local function view(ply, v)
	if ply ~= LocalPlayer() or not v or not v.origin or thirdPerson() then return end

	local e, attacker = P.PairOf(ply)
	if e and attacker then
		if not update(e) then return end
		local at = eyes(e.PoseA, e.DrawYaw)
		if not at then return end

		local k = smooth((RealTime() - (e.Born or RealTime())) / EASE)
		v.origin = LerpVector(k, v.origin, at)

		local looking = e.LastClip ~= nil and not P.Free[e.LastClip]
		if looking then
			local on = e.PoseV[V .. "Spine4"] or e.PoseV[V .. "Spine2"]
			if on then
				local to = (on:GetTranslation() - at):Angle()
				to.p = math.Clamp(math.NormalizeAngle(to.p), -20, 60)
				to.r = 0
				e.LookSince = e.LookSince or RealTime()
				local turn = smooth((RealTime() - e.LookSince) / 0.35)
				local a = v.angles
				v.angles = Angle(a.p + math.AngleDifference(to.p, a.p) * turn, a.y + math.AngleDifference(to.y, a.y) * turn, a.r)
			end
		end

		P.LastView = { origin = v.origin, angles = Angle(v.angles.p, v.angles.y, v.angles.r), t = RealTime(), looking = looking }
		return true
	end

	local last = P.LastView
	if last then
		local k = smooth((RealTime() - last.t) / EASE)
		if k >= 1 then P.LastView = nil return end
		v.origin = LerpVector(k, last.origin, v.origin)
		if last.looking then
			local a, b = last.angles, v.angles
			v.angles = Angle(a.p + math.AngleDifference(b.p, a.p) * k, a.y + math.AngleDifference(b.y, a.y) * k, b.r)
		end
		return true
	end
end

hook.Add("PostHGCalcView", "ChudProfessional", function(ply, v) view(ply, v) end)
hook.Add("PostPostHGCalcView", "ChudProfessional", function(ply, v)
	if view(ply, v) then return v end
end)

-- somebody in the arm is heavy: he turns slowly, and not at all during a takedown
local last
hook.Add("CreateMove", "ChudProfessional", function(cmd)
	local e, attacker = P.PairOf(LocalPlayer())
	if not e or not attacker then last = nil return end

	local a = cmd:GetViewAngles()
	if last then
		if P.Free[e:GetClip()] then
			local most = 200 * RealFrameTime()
			a.y = last.y + math.Clamp(math.AngleDifference(a.y, last.y), -most, most)
			a.p = math.Clamp(a.p, -35, 45)
		else
			a = Angle(last.p, last.y, last.r)
		end
		cmd:SetViewAngles(a)
	end
	last = a
end)

------------------------------------------------------------------------------------------------------------------------
-- HUD
------------------------------------------------------------------------------------------------------------------------
local TEXT, SHADOW, BACK = Color(150, 50, 0, 255), Color(0, 0, 0, 255), Color(0, 0, 0, 150)
local YELLOW, RED = Color(255, 205, 0), Color(250, 0, 8)

local function write(text, x, y, col)
	draw.DrawText(text, "HomigradFontMedium", x + 1, y + 1, SHADOW, TEXT_ALIGN_CENTER)
	draw.DrawText(text, "HomigradFontMedium", x, y, col or TEXT, TEXT_ALIGN_CENTER)
	surface.SetFont("HomigradFontMedium")
	return select(2, surface.GetTextSize(text))
end

local function bar(x, y, w, h, frac, col)
	surface.SetDrawColor(BACK)
	surface.DrawRect(x - w / 2, y, w, h)
	surface.SetDrawColor(col or TEXT)
	surface.DrawRect(x - w / 2, y, w * math.Clamp(frac, 0, 1), h)
end

local canCache = {}
local function canExecute(cls)
	if canCache[cls] == nil then canCache[cls] = P.CanExecuteWith(cls) end
	return canCache[cls]
end

hook.Add("HUDPaint", "ChudProfessional", function()
	local ply = LocalPlayer()
	if not IsValid(ply) or not ply:Alive() then return end
	local w, h = ScrW(), ScrH()

	local e, attacker = P.PairOf(ply)
	if e then
		if attacker then
			if e:GetClip() == "hold" then
				local y = h * 0.72
				y = y + write("[E] Takedown        [RMB] Let go", w / 2, y) + 6
				if e:GetStruggle() > 0 then
					bar(w / 2, y, w * 0.16, 8, e:GetStruggle(), RED)
				end
			end
		elseif P.Free[e:GetClip()] then
			surface.SetDrawColor(180, 0, 0, 70)
			surface.DrawRect(0, 0, w, h)
			local y = h * 0.7
			y = y + write("CHOKED - mash E / SPACE to break free", w / 2, y) + 6
			bar(w / 2, y, w * 0.2, 10, e:GetStruggle(), YELLOW)
		end
		return
	end

	if not P.Is(ply) or IsValid(ply:GetNWEntity("FakeRagdoll")) then return end
	if ply:GetNWFloat("MH2Z_Kill", 0) > CurTime() or ply:GetNWFloat("MH_Kill", 0) > CurTime() then return end

	if ply:GetNWBool("ChudProCharge") then return end -- the raised hand says it all

	local bare = P.HasHands(ply)
	local wep = ply:GetActiveWeapon()
	if not bare and (not IsValid(wep) or not canExecute(wep:GetClass())) then return end

	local range = bare and P.REACH or MH2Z and MH2Z.HoldRange and MH2Z.HoldRange() or 90
	local who, rag, tr = P.Target(ply, range + 10)
	if not who then return end

	local text
	if bare then
		if P.CanGrab(ply, who, rag) then text = "[ALT + E] Choke" end
	elseif not rag and P.Behind(ply, who) and who:GetPos():Distance(ply:GetPos()) <= range then
		local left = ply:GetNWFloat("ChudProCD", 0) - CurTime()
		text = left > 0 and string.format("Execute in %d s", math.ceil(left)) or "(HOLD)[ALT + E] Execute"
	end
	if not text then return end

	local at = tr.HitPos:ToScreen()
	write(text, at.x, at.y)
end)
