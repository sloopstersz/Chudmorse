-- Professional: his own weapon in the hand of a Manhunt 2 execution.
-- The animations were made for Manhunt 2's own weapons, held in one particular way. Here the weapon he really has is put into
-- the animation's hand and turned so that its tip, or its barrel, points where the animation needs it. How a weapon is held
-- normally is taken from its own first person rig, so new weapons need no setting up. The addon's model is only shown for
-- weapons that cannot be drawn this way (Manhunt 2 weapons themselves, the syringe, the jailbird).
if not CLIENT then return end

ChudPro = ChudPro or {}
local P = ChudPro

local own = CreateClientConVar("chud_prof_own_weapon", "1", true, false, "Executions: show the real weapon in the killer's hand (0 = Manhunt 2's own weapon models)", 0, 1)

local V = "ValveBiped.Bip01_"
local HAND = V .. "R_Hand"
local GRIP = Vector(3.2, -1.4, 0) -- the middle of the closed fist, seen from the hand bone: x to the fingertips, -z the thumb's side
local UP = Vector(0, -0.05, -1)

-- Where the tip points in each animation, seen from the hand bone; slide: how far the hand sits from its usual place along the
-- handle (minus = closer to the head). Measured from the animation files.
local DIR = {
	shard = Vector(-0.18, -0.05, 0.98), -- held like an ice pick
	circularsaw = Vector(0.55, 0.18, -0.81),
	mh_crowbar1 = Vector(-0.02, 0.61, -0.79),
	mh_crowbar3 = Vector(0, 0.08, -1),
	mh_crowbar4 = Vector(0, 0.21, -0.98), -- held near the hook, the other end is the one that goes in
	bat = Vector(0, -0.17, -0.99), crowbar = Vector(0, -0.17, -0.99),
	pen = Vector(0, -0.11, -0.99), milkbottle = Vector(0, -0.11, -0.99),
	mh_shovel2 = Vector(-0.10, -0.12, -0.99),
	mh_shovel3 = Vector(-0.10, -0.12, -0.99),
	mh_shovel4 = Vector(0.27, 0, 0.96),
	mh_hedgetrimmer1 = Vector(0, 0.55, 0.84),
	mh_hedgetrimmer2 = Vector(0, 0.91, 0.40),
	mh_hedgetrimmer3 = Vector(0, 0.94, -0.33),
	mh_hedgetrimmer4 = Vector(0, 0.99, -0.10),
	-- guns: the barrel
	onehandgun = Vector(0.99, 0, -0.12), sixshooter = Vector(0.99, 0, -0.12), uzi = Vector(0.99, 0, -0.12),
	flaregun = Vector(0.99, 0, -0.12), tranqgun = Vector(0.99, 0, -0.12),
	assaultrifle = Vector(0.90, -0.02, -0.43), shotgun = Vector(0.90, -0.02, -0.43),
	twohandgun = Vector(0.90, -0.02, -0.43), crossbow = Vector(0.90, -0.02, -0.43),
}
local SLIDE = {
	mh_bat4 = 5, mh_crowbar1 = -2.6, mh_crowbar3 = -4.7, mh_crowbar4 = -12.7, mh_stunprod2 = 1.8, mh_shovel2 = -4, mh_shovel3 = -4, mh_shovel4 = 8,
	mh_sledgehammer2 = -6.7, mh_sledgehammer3 = -9.8, mh_sledgehammer4 = -6.7,
}
for _, d in pairs(DIR) do d:Normalize() end
UP:Normalize()

local function matrix(pos, ang)
	local m = Matrix()
	m:SetTranslation(pos)
	m:SetAngles(ang)
	return m
end

local function plain(m) return matrix(m:GetTranslation(), m:GetAngles()) end
local function point(m, v) return (m * matrix(v, angle_zero)):GetTranslation() end

-- the smallest turn that takes direction a to direction b
local function turn(a, b)
	local axis, dot = a:Cross(b), a:Dot(b)
	local s = axis:Length()
	local ang = Angle(0, 0, 0)
	if s > 0.001 then ang:RotateAroundAxis(axis * (1 / s), math.deg(math.atan2(s, dot))) end
	return matrix(vector_origin, ang)
end

