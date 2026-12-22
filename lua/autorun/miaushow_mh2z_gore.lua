-- Manhunt 2 executions, made for Z-City by MiauShow (Workshop 3851877880). Built into Chudmorse for the
-- Professional traitor skillset (sh_chud_professional.lua decides who may use them and with which weapon).
-- Do not run the Workshop version next to this one.

MH2Z = MH2Z or {}
local G = {}
MH2Z.Gore = G

local FLAGS = bit.bor(FCVAR_ARCHIVE, FCVAR_REPLICATED)
local PREFIX = "ValveBiped.Bip01_"

local cv = {
	gore = CreateConVar("mh2z_gore", "1", FLAGS, "Blood, wounds and head hits in the executions (0 = nothing but the animation)"),
	amount = CreateConVar("mh2z_gore_amount", "1", FLAGS, "How much blood sprays at every hit (0 = none, 1 = normal, 3 = lots)", 0, 3),
	gibs = CreateConVar("mh2z_gore_gibs", "1", FLAGS, "Head gibs: 0 = never, 1 = the executions that end on the head, 2 = every execution (for testing)", 0, 2),
	touch = CreateConVar("mh2z_gore_touch", "0", FLAGS, "Blood also when the weapon only touches the body (0 = blood only on real hits: strikes, stabs, cuts, shots)"),
	spatter = CreateConVar("mh2z_gore_spatter", "1", FLAGS, "Blood splashes on the floor and walls around the execution"),
	fire = CreateConVar("mh2z_gore_fire", "1", FLAGS, "Flames on the head in the flare gun executions (0 = off)"),
	shock = CreateConVar("mh2z_gore_shock", "1", FLAGS, "Small electric sparks at the stun prod's tip every time the killer shocks the victim (0 = off)"),
	props = CreateConVar("mh2z_gore_props", "1", FLAGS, "Use the gore props for heads (smashed head on the body, severed head ragdoll); 0 = plain skull gibs"),
	zhead = CreateConVar("mh2z_gore_zhead", "1", FLAGS, "Heads come off with Z-City's own dismemberment (Gib_Input: head cut loose, neck fountain, meat); this addon's models replace its head prop. 0 = this addon takes the head off itself"),
}

G.Cvars = cv

pcall(function()
	game.AddParticles("particles/zgm3_head_explosion.pcf")
	PrecacheParticleSystem("bloodpuff_zgm3")
end)

if SERVER then
	util.AddNetworkString("mh2zg_hbleed")
	util.AddNetworkString("mh2zg_hmerge")
	util.AddNetworkString("mh2zg_hit")
	util.AddNetworkString("mh2zg_gib")
	util.AddNetworkString("mh2zg_nohead")
	util.AddNetworkString("mh2zg_fresh")
	util.AddNetworkString("mh2zg_burn")
	util.AddNetworkString("mh2zg_shock")
	util.AddNetworkString("mh2zg_shockrun")
	util.AddNetworkString("mh2zg_blast")
end

local function boneName(i)
	return MH2Z.GoreBones and MH2Z.GoreBones[i]
end