local FLIP = turn(Vector(0, 0, 1), Vector(0, 1, 0)) * turn(Vector(0, 0, 1), Vector(0, 1, 0)) -- half a turn about the fingers

-- what has to be done to a weapon held normally (tip along `tip`) so that it is held the way this animation holds it
local function correction(tip, dir, slide)
	local flip = tip:Dot(dir) < -0.3
	local from = tip
	if flip then from = point(FLIP, tip) end
	local m = matrix(GRIP + dir * slide, angle_zero) * turn(from, dir)
	if flip then m = m * FLIP end
	return m * matrix(-GRIP, angle_zero)
end
P.GripCorrection = correction

------------------------------------------------------------------------------------------------------------------------
-- How a weapon is held: which way its long side points from the fist
------------------------------------------------------------------------------------------------------------------------
-- a few hundred points of a model: { bone, position on that bone } or, without bones, { nil, position in the model }
local function cloud(model, skinned)
	local out = {}
	local meshes, binds = util.GetModelMeshes(model, 0, 0)
	if not meshes then return out end

	local all = {}
	for _, mesh in ipairs(meshes) do
		for _, v in ipairs(mesh.verticies or mesh.triangles or {}) do all[#all + 1] = v end
	end

	local step = math.max(math.floor(#all / 400), 1)
	local near, far, count = 0, 0, 0

	for i = 1, #all, step do
		local v = all[i]
		if not skinned then
			out[#out + 1] = { nil, v.pos }
		else
			local best
			for _, w in ipairs(v.weights or {}) do
				if not best or w.weight > best.weight then best = w end
			end
			local bind = best and binds and binds[best.bone]
			if bind and bind.matrix then
				local inv = bind.matrix:GetInverseTR()
				out[#out + 1] = { best.bone, v.pos, bind.matrix, inv }
				near = near + bind.matrix:GetTranslation():Distance(v.pos)
				far = far + inv:GetTranslation():Distance(v.pos)
				count = count + 1
			end
		end
	end

	-- the bind matrix is either bone to model or the other way round: a bone sits near the points it moves
	if count > 0 then
		for _, p in ipairs(out) do p[2] = point(near <= far and p[4] or p[3], p[2]) end
	end
	return out
end

-- the long side of a set of points, pointing away from the fist; its reach in front of and behind it
local function longSide(points)
	local n = #points
	if n < 8 then return end

	local mid = Vector(0, 0, 0)
	for _, p in ipairs(points) do mid:Add(p) end
	mid:Mul(1 / n)

	local xx, xy, xz, yy, yz, zz = 0, 0, 0, 0, 0, 0
	for _, p in ipairs(points) do
		local x, y, z = p.x - mid.x, p.y - mid.y, p.z - mid.z
		xx, xy, xz, yy, yz, zz = xx + x * x, xy + x * y, xz + x * z, yy + y * y, yz + y * z, zz + z * z
	end

	local v = Vector(0.3, 0.2, 1)
	for _ = 1, 24 do
		v = Vector(xx * v.x + xy * v.y + xz * v.z, xy * v.x + yy * v.y + yz * v.z, xz * v.x + yz * v.y + zz * v.z)
		local l = v:Length()
		if l < 0.0001 then return end
		v:Mul(1 / l)
	end

	local along = xx * v.x * v.x + yy * v.y * v.y + zz * v.z * v.z + 2 * (xy * v.x * v.y + xz * v.x * v.z + yz * v.y * v.z)
	local rest = (xx + yy + zz - along) / 2

	-- a brick or a mug has no long side: then it is simply where most of it is
	if rest > 0 and along / rest < 2 then
		local d = mid - GRIP
		if d:Length() < 1.5 then return end
		v = d:GetNormalized()
	end

	local most, least = -1e9, 1e9
	for _, p in ipairs(points) do
		local d = (p - GRIP):Dot(v)
		most, least = math.max(most, d), math.min(least, d)
	end
	if -least > most then v, most, least = v * -1, -least, -most end
	return v, most, least
end
P.LongSide = longSide

local function bodyOf(m, from)
	if not IsValid(from) then return end
	m:SetSkin(from:GetSkin() or 0)
	for i = 0, m:GetNumBodyGroups() - 1 do m:SetBodygroup(i, from:GetBodygroup(i)) end
	for i = 0, #(m:GetMaterials() or {}) - 1 do
		local sub = from:GetSubMaterial(i)
		if sub and sub ~= "" then m:SetSubMaterial(i, sub) end
	end
end

local function hidden(model)
	if not isstring(model) or model == "" or not file.Exists(model, "GAME") then return end
	local m = ClientsideModel(model)
	if not IsValid(m) then return end
	m:SetNoDraw(true)
	m:DrawShadow(false)
	return m
end

local function idle(wep, m)
	local id = m:LookupSequence(wep.AnimList and wep.AnimList.idle or "idle")
	if not id or id < 0 then id = m:LookupSequence("idle") end
	if id and id >= 0 then
		m:ResetSequence(id)
		m:SetPlaybackRate(0)
		m:SetCycle(0)
	end
end

local function atOrigin(m)
	m:SetRenderOrigin(vector_origin)
	m:SetRenderAngles(angle_zero)
	m:SetPos(vector_origin)
	m:SetAngles(angle_zero)
	m:InvalidateBoneCache()
	m:SetupBones()
end

-- how the rig bends the fingers around the weapon, seen from its hand
local function fingersOf(rig, side)
	local hb = rig:LookupBone(V .. side .. "_Hand")
	local hm = hb and rig:GetBoneMatrix(hb)
	if not hm then return end
	local inv, rel, any = plain(hm):GetInverseTR(), {}, false
	for i = 0, 4 do
		for _, tail in ipairs({ "", "1", "2" }) do
			local name = V .. side .. "_Finger" .. i .. tail
			local b = rig:LookupBone(name)
			local m = b and rig:GetBoneMatrix(b)
			if m then rel[name], any = inv * plain(m), true end
		end
	end
	return any and rel or nil
end

local function bend(ent, side, rel)
	local hb = ent:LookupBone(V .. side .. "_Hand")
	local hm = hb and ent:GetBoneMatrix(hb)
	if not hm or not rel then return end
	hm = plain(hm)
	local was, now = { [hb] = hm }, { [hb] = hm }

	for i = 0, 4 do
		for _, tail in ipairs({ "", "1", "2" }) do
			local name = V .. side .. "_Finger" .. i .. tail
			local b = ent:LookupBone(name)
			local m = b and ent:GetBoneMatrix(b)
			local up = m and ent:GetBoneParent(b)
			if m and up and now[up] then
				was[b] = plain(m)
				local at = now[up] * (was[up]:GetInverseTR() * was[b])
				now[b] = rel[name] and matrix(at:GetTranslation(), (hm * rel[name]):GetAngles()) or at
				ent:SetBoneMatrix(b, now[b])
			end
		end
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Melee weapons
------------------------------------------------------------------------------------------------------------------------
local function dropMelee(h)
	if IsValid(h.rig) then h.rig:Remove() end
	if IsValid(h.model) and h.model ~= h.rig then h.model:Remove() end
end

local function meleeHold(wep)
	local rig = hidden(wep.WorldModelReal)
	if not rig then return end
	rig:SetModelScale(wep.modelscale2 or 1)
	bodyOf(rig, wep.worldModel)
	idle(wep, rig)
	atOrigin(rig)

	local h = { rig = rig, model = rig }
	local hb = rig:LookupBone(HAND)
	local hm = hb and rig:GetBoneMatrix(hb)
	if not hm then dropMelee(h) return end
	local inv = plain(hm):GetInverseTR()

	local points = {}
	if wep.WorldModelExchange then
		h.model = hidden(wep.WorldModelExchange)
		local bm = rig:GetBoneMatrix(wep.basebone or 1)
		if not h.model or not bm then dropMelee(h) return end
		h.model:SetModelScale(wep.modelscale or 1)
		bodyOf(h.model, wep.worldModel2)

		h.at = inv * matrix(LocalToWorld(wep.weaponPos or vector_origin, wep.weaponAng or angle_zero, bm:GetTranslation(), bm:GetAngles()))
		for _, p in ipairs(cloud(wep.WorldModelExchange, false)) do points[#points + 1] = point(h.at, p[2] * (wep.modelscale or 1)) end
	else
		h.at = inv
		local cache = {}
		for _, p in ipairs(cloud(wep.WorldModelReal, true)) do
			local b = p[1]
			if cache[b] == nil then
				local name, m = rig:GetBoneName(b) or "", rig:GetBoneMatrix(b)
				cache[b] = m and string.sub(name, 1, #V) ~= V and inv * plain(m) or false -- no sleeves
			end
			if cache[b] then points[#points + 1] = point(cache[b], p[2]) end
		end
	end

	h.tip, h.reach, h.back = longSide(points)
	h.tip = h.tip or Vector(0, 0, -1)
	h.reach = h.reach or 8
	h.fingers = fingersOf(rig, "R")
	return h
end

local function drawMelee(ent, wep, hand, seq, key, tint)
	local h = wep.ChudProHold
	if h == nil or (h and (not IsValid(h.rig) or not IsValid(h.model))) then
		local ok, made = pcall(meleeHold, wep)
		if not ok then ErrorNoHalt("[Professional] " .. tostring(made) .. "\n") end
		h = ok and made or false
		wep.ChudProHold = h
		if h then wep:CallOnRemove("ChudProHold", function() dropMelee(h) end) end
	end
	if not h then return false end

	if h.seq ~= seq then
		h.seq = seq
		-- the hand never slides off the handle
		local slide = math.Clamp(SLIDE[seq] or 0, -math.max(h.reach - 3, 0), math.max(-(h.back or 0) - 1, 0))
		h.root = correction(h.tip, DIR[seq] or DIR[key] or UP, slide) * h.at
	end

	local at = hand * h.root
	local m = h.model
	m:SetRenderOrigin(at:GetTranslation())
	m:SetRenderAngles(at:GetAngles())
	m:SetPos(at:GetTranslation())
	m:SetAngles(at:GetAngles())
	if tint then m:SetColor(tint) end
	m:SetupBones()
	m:DrawModel()
	bend(ent, "R", h.fingers)
	return true
end

------------------------------------------------------------------------------------------------------------------------
-- Guns
------------------------------------------------------------------------------------------------------------------------
local function gunHold(wep)
	if not IsValid(wep.worldModel) and wep.CreateWorldModel then wep.worldModel = wep:CreateWorldModel() end
	local m = wep.worldModel
	if not IsValid(m) then return end
	local h = { model = m }
	local fake = wep:ShouldUseFakeModel()

	if fake then
		idle(wep, m)
		atOrigin(m)
		local hb = m:LookupBone(HAND)
		local hm = hb and m:GetBoneMatrix(hb)
		if hm then
			h.at = plain(hm):GetInverseTR()
			h.right, h.left = fingersOf(m, "R"), fingersOf(m, "L")
		end
	end

	if not h.at then
		-- the way Z-City works out the hand from the gun, backwards (SWEP:SetHandPos, SWEP:WorldModel_Transform)
		local base = matrix(wep.RHPosOffset or vector_origin, wep.RHAngOffset or angle_zero):GetInverseTR()
		local ang = base:GetAngles()
		local pos = base:GetTranslation() + ang:Up()
		pos, ang = LocalToWorld(wep.WorldPos, wep.WorldAng + (wep.WorldAng2 or angle_zero), pos, ang)
		ang:RotateAroundAxis(ang:Forward(), 180)
		if fake then pos, ang = LocalToWorld(wep.FakePos, wep.FakeAng, pos, ang) end
		h.at = matrix(pos, ang)
		h.pose = wep.hold_type or (wep.IsPistolHoldType and wep:IsPistolHoldType() and "pistol_hold2" or "ak_hold")
	end

	-- the barrel, from its muzzle
	m:SetRenderOrigin(h.at:GetTranslation())
	m:SetRenderAngles(h.at:GetAngles())
	m:SetPos(h.at:GetTranslation())
	m:SetAngles(h.at:GetAngles())
	m:InvalidateBoneCache()
	m:SetupBones()
	local ok, att = pcall(wep.GetMuzzleAtt, wep, m, true)
	local dir = ok and att and att.Ang and att.Ang:Forward()
	h.tip = dir and dir.x > 0.5 and dir or Vector(1, 0, 0)
	return h
end

local function flash(wep)
	local att = wep:GetMuzzleAtt(wep.worldModel, true)
	if not att or not att.Pos then return end
	if wep.Supressor then
		if wep.PPSMuzzleEffectSuppress then ParticleEffect(wep.PPSMuzzleEffectSuppress, att.Pos, att.Ang, wep) end
		return
	end

	if wep.PPSMuzzleEffect then ParticleEffect(wep.PPSMuzzleEffect, att.Pos, att.Ang, wep) end
	local light = DynamicLight(wep:EntIndex())
	if light then
		light.pos, light.r, light.g, light.b = att.Pos, 255, 245, 170
		light.brightness, light.Decay, light.Size, light.DieTime = 7, 4000, 70, CurTime() + 0.02
	end
end

local shots = {}
net.Receive("ChudPro_Shot", function()
	local ply = net.ReadEntity()
	if IsValid(ply) then shots[ply] = CurTime() + 0.3 end
end)

local function drawGun(ent, ply, wep, hand, seq, key)
	local h = ply.ChudProGun
	if not h or h.wep ~= wep or h.model ~= wep.worldModel or not IsValid(h.model) then
		local ok, made = pcall(gunHold, wep)
		if not ok then ErrorNoHalt("[Professional] " .. tostring(made) .. "\n") end
		if not ok or not made then return false end
		h = made
		h.wep = wep
		ply.ChudProGun = h
	end

	if h.seq ~= seq then
		h.seq = seq
		h.root = correction(h.tip, DIR[seq] or DIR[key] or DIR.onehandgun, 0) * h.at
	end

	local at = hand * h.root
	local m = h.model
	m:SetNoDraw(true)
	m:SetRenderOrigin(at:GetTranslation())
	m:SetRenderAngles(at:GetAngles())
	m:SetPos(at:GetTranslation())
	m:SetAngles(at:GetAngles())
	m:SetupBones()
	m:DrawModel()
	if wep.DrawAttachments then pcall(wep.DrawAttachments, wep) end

	if shots[ply] then
		if shots[ply] > CurTime() then pcall(flash, wep) end
		shots[ply] = nil
	end

	if h.pose then
		pcall(hg.set_holdrh, ent, h.pose)
		pcall(hg.set_hold, ent, h.pose)
	else
		bend(ent, "R", h.right)
		if not (wep.IsPistolHoldType and wep:IsPistolHoldType()) then bend(ent, "L", h.left) end
	end
	return true
end

------------------------------------------------------------------------------------------------------------------------
-- Called for everybody in a Manhunt 2 execution when the bones of his ragdoll are ready (miaushow_mh2z_client.lua)
------------------------------------------------------------------------------------------------------------------------
local function nothing() end

function P.DrawHeld(ent, ply, wep)
	local seq = ply:GetNWString("ChudProSeq", "")
	local prop = ply:GetNWEntity("ChudProProp")
	if seq == "" or ent == ply then return end

	local shown = false
	local kill = MH2Z.ByName and MH2Z.ByName[seq]

	if own:GetBool() and kill and IsValid(wep) and not string.StartWith(wep:GetClass(), "weapon_mh2_") then
		local hb = ent:LookupBone(HAND)
		local hm = hb and ent:GetBoneMatrix(hb)
		if hm then
			local hand = plain(hm)
			if wep.ishgweapon then
				shown = drawGun(ent, ply, wep, hand, seq, kill.wep)
			elseif wep.ismelee2 then
				shown = drawMelee(ent, wep, hand, seq, kill.wep, IsValid(prop) and prop:GetColor() or nil)
			end
		end
	end

	-- the addon's own weapon is there as well: only one of the two is seen
	if IsValid(prop) then prop.RenderOverride = shown and nothing or nil end
end

-- the gun goes back to what it was doing
hook.Add("Think", "ChudProfessionalWeapon", function()
	for _, ply in ipairs(player.GetAll()) do
		local h = ply.ChudProGun
		if h and ply:GetNWString("ChudProSeq", "") == "" then
			ply.ChudProGun = nil
			if IsValid(h.wep) and IsValid(h.wep.worldModel) and h.wep:ShouldUseFakeModel() and h.wep.PlayAnim then
				pcall(h.wep.PlayAnim, h.wep, "idle", 1, false)
			end
		end
	end
end)