if SERVER then
	local function try(what, fn, ...)
		local ok, err = pcall(fn, ...)

		if not ok then
			ErrorNoHalt("[Manhunt 2 Z-City gore] " .. what .. ": " .. tostring(err) .. "\n")
		end

		return ok
	end

	local function dbg(...)
		local c = GetConVar("mh2z_debug")

		if c and c:GetBool() then
			print("[Manhunt 2 Z-City gore] " .. string.format(...))
		end
	end

	local function note(st, fmt, ...)
		local line = string.format(fmt, ...)

		st.log = st.log or {}
		st.log[#st.log + 1] = line

		dbg("%s", line)
	end

	local function body(st)
		local sc = st.scene

		if IsValid(sc.vbody) then
			st.last = sc.vbody

			return sc.vbody
		end

		local v = sc.victim

		if IsValid(v) then
			local r = v.GetRagdollEntity and v:GetRagdollEntity()

			if not IsValid(r) and hg and isfunction(hg.GetCurrentCharacter) then
				r = hg.GetCurrentCharacter(v)

				if r == v then
					r = nil
				end
			end

			if IsValid(r) then
				st.last = r

				return r
			end
		end

		return IsValid(st.last) and st.last or nil
	end

	local function bonePos(ent, name)
		if not IsValid(ent) then
			return Vector(0, 0, 50)
		end

		local b = ent:LookupBone(PREFIX .. name)

		if b then
			local pos = ent:GetBonePosition(b)

			if pos and pos:LengthSqr() > 100 and pos:DistToSqr(ent:GetPos()) < 100000 then
				return pos
			end
		end

		return ent:GetPos() + Vector(0, 0, 62)
	end

	local function decap(ent)
		if not IsValid(ent) then
			return
		end

		local b = ent:LookupBone(PREFIX .. "Head1")

		if b and b > 0 then
			ent:ManipulateBoneScale(b, vector_origin)
		end

		for _, ch in ipairs(ent:GetChildren()) do
			if IsValid(ch) then
				local cb = ch:LookupBone(PREFIX .. "Head1")

				if cb and cb > 0 then
					ch:ManipulateBoneScale(cb, vector_origin)
				end
			end
		end
	end

	local GIBMODELS = {
		"models/gibs/hgibs.mdl",
		"models/gibs/hgibs_rib.mdl",
		"models/gibs/hgibs_scapula.mdl",
		"models/gibs/hgibs_spine.mdl",
	}

	local SAWS = { hacksaw = true, circularsaw = true, hedgetrimmer = true }
	local GT = { destroy = 0, sever = 1, saw = 2 }

	local function gibType(kill, kind)
		if kill.gtype and GT[kill.gtype] then
			return kill.gtype
		end

		if kind == "blade" then
			return SAWS[kill.wep] and "saw" or "sever"
		end

		return "destroy"
	end

	local function swingDir(st)
		local g = st.kill.gdir
		local x, y

		if g then
			local r = math.rad(st.ang and st.ang.y or 0)

			x = g[1] * math.cos(r) - g[2] * math.sin(r)
			y = g[1] * math.sin(r) + g[2] * math.cos(r)
		elseif IsValid(st.ply) and st.pos then
			local d = st.pos - st.ply:GetPos()

			x, y = d.x, d.y
		end

		local v = Vector(x or 0, y or 0, 0)

		if v:LengthSqr() < 0.0001 then
			v = Vector((st.fwd or Vector(1, 0, 0)).x, (st.fwd or Vector(1, 0, 0)).y, 0)
		end

		if v:LengthSqr() < 0.0001 then
			v = Vector(1, 0, 0)
		end

		v:Normalize()

		return v
	end

	local SEVER_PUSH, SEVER_LIFT = 85, 40

	local function dropVelocity(st)
		if st.gtype == "saw" then
			return Vector(0, 0, 0)
		end

		return swingDir(st) * SEVER_PUSH + Vector(0, 0, SEVER_LIFT)
	end

	local function timed(gib, secs)
		timer.Simple(secs or 45, function()
			if IsValid(gib) then
				gib:Remove()
			end
		end)
	end

	local function spawnPiece(mdl, where, vel, spin)
		if not util.IsValidModel(mdl) then
			return nil
		end

		local gib = ents.Create("prop_physics")

		if not IsValid(gib) then
			return nil
		end

		gib:SetModel(mdl)
		gib:SetPos(where)
		gib:SetAngles(AngleRand())
		gib:Spawn()
		gib:SetCollisionGroup(COLLISION_GROUP_DEBRIS)

		local phys = gib:GetPhysicsObject()

		if IsValid(phys) then
			phys:SetVelocity(vel)
			phys:AddAngleVelocity(spin)
		end

		timed(gib)

		return gib
	end

	local NECKB, HEADB = PREFIX .. "Neck1", PREFIX .. "Head1"

	local NECKCAP = {
		model = "models/noob_dev2323/gib/l4d/common_infected_w_neck.mdl",
		ang   = Angle(180, 110, 90),
		pos   = Vector(-0.812, -2.608, 0),
		fem   = Vector(-2.912, -2.608, 0),
	}

	local HIDDEN_UP = Vector(0, 0, 70)

	local function capModel(i)
		return "models/headpartial/headpartial" .. i .. ".mdl"
	end

	local function capFit(model, full)
		local m = string.lower(model or "")
		local ang = Angle(0, -70, -90)
		local x, y = full and 2 or 1, -2

		if string.find(m, "female") then
			if full then
				ang = Angle(0, -60, -90)
				x, y = 1, -2
			else
				x, y = 0, -2
			end
		elseif string.find(m, "alyx") or string.find(m, "mossman") then
			if full then
				ang = Angle(0, -60, -90)
				x, y = 1, -1
			else
				x, y = 0, -1
			end
		elseif string.find(m, "male") then
			if full then
				x, y = 2.2, -2
			else
				x, y = 1, -2
			end
		end

		return ang, Vector(x, y, 0)
	end

	local function sourceEnt(st)
		local e = body(st)

		if IsValid(e) and e:GetModel() and e:LookupBone(HEADB) then
			return e
		end

		return nil
	end

	local function attachCap(st, ent)
		if not cv.props:GetBool() or not IsValid(ent) or not (st.capVariant or st.capNeck) then
			return false
		end

		if IsValid(ent.MH2ZG_cap) then
			return true
		end

		local mdl = st.capNeck and NECKCAP.model or capModel(st.capVariant)

		local hb = ent:LookupBone(HEADB)
		local nb = hb and ent:GetBoneParent(hb)

		if not nb or nb < 0 then
			nb = ent:LookupBone(NECKB)
		end

		if not nb or nb < 0 or not util.IsValidModel(mdl) then
			note(st, "no %s on %s: %s", mdl, tostring(ent), (not nb or nb < 0) and "no neck bone" or "the model is not valid (is the addon's models folder there?)")

			return false
		end

		local cap = ents.Create("prop_dynamic")

		if not IsValid(cap) then
			note(st, "no %s on %s: the prop could not be created", mdl, tostring(ent))

			return false
		end

		local ang, pos

		if st.capNeck then
			ang = Angle(NECKCAP.ang.p, NECKCAP.ang.y, NECKCAP.ang.r)
			pos = string.find(string.lower(st.rmodel or ""), "female", 1, true) and NECKCAP.fem or NECKCAP.pos
		else
			ang, pos = capFit(st.rmodel, st.capVariant == 5)
		end

		cap:SetModel(mdl)
		cap:SetCollisionGroup(COLLISION_GROUP_DEBRIS)
		cap:SetNotSolid(true)
		cap:DrawShadow(false)
		cap:Spawn()
		cap:FollowBone(ent, nb)
		cap:SetLocalAngles(ang)
		cap:SetLocalPos(pos)

		timer.Simple(0, function()
			if IsValid(cap) and IsValid(ent) then
				cap:SetLocalAngles(ang)
				cap:SetLocalPos(pos)
			end
		end)

		ent:DeleteOnRemove(cap)
		ent.MH2ZG_cap = cap
		st.cap = cap

		note(st, "%s put on the neck of %s (bone %d)", mdl, tostring(ent), nb)

		return true
	end

	local function colide(o)
		if not IsValid(o) then
			return
		end

		o:SetContents(CONTENTS_EMPTY)
		o:EnableCollisions(false)
		o:SetMass(0.01)
		o:EnableDrag(false)
		o:SetMaterial("gmod_silent")
		o:Sleep()
		o:EnableMotion(false)
		o:SetBuoyancyRatio(0)
		o:EnableGravity(false)
	end

	local function severedHead(st, where, src, vel, saw)
		local model = IsValid(src) and src:GetModel()

		if not model or not util.IsValidModel(model) then
			return nil
		end

		local rag = ents.Create("prop_ragdoll")

		if not IsValid(rag) then
			return nil
		end

		local hang = Angle(0, st.ang and st.ang.y or 0, 0)
		local sb = src:LookupBone(HEADB)

		if sb then
			local _, a = src:GetBonePosition(sb)

			if a and isangle(a) and a.p == a.p and a.y == a.y and a.r == a.r then
				hang = a
			end
		end

		rag.MH2ZG_used = true
		rag.MH2ZG_head = true
		rag:SetModel(model)
		rag:SetPos(where)
		rag:SetAngles(Angle(0, hang.y, 0))
		rag:SetSkin(src:GetSkin())
		rag:SetColor(src:GetColor())
		rag:DrawShadow(false)
		rag:SetCollisionGroup(COLLISION_GROUP_DEBRIS)
		rag:Spawn()

		for _, bg in ipairs(src:GetBodyGroups() or {}) do
			rag:SetBodygroup(bg.id, src:GetBodygroup(bg.id))
		end

		if (src:GetMaterial() or "") ~= "" then
			rag:SetMaterial(src:GetMaterial())
		end

		for i = 0, #(src:GetMaterials() or {}) - 1 do
			local sm = src:GetSubMaterial(i)

			if sm and sm ~= "" then
				rag:SetSubMaterial(i, sm)
			end
		end

		local hb = rag:LookupBone(HEADB)
		local hpi = hb and rag:TranslateBoneToPhysBone(hb)
		local head = hpi and hpi >= 0 and rag:GetPhysicsObjectNum(hpi)

		if not hb or not head or not IsValid(head) or rag:GetPhysicsObjectCount() < 2 then
			rag:Remove()

			return nil
		end

		local keep = {}

		for i = 0, rag:GetBoneCount() - 1 do
			local b = i

			while b and b >= 0 do
				if b == hb then
					keep[i] = true

					break
				end

				b = rag:GetBoneParent(b)
			end

			if not keep[i] then
				rag:ManipulateBoneScale(i, vector_origin)
			end
		end

		rag:RemoveInternalConstraint(hpi)

		local others = {}

		for j = 0, rag:GetPhysicsObjectCount() - 1 do
			local o = rag:GetPhysicsObjectNum(j)
			local pb = rag:TranslatePhysBoneToBone(j)

			if IsValid(o) and j ~= hpi and not keep[pb] then
				rag:RemoveInternalConstraint(j)
				colide(o)
				others[#others + 1] = o
			end
		end

		head:SetPos(where, true)
		head:SetAngles(hang)
		head:SetVelocity(vel)

		if not saw then
			head:AddAngleVelocity(VectorRand() * 150)
		end

		head:Wake()

		local function hold()
			local at = head:GetPos() + HIDDEN_UP

			for _, o in ipairs(others) do
				if IsValid(o) then
					o:SetPos(at, true)
				end
			end
		end

		hold()

		local tid = "mh2zg_headhold_" .. rag:EntIndex() .. "_" .. math.random(1000000)

		timer.Create(tid, 0.1, 0, function()
			if not IsValid(rag) or not IsValid(head) then
				timer.Remove(tid)

				return
			end

			hold()
		end)

		rag:SetNoDraw(true)
		rag:DrawShadow(false)
		timed(rag, 120)

		for _, delay in ipairs({ 0.05, 1, 4 }) do
			timer.Simple(delay, function()
				if IsValid(rag) then
					net.Start("mh2zg_hmerge")
					net.WriteUInt(rag:EntIndex(), 16)
					net.Broadcast()
				end
			end)
		end

		net.Start("mh2zg_hbleed")
		net.WriteUInt(rag:EntIndex(), 16)
		net.Broadcast()

		return rag
	end

	local function smashPlain(where)
		for i = 1, 5 do
			spawnPiece(GIBMODELS[(i - 1) % #GIBMODELS + 1], where + VectorRand() * 3, VectorRand() * 55 + Vector(0, 0, math.random(40, 100)), VectorRand() * 200)
		end
	end

	local function spawnGibs(st, ent, where)
		local props = cv.props:GetBool()
		local src = sourceEnt(st) or ent

		st.rmodel = IsValid(src) and src:GetModel() or ""

		if props then
			pcall(ParticleEffect, "bloodpuff_zgm3", where, angle_zero)
		end

		if st.gtype == "destroy" then
			st.capVariant = math.random(1, 5)

			if not attachCap(st, ent) then
				smashPlain(where)
			end

			return
		end

		st.capNeck = true

		attachCap(st, ent)

		local vel = dropVelocity(st)
		local saw = st.gtype == "saw"
		local rag = nil

		if props then
			local ok, res = pcall(severedHead, st, where, src, vel, saw)

			if ok then
				rag = res
			else
				ErrorNoHalt("[Manhunt 2 Z-City gore] severed head: " .. tostring(res) .. "\n")
			end

			note(st, "the head that drops: %s", rag and tostring(rag) or "not made")
		end

		if not rag then
			spawnPiece("models/gibs/hgibs.mdl", where, vel, saw and VectorRand() * 40 or VectorRand() * 200)
		end
	end

	local function state(scene)
		local st = scene.gore

		if st then
			return st
		end

		local k = scene.kill
		local w = MH2Z.Weapons[k.wep]
		local ang = scene.ang or Angle(0, 0, 0)

		st = {
			scene = scene,
			ply = scene.killer,
			kill = k,
			ang = ang,
			fwd = ang:Forward(),
			gtype = gibType(k, w and w.kind or "blunt"),
			tip = w and w.tip,
			born = CurTime(),
			done = {},
		}

		scene.gore = st

		local b = body(st)
		local v = scene.victim

		st.pos = IsValid(b) and b:GetPos() or nil
		st.model = string.lower((IsValid(b) and b:GetModel()) or (IsValid(v) and v:GetModel()) or "")

		return st
	end

	local function sendBlood(st, ent, m)
		if IsValid(ent) then
			st.pos = ent:GetPos()
		end

		net.Start("mh2zg_hit")
		net.WriteUInt(ent:EntIndex(), 16)
		net.WriteUInt(m.b, 5)
		net.WriteFloat(m.x)
		net.WriteFloat(m.y)
		net.WriteFloat(m.z)
		net.WriteFloat(m.nx)
		net.WriteFloat(m.ny)
		net.WriteFloat(m.nz)
		net.WriteFloat(m.s)
		net.WriteUInt(m.k, 2)
		net.Broadcast()
	end

	function G.Hit(scene, m)
		if not cv.gore:GetBool() or not (m.h ~= 0 or cv.touch:GetBool()) or not m.x then
			return false
		end

		local st = state(scene)
		local ent = body(st)

		if not IsValid(ent) then
			return false
		end

		try("blood hit", sendBlood, st, ent, m)

		return true
	end

	local ZSTUMP = "models/gleb/zcity/headboom.mdl"

	local function headGone(ent)
		local b = IsValid(ent) and ent:LookupBone(HEADB)

		if not b or b < 1 then
			return true
		end

		local s = ent:GetManipulateBoneScale(b)

		return s.x == 0 and s.y == 0 and s.z == 0
	end

	local function shows(ent)
		return IsValid(ent) and not ent:GetNoDraw() and not ent:IsEffectActive(EF_NODRAW)
	end

	local function bodies(st)
		local sc = st.scene
		local out, seen = {}, {}

		local function add(e)
			if IsValid(e) and not seen[e:EntIndex()] and e ~= sc.kbody and not e:IsPlayer() and not e:IsNPC() and not e.MH2ZG_head
				and e:GetModel() and e:LookupBone(HEADB) then
				seen[e:EntIndex()] = true
				out[#out + 1] = e
			end
		end

		add(body(st))
		add(sc.vbody)

		local v = sc.victim

		if IsValid(v) and v:IsPlayer() then
			add(v.FakeRagdoll)
			add(v.RagdollDeath)
			add(v:GetNWEntity("RagdollDeath"))

			if hg and isfunction(hg.GetCurrentCharacter) then
				add(hg.GetCurrentCharacter(v))
			end
		end

		return out
	end

	local function tell(st, ent)
		local v = st.scene.victim

		net.Start("mh2zg_nohead")
		net.WriteUInt(ent:EntIndex(), 16)
		net.WriteUInt(IsValid(v) and v:EntIndex() or 0, 16)
		net.Broadcast()
	end

	local function zcityHead(st, ent)
		if not cv.zhead:GetBool() then
			return false
		end

		if not isfunction(Gib_Input) then
			note(st, "Z-City's Gib_Input is not there: the head is taken off by this addon")

			return false
		end

		local hb = ent:LookupBone(HEADB)

		if not hb or hb < 1 then
			return false
		end

		local ok, err = pcall(Gib_Input, ent, hb, swingDir(st) * 200)

		if not ok then
			note(st, "Z-City's Gib_Input failed: %s", tostring(err))
		end

		if not ent.noHead then
			note(st, "Z-City's dismemberment did not finish: the head is taken off by this addon")

			return false
		end

		note(st, "Z-City's dismemberment took the head off %s", tostring(ent))

		for _, ch in ipairs(ent:GetChildren()) do
			if IsValid(ch) and string.lower(ch:GetModel() or "") == ZSTUMP then
				ch:Remove()
				note(st, "Z-City's head stump model removed")
			end
		end

		pcall(function()
			local v = st.scene.victim
			local org = ent.organism or (IsValid(v) and v.organism)

			if org then
				org.headamputated = true

				if org.owner then
					org.owner.fullsend = true
				end

				if hg and isfunction(hg.send_bareinfo) then
					hg.send_bareinfo(org)
				end
			end

			ent.headexploded = true
		end)

		return true
	end

	local function doGib(st, ent)
		st.gibbed = true
		st.gibEnt = ent
		st.done[ent:EntIndex()] = true

		local where = bonePos(ent, "Head1")

		try("take the head off", function()
			st.zc = zcityHead(st, ent)

			if not st.zc then
				decap(ent)
				tell(st, ent)
			end

			for _, e in ipairs(bodies(st)) do
				if not st.done[e:EntIndex()] then
					st.done[e:EntIndex()] = true
					note(st, "the head is taken off %s too", tostring(e))
					decap(e)
					tell(st, e)
				end
			end
		end)

		try("gib effect", function()
			net.Start("mh2zg_gib")
			net.WriteUInt(ent:EntIndex(), 16)
			net.WriteUInt(GT[st.gtype] or 0, 2)
			net.WriteBool(st.zc == true)
			net.Broadcast()
		end)

		try("gibs", spawnGibs, st, ent, where)
		try("prod blast", G.Blast, st, ent:EntIndex())
	end

	function G.Gib(scene)
		if not cv.gore:GetBool() then
			return false
		end

		local st = state(scene)

		if st.gibbed then
			return true
		end

		local ent = body(st)

		if not IsValid(ent) then
			return false
		end

		doGib(st, ent)

		return true
	end

	function G.Fresh(ply)
		if IsValid(ply) then
			net.Start("mh2zg_fresh")
			net.WriteUInt(ply:EntIndex(), 16)
			net.Broadcast()
		end
	end

	function G.Settle(scene)
		local st = scene.gore

		if not st or not st.gibbed then
			return
		end

		try("head stump", function()
			local main = body(st)

			if IsValid(main) then
				st.pos = main:GetPos()

				if main ~= st.gibEnt then
					note(st, "the corpse is now %s", tostring(main))
					st.gibEnt = main
				end
			end

			for _, e in ipairs(bodies(st)) do
				local idx = e:EntIndex()

				if not st.done[idx] then
					st.done[idx] = true
					note(st, "the head is taken off %s too (it shows: %s)", tostring(e), tostring(shows(e)))
					decap(e)
					tell(st, e)
				elseif not st.zc and not headGone(e) then
					note(st, "the game put the head back on %s: taken off again", tostring(e))
					decap(e)
					tell(st, e)
				end

				if shows(e) and not IsValid(e.MH2ZG_cap) and (st.capVariant or st.capNeck) then
					attachCap(st, e)
				end
			end
		end)
	end

	concommand.Add("mh2z_gib", function(ply, _, args)
		if not IsValid(ply) then
			print("[Manhunt 2 Z-City gore] mh2z_gib has to be run by a player")

			return
		end

		local function say(t)
			ply:PrintMessage(HUD_PRINTCONSOLE, "[Manhunt 2 Z-City gore] " .. t .. "\n")
		end

		if not (ply:IsSuperAdmin() or ply:IsListenServerHost()) then
			ply:ChatPrint("[Manhunt 2 Z-City gore] admins and the host of a listen server only")

			return
		end

		local gt = ({ sever = "sever", cut = "sever", saw = "saw" })[string.lower(args[1] or "smash")] or "destroy"
		local rag = ply:GetEyeTrace().Entity

		if not (IsValid(rag) and rag:IsRagdoll() and rag:LookupBone(HEADB)) then
			rag = IsValid(ply.FakeRagdoll) and ply.FakeRagdoll or ply:GetNWEntity("RagdollDeath")
		end

		if not (IsValid(rag) and rag:LookupBone(HEADB)) then
			ply:ChatPrint("[Manhunt 2 Z-City gore] look at a ragdoll (a corpse) and run it again: mh2z_gib smash | sever | saw")

			return
		end

		local owner = hg and isfunction(hg.RagdollOwner) and hg.RagdollOwner(rag)
		local scene = { killer = ply, victim = IsValid(owner) and owner or rag, vbody = rag, kill = { gtype = gt }, ang = ply:EyeAngles(), timers = {} }
		local st = state(scene)

		if not G.Gib(scene) then
			ply:ChatPrint("[Manhunt 2 Z-City gore] nothing was done (mh2z_gore is off?)")

			return
		end

		for _, delay in ipairs({ 0.3, 1 }) do
			timer.Simple(delay, function()
				G.Settle(scene)
			end)
		end

		ply:ChatPrint("[Manhunt 2 Z-City gore] " .. (gt == "destroy" and "smashed" or "cut off") .. ": head taken off " .. tostring(rag) .. " (details in your console in a second)")

		timer.Simple(1.2, function()
			if IsValid(ply) then
				for _, l in ipairs(st.log or {}) do
					say(l)
				end
			end
		end)
	end)

	function G.Burn(scene)
		if not cv.gore:GetBool() or not cv.fire:GetBool() then
			return
		end

		local st = state(scene)

		if st.burning then
			return
		end

		local ent = body(st)

		if not IsValid(ent) then
			return
		end

		st.burning = true

		local k = scene.kill
		local dur = (k.vlen or k.plen or 8) - (k.burn or 0) + 3

		net.Start("mh2zg_burn")
		net.WriteUInt(ent:EntIndex(), 16)
		net.WriteFloat(math.max(1, dur))
		net.Broadcast()
	end

	function G.Shock(scene, w)
		if not cv.gore:GetBool() or not cv.shock:GetBool() then
			return
		end

		local st = state(scene)
		local prop = scene.prop

		if not IsValid(prop) or not st.tip then
			return
		end

		net.Start("mh2zg_shock")
		net.WriteUInt(prop:EntIndex(), 16)
		net.WriteFloat(st.tip.x)
		net.WriteFloat(st.tip.y)
		net.WriteFloat(st.tip.z)
		net.WriteFloat(w or 1)
		net.Broadcast()
	end

	function G.ShockRun(scene)
		local run = scene.kill and scene.kill.shockrun

		if not run or not cv.gore:GetBool() or not cv.shock:GetBool() then
			return
		end

		local st = state(scene)
		local prop = scene.prop

		if not IsValid(prop) or not st.tip then
			return
		end

		net.Start("mh2zg_shockrun")
		net.WriteUInt(prop:EntIndex(), 16)
		net.WriteFloat(st.tip.x)
		net.WriteFloat(st.tip.y)
		net.WriteFloat(st.tip.z)
		net.WriteFloat(run.d)
		net.WriteFloat(run.w0)
		net.WriteFloat(run.w1)
		net.Broadcast()
	end

	function G.Blast(st, key)
		if not (st.kill and st.kill.shockrun) or not cv.gore:GetBool() or not cv.shock:GetBool() then
			return
		end

		net.Start("mh2zg_blast")
		net.WriteUInt(key, 16)
		net.Broadcast()
	end

	function G.GibTime(k)
		local mode = cv.gibs:GetInt()

		if mode >= 1 and k.gib then
			return k.gib
		elseif mode >= 2 then
			return (k.blood and #k.blood > 0) and k.blood[#k.blood].t or k.plen * 0.7
		end

		return nil
	end

	return
end

local function receive(name, fn)
	net.Receive(name, function(len)
		local ok, err = pcall(fn, len)

		if not ok then
			ErrorNoHalt("[Manhunt 2 Z-City gore] " .. name .. ": " .. tostring(err) .. "\n")
		end
	end)
end

local Binds = {}
local mats = nil

local function getMats()
	if mats then
		return mats
	end

	mats = { decal = {} }

	local paths = {}

	pcall(function()
		for _ = 1, 10 do
			local p = util.DecalMaterial("Blood")

			if p and p ~= "" then
				paths[p] = true
			end
		end
	end)

	for i = 1, 5 do
		paths["decals/flesh/blood" .. i] = true
	end

	for p in pairs(paths) do
		local m = Material(p)

		if m and not m:IsError() then
			mats.decal[#mats.decal + 1] = m
		end
	end

	return mats
end

local function bonePoint(ent, bi, lp, ln)
	if (ent._mh2zg_frame or -1) ~= FrameNumber() then
		ent:SetupBones()
		ent._mh2zg_frame = FrameNumber()
	end

	local m = ent:GetBoneMatrix(bi)

	if not m then
		return nil
	end

	local pos = m * lp
	local nrm = ln and ((m * ln) - m:GetTranslation()) or nil

	if nrm then
		nrm:Normalize()
	end

	return pos, nrm, m
end

local function lookup(ent, name)
	local b = ent:LookupBone(PREFIX .. name)

	if b and b >= 0 then
		return b
	end

	return nil
end

local function splash(pos, dir, dist)
	local tr = util.TraceLine({ start = pos, endpos = pos + dir * dist, mask = MASK_SOLID_BRUSHONLY })

	if tr.Hit then
		util.Decal("Blood", tr.HitPos + tr.HitNormal, tr.HitPos - tr.HitNormal)
	end
end

local function spray(pos, nrm, size)
	local amount = cv.amount:GetFloat()

	if amount <= 0 then
		return
	end

	local s = size * amount

	local ed = EffectData()
	ed:SetOrigin(pos)
	ed:SetNormal(nrm)
	ed:SetScale(3 * s)
	ed:SetFlags(3)
	ed:SetColor(0)
	util.Effect("BloodImpact", ed)

	for _ = 1, math.max(1, math.floor(s * 1.5 + 0.5)) do
		local e2 = EffectData()
		e2:SetOrigin(pos)
		e2:SetNormal((nrm + VectorRand() * 0.6):GetNormalized())
		e2:SetScale(4 * s)
		e2:SetMagnitude(1)
		e2:SetFlags(3)
		e2:SetColor(0)
		util.Effect("bloodspray", e2)
	end

	if cv.spatter:GetBool() then
		for _ = 1, math.max(1, math.floor(s * 1.2 + 0.5)) do
			splash(pos + nrm * 3, (nrm + VectorRand() * 0.9):GetNormalized(), 90)
		end
	end
end

local function onHit(vkey, b, lp, ln, size, kind)
	if not cv.gore:GetBool() then
		return
	end

	local vic = Entity(vkey)

	if not IsValid(vic) then
		return
	end

	local name = boneName(b)
	local bi = name and lookup(vic, name)
	local pos, nrm

	if bi then
		pos, nrm = bonePoint(vic, bi, lp, ln)
	end

	if not pos then
		pos = vic:GetPos() + Vector(0, 0, 50)
		nrm = Vector(0, 0, 1)
	end

	spray(pos, nrm, kind == 1 and size or size * 0.6)
end

net.Receive("mh2zg_hit", function()
	local vkey, b = net.ReadUInt(16), net.ReadUInt(5)
	local lp = Vector(net.ReadFloat(), net.ReadFloat(), net.ReadFloat())
	local ln = Vector(net.ReadFloat(), net.ReadFloat(), net.ReadFloat())
	local size, kind = net.ReadFloat(), net.ReadUInt(2)
	local ok, err = pcall(onHit, vkey, b, lp, ln, size, kind)

	if not ok then
		ErrorNoHalt("[Manhunt 2 Z-City gore] " .. tostring(err) .. "\n")
	end
end)

receive("mh2zg_bind", function()
	local old, new = net.ReadUInt(16), net.ReadUInt(16)

	Binds[old] = new ~= 0 and new or nil
end)

receive("mh2zg_gib", function()
	local vkey, gt = net.ReadUInt(16), net.ReadUInt(2)
	local zc = net.ReadBool()
	local smashed = gt == 0

	if not cv.gore:GetBool() then
		return
	end

	local vic = Entity(vkey)

	if not IsValid(vic) then
		return
	end

	local hb = lookup(vic, "Head1")
	if not hb then
		return
	end

	local pos, _, hm = bonePoint(vic, hb, Vector(0, 0, 0))

	if not pos then
		return
	end

	local up = hm:GetForward()
	local amount = cv.amount:GetFloat()

	if amount > 0 then
		local ed = EffectData()
		ed:SetOrigin(pos)
		ed:SetNormal(up)
		ed:SetScale(smashed and 12 * amount or 8 * amount)
		ed:SetFlags(3)
		ed:SetColor(0)
		util.Effect("BloodImpact", ed)

		for _ = 1, math.max(2, math.floor((smashed and 7 or 4) * amount)) do
			local e2 = EffectData()
			e2:SetOrigin(pos)
			e2:SetNormal((up + VectorRand() * 0.8):GetNormalized())
			e2:SetScale(8 * amount)
			e2:SetMagnitude(2)
			e2:SetFlags(3)
			e2:SetColor(0)
			util.Effect("bloodspray", e2)
		end

		if cv.spatter:GetBool() then
			for _ = 1, math.floor((smashed and 9 or 6) * amount) do
				splash(pos, VectorRand(), 140)
			end
		end
	end

	if amount > 0 and not zc then
		local id = "mh2zg_fountain_" .. vkey .. "_" .. math.random(1000000)
		local n = 0

		timer.Create(id, 0.1, 28, function()
			n = n + 1

			local e = Entity(vkey)

			if not IsValid(e) and Binds[vkey] then
				e = Entity(Binds[vkey])
			end

			if not IsValid(e) then
				return
			end

			local b2 = lookup(e, "Neck1")

			if not b2 then
				return
			end

			local p2, _, m2 = bonePoint(e, b2, Vector(3.4, 0, 0))

			if not p2 then
				return
			end

			local fade = 1 - n / 30
			local e3 = EffectData()
			e3:SetOrigin(p2)
			e3:SetNormal((m2:GetForward() + VectorRand() * 0.35):GetNormalized())
			e3:SetScale(5 * amount * fade)
			e3:SetMagnitude(1)
			e3:SetFlags(3)
			e3:SetColor(0)
			util.Effect("bloodspray", e3)

			if n % 2 == 0 then
				local e4 = EffectData()
				e4:SetOrigin(p2)
				e4:SetNormal(m2:GetForward())
				e4:SetScale(3 * amount * fade)
				e4:SetFlags(3)
				e4:SetColor(0)
				util.Effect("BloodImpact", e4)
			end
		end)
	end
end)

local HeadVis = {}

local function headKeep(vis, hb)
	local keep = { [hb] = true }

	local function down(b)
		for _, c in ipairs(vis:GetChildBones(b) or {}) do
			keep[c] = true
			down(c)
		end
	end

	down(hb)

	return keep
end

local function headCollapse(self, count)
	if not IsValid(self:GetParent()) then
		self:Remove()

		return
	end

	local main = self.MH2ZG_main
	local mm = main and self:GetBoneMatrix(main)

	if not mm then
		return
	end

	local at = mm:GetTranslation()
	local keep = self.MH2ZG_keep

	for i = 0, count - 1 do
		if not keep[i] then
			local mat = self:GetBoneMatrix(i)

			if mat then
				mat:Scale(vector_origin)
				mat:SetTranslation(at)
				self:SetBoneMatrix(i, mat)
			end
		end
	end
end

local function buildHead(idx, tries)
	local parent = Entity(idx)

	if not IsValid(parent) then
		if tries < 40 then
			timer.Simple(0.1, function()
				buildHead(idx, tries + 1)
			end)
		end

		return
	end

	if IsValid(parent.MH2ZG_vis) then
		return
	end

	local mdl = parent:GetModel()

	if not mdl or mdl == "" then
		return
	end

	for i = #HeadVis, 1, -1 do
		if not IsValid(HeadVis[i]) then
			table.remove(HeadVis, i)
		end
	end

	while #HeadVis >= 16 do
		local old = table.remove(HeadVis, 1)

		if IsValid(old) then
			old:Remove()
		end
	end

	local vis = ClientsideModel(mdl)

	if not IsValid(vis) then
		return
	end

	vis:SetNoDraw(true)
	vis:DrawShadow(true)

	vis:SetSkin(parent:GetSkin())
	vis:SetColor(parent:GetColor())
	vis:SetMaterial(parent:GetMaterial())

	for _, bg in ipairs(parent:GetBodyGroups() or {}) do
		vis:SetBodygroup(bg.id, parent:GetBodygroup(bg.id))
	end

	for i = 0, #(parent:GetMaterials() or {}) - 1 do
		local sm = parent:GetSubMaterial(i)

		if sm and sm ~= "" then
			vis:SetSubMaterial(i, sm)
		end
	end

	vis:SetLOD(0)
	vis:SetupBones()

	timer.Simple(0, function()
		if not IsValid(vis) then
			return
		end

		if not IsValid(parent) then
			vis:Remove()

			return
		end

		local hb = lookup(vis, "Head1")

		if not hb then
			vis:Remove()

			return
		end

		vis:SetParent(parent)
		vis:SetNoDraw(false)
		vis:AddEffects(EF_BONEMERGE)

		vis.MH2ZG_main = hb
		vis.MH2ZG_keep = headKeep(vis, hb)
		vis:AddCallback("BuildBonePositions", headCollapse)

		parent.MH2ZG_vis = vis
		HeadVis[#HeadVis + 1] = vis

		local capm = "models/noob_dev2323/gib/l4d/headcap.mdl"

		if util.IsValidModel(capm) then
			local cap = ClientsideModel(capm, RENDERGROUP_OPAQUE)

			if IsValid(cap) then
				cap.MH2ZG_ours = true
				cap:SetParent(vis)
				cap:SetLocalPos(vector_origin)
				cap:SetLocalAngles(angle_zero)
				cap:AddEffects(EF_BONEMERGE)
				cap:DrawShadow(false)

				vis:CallOnRemove("mh2zg_headcap", function()
					if IsValid(cap) then
						cap:Remove()
					end
				end)
			end
		end

		parent:CallOnRemove("mh2zg_headvis", function()
			if IsValid(vis) then
				vis:Remove()
			end
		end)
	end)
end

receive("mh2zg_hmerge", function()
	if not cv.gore:GetBool() or not cv.props:GetBool() then
		return
	end

	buildHead(net.ReadUInt(16), 0)
end)

hook.Add("PreCleanupMap", "mh2zg_headvis_cleanup", function()
	for _, v in ipairs(HeadVis) do
		if IsValid(v) then
			v:Remove()
		end
	end

	HeadVis = {}
end)

receive("mh2zg_hbleed", function()
	local idx = net.ReadUInt(16)

	if not cv.gore:GetBool() then
		return
	end

	local amount = cv.amount:GetFloat()

	if amount <= 0 then
		return
	end

	local id = "mh2zg_hbleed_" .. idx .. "_" .. math.random(1000000)
	local n = 0

	timer.Create(id, 0.12, 60, function()
		local e = Entity(idx)

		if not IsValid(e) then
			return
		end

		local hb = lookup(e, "Head1")
		local p, m

		if hb then
			local bp, _, bm = bonePoint(e, hb, Vector(0, 0, 0))

			p, m = bp, bm
		end

		if not p then
			return
		end

		n = n + 1

		local fade = 1 - n / 30

		if fade <= 0 then
			timer.Remove(id)

			return
		end

		local down = -m:GetForward()
		local e2 = EffectData()
		e2:SetOrigin(p)
		e2:SetNormal((down + VectorRand() * 0.4):GetNormalized())
		e2:SetScale(4 * amount * fade)
		e2:SetMagnitude(1)
		e2:SetFlags(3)
		e2:SetColor(0)
		util.Effect("bloodspray", e2)

		if n % 3 == 0 then
			local e3 = EffectData()
			e3:SetOrigin(p)
			e3:SetNormal(down)
			e3:SetScale(2 * amount * fade)
			e3:SetFlags(3)
			e3:SetColor(0)
			util.Effect("BloodImpact", e3)
		end
	end)
end)

local FireMats = nil

local function getFire()
	if FireMats then
		return FireMats
	end

	FireMats = { flame = {}, smoke = {}, ember = {} }

	local function add(list, path)
		local ok, m = pcall(Material, path)

		if ok and m and not m:IsError() then
			list[#list + 1] = m
		end
	end

	for _, p in ipairs({ "effects/fire_cloud1", "effects/fire_cloud2", "particles/flamelet1", "particles/flamelet2", "particles/flamelet3", "particles/flamelet4", "particles/flamelet5" }) do
		add(FireMats.flame, p)
	end

	if #FireMats.flame == 0 then
		add(FireMats.flame, "sprites/orangeflare1")
		add(FireMats.flame, "sprites/glow04_noz")
	end

	for i = 1, 16 do
		add(FireMats.smoke, string.format("particle/smokesprites_%04d", i))
	end

	if #FireMats.smoke == 0 then
		add(FireMats.smoke, "particle/particle_smokegrenade")
	end

	for _, p in ipairs({ "effects/fire_embers1", "effects/fire_embers2", "effects/fire_embers3" }) do
		add(FireMats.ember, p)
	end

	if #FireMats.ember == 0 then
		add(FireMats.ember, "sprites/glow04_noz")
	end

	return FireMats
end

local FIRE_TICK = 0.04
local FIRE_FADE = 0.8

local Burning = 0

receive("mh2zg_burn", function()
	local vkey = net.ReadUInt(16)
	local dur = math.min(40, math.max(1, net.ReadFloat()))

	if not cv.gore:GetBool() or not cv.fire:GetBool() then
		return
	end

	if Burning >= 6 then
		return
	end

	local mats = getFire()
	local id = "mh2zg_burn_" .. vkey .. "_" .. math.random(1000000)
	local n, lost = 0, 0
	local last = nil
	local em = ParticleEmitter(vector_origin, false)

	if not em then
		return
	end

	Burning = Burning + 1

	local function stop()
		timer.Remove(id)
		Burning = math.max(0, Burning - 1)

		if em then
			em:Finish()
			em = nil
		end
	end

	local ticks = math.floor(dur / FIRE_TICK)

	timer.Create(id, FIRE_TICK, ticks, function()
		n = n + 1

		local t = n * FIRE_TICK

		local e = Entity(vkey)

		if not IsValid(e) and Binds[vkey] then
			e = Entity(Binds[vkey])
		end

		local p = nil

		if IsValid(e) then
			local hb = lookup(e, "Head1")

			if hb then
				p = bonePoint(e, hb, Vector(4.5, 0, 0))
			end
		end

		if p then
			last = p
			lost = 0
		else
			lost = lost + 1

			if lost > 40 or not last then
				stop()

				return
			end

			p = last
		end

		if not em then
			return
		end

		local power = 1

		if t > dur - FIRE_FADE then
			power = math.max(0.05, (dur - t) / FIRE_FADE)
		end

		local burst = t < 0.5
		local flames = burst and 11 or math.ceil(4 * power)

		em:SetPos(p)

		for _ = 1, flames do
			local part = em:Add(mats.flame[math.random(#mats.flame)], p + VectorRand() * (burst and 4.5 or 3))

			if part then
				local sz = (burst and 1.5 or 1) * (0.6 + 0.4 * power)

				part:SetDieTime(math.Rand(0.4, 0.8) * (burst and 1.3 or 1))
				part:SetStartAlpha(235)
				part:SetEndAlpha(0)
				part:SetStartSize(math.Rand(7, 12) * sz)
				part:SetEndSize(math.Rand(1, 3))
				part:SetRoll(math.Rand(0, 360))
				part:SetRollDelta(math.Rand(-2, 2))
				part:SetColor(255, math.random(140, 210), math.random(30, 80))
				part:SetVelocity(Vector(math.Rand(-14, 14), math.Rand(-14, 14), math.Rand(45, 95) * (burst and 1.4 or 1)))
				part:SetGravity(Vector(0, 0, 35))
				part:SetAirResistance(35)
			end
		end

		if burst or n % 3 == 0 then
			local part = em:Add(mats.smoke[math.random(#mats.smoke)], p + Vector(0, 0, 3) + VectorRand() * 3)

			if part then
				part:SetDieTime(math.Rand(1.0, 1.8))
				part:SetStartAlpha(burst and 150 or 100 * (0.3 + 0.7 * power))
				part:SetEndAlpha(0)
				part:SetStartSize(math.Rand(5, 9))
				part:SetEndSize(math.Rand(22, 34))
				part:SetRoll(math.Rand(0, 360))
				part:SetRollDelta(math.Rand(-1, 1))
				part:SetColor(35, 33, 32)
				part:SetVelocity(Vector(math.Rand(-10, 10), math.Rand(-10, 10), math.Rand(35, 60)))
				part:SetGravity(Vector(0, 0, 20))
				part:SetAirResistance(60)
			end
		end

		if burst or n % 5 == 0 then
			for _ = 1, burst and 4 or 1 do
				local part = em:Add(mats.ember[math.random(#mats.ember)], p)

				if part then
					part:SetDieTime(math.Rand(0.6, 1.4))
					part:SetStartAlpha(255)
					part:SetEndAlpha(0)
					part:SetStartSize(math.Rand(1.5, 3))
					part:SetEndSize(0)
					part:SetColor(255, math.random(150, 200), 60)
					part:SetVelocity(VectorRand() * 60 + Vector(0, 0, math.Rand(40, 110)))
					part:SetGravity(Vector(0, 0, -60))
					part:SetAirResistance(10)
				end
			end
		end

		if DynamicLight then
			local dl = DynamicLight(vkey + 16384)

			if dl then
				dl.Pos = p + Vector(0, 0, 4)
				dl.r = 255
				dl.g = math.random(100, 140)
				dl.b = 30
				dl.Brightness = (burst and 4 or 2.2) * (0.4 + 0.6 * power)
				dl.Size = (burst and 220 or 150) + math.random(0, 40)
				dl.Decay = 900
				dl.DieTime = CurTime() + 0.15
			end
		end

		if n >= ticks then
			stop()
		end
	end)
end)

local SparkMats = nil

local function getSpark()
	if SparkMats then
		return SparkMats
	end

	SparkMats = { streak = {}, glow = {} }

	local function add(list, path)
		local ok, m = pcall(Material, path)

		if ok and m and not m:IsError() then
			list[#list + 1] = m
		end
	end

	add(SparkMats.streak, "effects/spark")

	if #SparkMats.streak == 0 then
		add(SparkMats.streak, "effects/yellowflare")
		add(SparkMats.streak, "sprites/glow04_noz")
	end

	add(SparkMats.glow, "effects/blueflare1")
	add(SparkMats.glow, "sprites/light_glow02_add")

	if #SparkMats.glow == 0 then
		add(SparkMats.glow, "sprites/glow04_noz")
	end

	return SparkMats
end

local function zap(wep, tip, power, n, mini)
	wep:SetupBones()

	local m = wep:GetBoneMatrix(0)
	local p = m and (m * tip) or wep:LocalToWorld(tip)

	if not mini or n % 3 == 0 then
		local ed = EffectData()
		ed:SetOrigin(p)
		ed:SetNormal(VectorRand())
		ed:SetMagnitude(1)
		ed:SetScale(1)
		ed:SetRadius(2)
		pcall(util.Effect, "ElectricSpark", ed)
	end

	local mats = getSpark()
	local em = ParticleEmitter(p, false)

	if em then
		for _ = 1, mini and math.floor(1.5 + 3 * power) or math.floor(3 + 4 * power) do
			local part = #mats.streak > 0 and em:Add(mats.streak[math.random(#mats.streak)], p)

			if part then
				part:SetDieTime(math.Rand(0.12, 0.3))
				part:SetStartAlpha(255)
				part:SetEndAlpha(0)
				part:SetStartSize(math.Rand(0.8, 1.5))
				part:SetEndSize(0.3)
				part:SetStartLength(math.Rand(2, 5))
				part:SetEndLength(math.Rand(5, 11))
				part:SetColor(185, 220, 255)
				part:SetVelocity(VectorRand() * math.Rand(50, 150) + Vector(0, 0, 15))
				part:SetGravity(Vector(0, 0, -280))
				part:SetAirResistance(8)
			end
		end

		local g = #mats.glow > 0 and (not mini or math.random() < 0.7) and em:Add(mats.glow[math.random(#mats.glow)], p)

		if g then
			g:SetDieTime(math.Rand(0.07, 0.13))
			g:SetStartAlpha(mini and 190 or 230)
			g:SetEndAlpha(0)
			g:SetStartSize((mini and math.Rand(3, 5) or math.Rand(5, 8)) * (0.7 + 0.3 * power))
			g:SetEndSize(1)
			g:SetRoll(math.Rand(0, 360))
			g:SetColor(150, 200, 255)
		end

		em:Finish()
	end

	if DynamicLight then
		local dl = DynamicLight(wep:EntIndex() + 24576 + (n % 4))

		if dl then
			dl.Pos = p
			dl.r = 140
			dl.g = 190
			dl.b = 255
			dl.Brightness = mini and (0.8 + math.random() * 0.8) * power or 2.5 * power
			dl.Size = mini and 90 or 110
			dl.Decay = 2000
			dl.DieTime = CurTime() + (mini and 0.1 or 0.08)
		end
	end
end

receive("mh2zg_shock", function()
	local idx = net.ReadUInt(16)
	local tip = Vector(net.ReadFloat(), net.ReadFloat(), net.ReadFloat())
	local power = net.ReadFloat()

	if not cv.gore:GetBool() or not cv.shock:GetBool() then
		return
	end

	local wep = Entity(idx)

	if not IsValid(wep) then
		return
	end

	for i = 0, power >= 1 and 2 or 1 do
		timer.Simple(i * 0.06, function()
			if IsValid(wep) then
				local ok, err = pcall(zap, wep, tip, power, i)

				if not ok then
					ErrorNoHalt("[Manhunt 2 Z-City gore] shock: " .. tostring(err) .. "\n")
				end
			end
		end)
	end
end)

local RUN_TICK = 0.07
local Running = 0

receive("mh2zg_shockrun", function()
	local idx = net.ReadUInt(16)
	local tip = Vector(net.ReadFloat(), net.ReadFloat(), net.ReadFloat())
	local dur = math.min(30, math.max(0.1, net.ReadFloat()))
	local w0, w1 = net.ReadFloat(), net.ReadFloat()

	if not cv.gore:GetBool() or not cv.shock:GetBool() or Running >= 3 then
		return
	end

	local wep = Entity(idx)

	if not IsValid(wep) then
		return
	end

	local id = "mh2zg_shockrun_" .. idx .. "_" .. math.random(1000000)
	local ticks = math.max(1, math.floor(dur / RUN_TICK))
	local n = 0

	Running = Running + 1

	timer.Create(id, RUN_TICK, ticks, function()
		n = n + 1

		local over = n >= ticks

		if IsValid(wep) then
			local power = w0 + (w1 - w0) * math.min(1, n / ticks)
			local ok, err = pcall(zap, wep, tip, power, n, true)

			if not ok then
				ErrorNoHalt("[Manhunt 2 Z-City gore] shock run: " .. tostring(err) .. "\n")
				over = true
			end
		else
			over = true
		end

		if over then
			timer.Remove(id)
			Running = math.max(0, Running - 1)
		end
	end)
end)

local function blast(p)
	for _ = 1, 2 do
		local ed = EffectData()
		ed:SetOrigin(p)
		ed:SetNormal(VectorRand())
		ed:SetMagnitude(3)
		ed:SetScale(2)
		ed:SetRadius(4)
		pcall(util.Effect, "ElectricSpark", ed)
	end

	local mats = getSpark()
	local em = ParticleEmitter(p, false)

	if em then
		for _ = 1, 22 do
			local part = #mats.streak > 0 and em:Add(mats.streak[math.random(#mats.streak)], p)

			if part then
				part:SetDieTime(math.Rand(0.15, 0.4))
				part:SetStartAlpha(255)
				part:SetEndAlpha(0)
				part:SetStartSize(math.Rand(1.2, 2))
				part:SetEndSize(0.4)
				part:SetStartLength(math.Rand(4, 9))
				part:SetEndLength(math.Rand(10, 20))
				part:SetColor(200, 230, 255)
				part:SetVelocity(VectorRand() * math.Rand(100, 260) + Vector(0, 0, 25))
				part:SetGravity(Vector(0, 0, -300))
				part:SetAirResistance(6)
			end
		end

		if #mats.glow > 0 then
			for i = 1, 3 do
				local g = em:Add(mats.glow[math.random(#mats.glow)], p)

				if g then
					g:SetDieTime(math.Rand(0.12, 0.2))
					g:SetStartAlpha(240)
					g:SetEndAlpha(0)
					g:SetStartSize(i == 1 and math.Rand(12, 16) or math.Rand(18, 30))
					g:SetEndSize(4)
					g:SetRoll(math.Rand(0, 360))
					g:SetColor(i == 1 and 255 or 170, i == 1 and 255 or 210, 255)
				end
			end
		end

		em:Finish()
	end

	if DynamicLight then
		local dl = DynamicLight(40001)

		if dl then
			dl.Pos = p
			dl.r = 190
			dl.g = 220
			dl.b = 255
			dl.Brightness = 5
			dl.Size = 260
			dl.Decay = 3000
			dl.DieTime = CurTime() + 0.15
		end
	end
end

receive("mh2zg_blast", function()
	local key = net.ReadUInt(16)

	if not cv.gore:GetBool() or not cv.shock:GetBool() then
		return
	end

	local e = Entity(key)

	if not IsValid(e) then
		return
	end

	local hb = lookup(e, "Head1")
	local p = hb and bonePoint(e, hb, Vector(4.2, 0, 0))

	if p then
		blast(p)
	end
end)

local NoHead = {}
local NOHEAD_SECS = 180
local nextScan = 0

local function headList(ent, hb)
	local list = { hb }

	local function down(b)
		for _, c in ipairs(ent:GetChildBones(b) or {}) do
			list[#list + 1] = c
			down(c)
		end
	end

	down(hb)

	return list
end

local function goneBones(self)
	local list = self.MH2ZG_hide

	if not self.MH2ZG_gone or not list then
		return
	end

	for _, b in ipairs(list) do
		local m = self:GetBoneMatrix(b)

		if m then
			local at = m:GetTranslation()

			m:Scale(vector_origin)
			m:SetTranslation(at)
			self:SetBoneMatrix(b, m)
		end
	end
end

local function applyGone(ent)
	local hb = ent.MH2ZG_hb

	if hb == nil then
		hb = lookup(ent, "Head1") or false
		ent.MH2ZG_hb = hb

		if hb then
			ent.MH2ZG_hide = headList(ent, hb)
		end
	end

	if not hb then
		return false
	end

	ent.MH2ZG_gone = true

	if not ent.MH2ZG_cb then
		ent.MH2ZG_cb = true
		ent:AddCallback("BuildBonePositions", goneBones)
	end

	local s = ent:GetManipulateBoneScale(hb)

	if s.x ~= 0 or s.y ~= 0 or s.z ~= 0 then
		ent:ManipulateBoneScale(hb, vector_origin)
	end

	return true
end

local function findHats(ent, entry)
	local hb = ent.MH2ZG_hb

	if not hb then
		return
	end

	local p = bonePoint(ent, hb, Vector(0, 0, 0))

	if not p then
		return
	end

	local vic = entry.vic ~= 0 and Entity(entry.vic)

	for _, c in ipairs(ents.FindByClass("class C_BaseFlex")) do
		if IsValid(c) and not c.MH2ZG_hat and not c.MH2ZG_main and not c.MH2ZG_ours and c ~= ent then
			local par = c:GetParent()

			if (not IsValid(par) or par == ent or par == vic) and not c:IsEffectActive(EF_BONEMERGE) and c:GetPos():DistToSqr(p) < 256 then
				c.MH2ZG_hat = true
				c.MH2ZG_hatOf = ent
				entry.hats[#entry.hats + 1] = c
			end
		end
	end
end

local function restore(entry, e)
	if not IsValid(e) then
		return
	end

	e.MH2ZG_gone = false

	local hb = e.MH2ZG_hb

	if hb and hb > 0 then
		e:ManipulateBoneScale(hb, Vector(1, 1, 1))
	end

	for i = #entry.hats, 1, -1 do
		local c = entry.hats[i]

		if not IsValid(c) then
			table.remove(entry.hats, i)
		elseif c.MH2ZG_hatOf == e then
			c:SetNoDraw(false)
			c:SetModelScale(1, 0)
			c.MH2ZG_hat = nil
			c.MH2ZG_hatOf = nil
			table.remove(entry.hats, i)
		end
	end
end

local function letGo(idx, entry, undo)
	entry.vic = 0

	if undo then
		for _, e in ipairs(entry.ents) do
			if IsValid(e) and e:EntIndex() ~= idx and NoHead[e:EntIndex()] == nil then
				restore(entry, e)
			end
		end
	end

	nextScan = 0
end

local function scan(now)
	for idx, entry in pairs(NoHead) do
		if now - entry.last > NOHEAD_SECS then
			NoHead[idx] = nil
		else
			local found, seen = {}, {}

			local function add(e)
				if IsValid(e) and not seen[e:EntIndex()] and not e:IsPlayer() and not e:IsNPC() and e:GetModel() and not e.MH2ZG_head then
					seen[e:EntIndex()] = true
					found[#found + 1] = e
				end
			end

			if not entry.dead then
				local e = Entity(idx)

				if IsValid(e) then
					entry.seen = true
					add(e)
				elseif entry.seen then
					entry.dead = true
				end
			end

			local vic = entry.vic ~= 0 and Entity(entry.vic)

			if IsValid(vic) and vic:IsPlayer() then
				if not vic:Alive() then
					entry.vicDied = true
				elseif entry.vicDied then
					letGo(idx, entry, false)
					vic = false
				end
			end

			if IsValid(vic) and vic:IsPlayer() then
				if isfunction(vic.GetRagdollEntity) then
					add(vic:GetRagdollEntity())
				end

				if hg and isfunction(hg.GetCurrentCharacter) then
					add(hg.GetCurrentCharacter(vic))
				end

				add(vic:GetNWEntity("FakeRagdoll"))
				add(vic:GetNWEntity("RagdollDeath"))
			end

			entry.ents = found

			for _, e in ipairs(found) do
				if applyGone(e) then
					findHats(e, entry)
				end
			end
		end
	end
end

local function keepGone()
	if next(NoHead) == nil then
		return
	end

	local now = CurTime()

	if now >= nextScan then
		nextScan = now + 0.4

		scan(now)
	end

	for _, entry in pairs(NoHead) do
		for _, e in ipairs(entry.ents) do
			if IsValid(e) then
				applyGone(e)
			end
		end

		for _, c in ipairs(entry.hats) do
			if IsValid(c) then
				if not c:GetNoDraw() then
					c:SetNoDraw(true)
				end

				if c:GetModelScale() > 0.02 then
					c:SetModelScale(0.01, 0)
				end
			end
		end
	end
end

receive("mh2zg_nohead", function()
	local idx, vic = net.ReadUInt(16), net.ReadUInt(16)
	local entry = NoHead[idx]

	if not entry then
		entry = { ents = {}, hats = {} }
		NoHead[idx] = entry
	end

	entry.vic = vic
	entry.last = CurTime()
	entry.dead = nil

	nextScan = 0
	pcall(keepGone)
end)

receive("mh2zg_fresh", function()
	local vic = net.ReadUInt(16)

	for idx, entry in pairs(NoHead) do
		if entry.vic == vic then
			letGo(idx, entry, true)
		end
	end
end)

hook.Add("PreDrawOpaqueRenderables", "mh2zg_nohead", function()
	local ok, err = pcall(keepGone)

	if not ok then
		NoHead = {}
		ErrorNoHalt("[Manhunt 2 Z-City gore] keeping the head gone: " .. tostring(err) .. "\n")
	end
end)

hook.Add("PostCleanupMap", "mh2zg_nohead", function()
	NoHead = {}
end)

concommand.Add("mh2zg_headinfo", function()
	local n = 0

	for idx, entry in pairs(NoHead) do
		n = n + 1

		print(string.format("[Manhunt 2 Z-City gore] body %d (victim %d), told %.1f s ago%s", idx, entry.vic, CurTime() - entry.last, entry.dead and ", it is gone" or ""))

		for _, e in ipairs(entry.ents) do
			local hb = e.MH2ZG_hb
			local s = hb and e:GetManipulateBoneScale(hb)

			print(string.format("   %s  %s  head bone %s  scale %s  collapsed in the bones: %s  shown: %s", tostring(e), e:GetModel() or "?", tostring(hb), s and tostring(s) or "-", tostring(e.MH2ZG_gone == true), tostring(not e:GetNoDraw())))
		end

		print(string.format("   %d hat / mask model(s) hidden", #entry.hats))
	end

	if n == 0 then
		print("[Manhunt 2 Z-City gore] no head has been taken off since the map started (or the last one was more than " .. NOHEAD_SECS .. " s ago)")
	end
end)
