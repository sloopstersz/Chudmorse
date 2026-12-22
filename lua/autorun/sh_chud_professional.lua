-- Professional: the traitor skillset that used to be called Brawler (its id in saved loadouts is still "brawler").
--   Bare hands: ALT + E behind somebody grabs him in a choke hold, E is a takedown, right mouse button lets go.
--   Any weapon, guns included: hold ALT + E behind somebody and let go to execute him. The longer it is held the worse
--   the execution gets (white, yellow, red). Let go in the air for a jump execution.
-- The rest is in server/sv_chud_professional.lua, client/cl_chud_professional.lua and _weapon.lua, entities/chud_takedown.lua.
--
-- Animations, all used with their files built into Chudmorse:
--   choke hold and unarmed takedowns: Cyberpunk takedowns by squidgystuff (Workshop 3857335335)
--   Manhunt 1 executions: fzkcpp / fuzyaka (Workshop 3782848810)
--   Manhunt 2 executions: MiauShow (Workshop 3851877880)

ChudPro = ChudPro or {}
local P = ChudPro

P.SUBROLE = "traitor_brawler"
local MODES = { hmcd = true, chaos = true }

-- made on both sides, the clients draw the prompts by it
CreateConVar("chud_prof_range", "90", bit.bor(FCVAR_ARCHIVE, FCVAR_REPLICATED), "How close (inches) to the victim an execution can be started", 60, 200)

function P.Is(ply)
	if not IsValid(ply) or not ply:IsPlayer() then return false end
	if ply:GetNWBool("ChudProTest", false) then return true end
	if ply.SubRole ~= P.SUBROLE then return false end
	return MODES[zb and (zb.CROUND_MAIN or zb.CROUND) or ""] == true
end

function P.HasHands(ply)
	local wep = ply:GetActiveWeapon()
	local cls = IsValid(wep) and wep:GetClass() or ""
	return cls == "weapon_hands_sh" or cls == "weapon_hg_coolhands"
end

------------------------------------------------------------------------------------------------------------------------
-- Which weapon plays which executions
------------------------------------------------------------------------------------------------------------------------
P.Stages = { "white", "yellow", "red" }

local function set(list, keys)
	for _, cls in ipairs(list) do MH2Z.ClassWeapons[cls] = keys end
end

if istable(MH2Z) and istable(MH2Z.ClassWeapons) then
	set({ "weapon_buck200knife", "weapon_combatknife", "weapon_pocketknife", "weapon_sogknife", "weapon_melee" }, { "razor", "pen", "shard" })
	set({ "weapon_hg_glassshard", "weapon_hg_glassshard_taped" }, { "shard" })
	set({ "weapon_hg_bottle", "weapon_hg_bottlebroken" }, { "milkbottle" })
	set({ "weapon_bat", "weapon_metalbat", "weapon_wirebat", "weapon_chair_leg", "weapon_table_leg" }, { "bat", "mace" })
	set({ "weapon_leadpipe", "weapon_hg_tonfa", "weapon_gymnasticstick", "weapon_hg_nunchuks" }, { "bj", "flashlight" })
	set({ "weapon_tpik_microphone" }, { "flashlight" })
	set({ "weapon_hammer", "weapon_hg_mug", "weapon_brick", "weapon_tungsten", "weapon_cube", "weapon_fizzy", "weapon_fizzyweak" }, { "hammer" })
	set({ "weapon_hg_crowbar", "weapon_hg_crowbar_gordon" }, { "crowbar" })
	set({ "weapon_hg_stunstick", "weapon_jailbird" }, { "stunprod" })
	set({ "weapon_hg_sledgehammer", "weapon_ram", "weapon_hg_extinguisher" }, { "sledgehammer" })
	set({ "weapon_hg_shovel", "weapon_hg_spear", "weapon_hg_spear_knife", "weapon_hg_spear_pro" }, { "shovel" })
	set({ "weapon_hatchet", "weapon_tomahawk", "weapon_hg_axe" }, { "fireaxe" })
	set({ "weapon_hg_machete" }, { "cleaver", "katana" })
	set({ "weapon_pan" }, { "mace" })
	set({ "weapon_chainsaw" }, { "circularsaw", "hedgetrimmer" })
	set({ "weapon_traitor_poison1" }, { "syringe" })
	set({ "weapon_revolver2", "weapon_revolver357", "weapon_revolverm500" }, { "sixshooter" })
	set({ "weapon_tranquilizer", "weapon_taser", "weapon_chud_zeus" }, { "tranqgun" })
	set({ "weapon_ar_pistol", "weapon_draco", "weapon_dracovska", "weapon_osipr", "weapon_mp5", "weapon_mp540", "weapon_mp5_custom", "weapon_mp5a5",
		"weapon_mp5eod", "weapon_mp5k", "weapon_mp5sd6", "weapon_mp5sd6_custom", "weapon_mp7", "weapon_ro635" }, { "assaultrifle" })
	set({ "weapon_tec9", "weapon_colt9mm" }, { "uzi" })
	set({ "weapon_50beowulf" }, { "assaultrifle" })
end

-- everything else goes by its spawn menu category, so new weapons work as soon as they are added
local CATEGORY = {
	["Weapons - Pistols"] = { "onehandgun" },
	["Weapons - Assault Rifles"] = { "assaultrifle" },
	["Weapons - Carbines"] = { "assaultrifle" },
	["Weapons - Machineguns"] = { "assaultrifle" },
	["Weapons - Machine-Pistols"] = { "uzi" },
	["Weapons - Shotguns"] = { "shotgun" },
	["Weapons - Sniper Rifles"] = { "twohandgun" },
	["Weapons - Tungsten Cubes"] = { "hammer" },
}

local function melee(stored)
	local slash = stored.DamageType == DMG_SLASH
	if stored.TwoHanded then return slash and { "fireaxe" } or { "bat", "mace" } end
	return slash and { "razor", "pen" } or { "bj", "flashlight" }
end

-- Manhunt 2 weapons whose executions this class plays, nil for none
function P.Keys(cls)
	if not istable(MH2Z) or not MH2Z.ClassWeapons or MH2Z.IsBare(cls) then return end
	if MH2Z.ClassWeapons[cls] then return MH2Z.ClassWeapons[cls] end

	local stored = weapons.GetStored(cls)
	if stored then
		if CATEGORY[stored.Category or ""] then return CATEGORY[stored.Category] end
		if stored.Category == "Weapons - Melee" then return melee(stored) end
	end

	return MH2Z.KeysFor(cls)
end

-- Manhunt 1 executions of this class for one stage. They come as "<weapon>_Sneak_Attack2", 3 and 4: hasty, violent, gruesome.
function P.OldKills(cls, tier)
	local out = {}
	if not istable(MH) or not MH.Kills or string.StartWith(cls, "weapon_mh2_") then return out end

	local only = MH.KillsFor and MH.KillsFor[cls]
	local fams = MH.ByWeapon and MH.ByWeapon[cls] or MH.GuessFams and MH.GuessFams(cls)

	for _, name in ipairs(only or {}) do
		if string.EndsWith(name, tostring(tier + 1)) then out[#out + 1] = name end
	end

	if not only then
		for _, fam in ipairs(fams or {}) do
			local name = fam .. "_Sneak_Attack" .. (tier + 1)
			if MH.Kills[name] then out[#out + 1] = name end
		end
	end

	return out
end

function P.CanExecuteWith(cls)
	if P.Keys(cls) then return true end
	for tier = 1, 3 do
		if #P.OldKills(cls, tier) > 0 then return true end
	end
	return false
end

------------------------------------------------------------------------------------------------------------------------
-- The choke hold: both people are posed at one origin with one clock. a = the man's model, v = the woman's.
-- start / stand: where the attacker's feet are at the first and the last frame, seen from that origin (forward, left)
------------------------------------------------------------------------------------------------------------------------
P.Rigs = { a = "models/chudmorse/professional/takedown_m.mdl", v = "models/chudmorse/professional/takedown_w.mdl" }

local CLIPS = {
	grab = { n = 31 }, hold = { n = 121 }, hold_walk = { n = 167 }, struggle = { n = 93 },
	kill_1 = { n = 91, snap = 17, limp = 63, done = 66 },
	kill_2 = { n = 68, snap = 19, limp = 39, done = 51 },
	kill_3 = { n = 74, snap = 29, limp = 42, done = 62 },
}
local FEET = { -- by the attacker's model
	a = { grab = { -22.93, 1.19, -20.85, 1.94 }, hold = { -22.29, 2.00 }, hold_walk = { -20.58, 1.77 }, struggle = { -20.85, 1.94 },
		kill_1 = { -20.85, 1.95, -22.93, 1.19 }, kill_2 = { -20.85, 1.95, -10.37, 1.19 }, kill_3 = { -20.85, 1.95, -11.26, 1.04 } },
	v = { grab = { -24.61, 1.98, -21.67, 1.99 }, hold = { -21.66, 1.98 }, hold_walk = { -21.48, 1.57 }, struggle = { -21.67, 1.99 },
		kill_1 = { -21.67, 1.99, -24.61, 1.98 }, kill_2 = { -20.17, 1.92, -9.70, 1.19 }, kill_3 = { -20.17, 1.92, -10.58, 1.01 } },
}
P.Kills = { "kill_1", "kill_2", "kill_3" }
P.FPS = 30
P.WALK = 30.2 -- units per second the walking clip covers
P.Free = { grab = true, hold = true } -- clips in which the pair moves with the attacker; a takedown stays where it began

function P.Clip(name) return CLIPS[name] end
function P.Duration(name) return (CLIPS[name].n - 1) / P.FPS end

-- "" man on woman, _aa man on man, _vv woman on woman, _va woman on man
function P.SetOf(attacker, victim)
	local a = ThatPlyIsFemale and ThatPlyIsFemale(attacker) and "v" or "a"
	local v = ThatPlyIsFemale and ThatPlyIsFemale(victim) and "v" or "a"
	return a .. v == "av" and "" or "_" .. a .. v
end

function P.Sides(set)
	if set == "" then return "a", "v" end
	return string.sub(set, 2, 2), string.sub(set, 3, 3)
end

function P.Sequence(clip, set, role) return "cyberpunk_" .. clip .. set .. "_" .. role end

-- the pair's origin for an attacker standing here, and the other way round
function P.Origin(feet, yaw, clip, set, last)
	local f = FEET[P.Sides(set)][clip]
	local x, y = f[last and 3 or 1] or f[1], f[last and 4 or 2] or f[2]
	local ang = Angle(0, yaw, 0)
	return feet - ang:Forward() * x + ang:Right() * y
end

function P.Feet(origin, yaw, clip, set, last)
	local f = FEET[P.Sides(set)][clip]
	local x, y = f[last and 3 or 1] or f[1], f[last and 4 or 2] or f[2]
	local ang = Angle(0, yaw, 0)
	return origin + ang:Forward() * x - ang:Right() * y
end

-- the pair somebody is in right now: entity, true when he is the attacker
function P.PairOf(ply)
	if not IsValid(ply) then return end
	local e = ply:GetNWEntity("ChudProPair")
	if not IsValid(e) or not e.GetClip then return end
	return e, e:GetAttacker() == ply
end

------------------------------------------------------------------------------------------------------------------------
-- Who can be grabbed
------------------------------------------------------------------------------------------------------------------------
P.REACH = 85

function P.OwnerOf(ent)
	if not IsValid(ent) then return end
	if ent:IsPlayer() then return ent end
	if ent:IsRagdoll() then
		local ply = hg and hg.RagdollOwner and hg.RagdollOwner(ent) or ent.ply
		if not IsValid(ply) then ply = ent:GetNWEntity("ply") end
		if IsValid(ply) and ply:IsPlayer() then return ply end
	end
end

function P.Behind(ply, target)
	local d = ply:GetPos() - target:GetPos()
	d.z = 0
	if d:LengthSqr() < 1 then return true end
	return d:GetNormalized():Dot(Angle(0, target:EyeAngles().y, 0):Forward()) <= -0.4
end

-- the living player he looks at, and his body when he is lying down
function P.Target(ply, reach)
	local tr = hg and hg.eyeTrace and hg.eyeTrace(ply, reach)
	if not tr then return end
	local who = P.OwnerOf(tr.Entity)

	if not who then
		local start = tr.StartPos
		tr = util.TraceHull({ start = start, endpos = start + ply:GetAimVector() * reach, filter = { ply, ply.FakeRagdoll },
			mins = Vector(-5, -5, -5), maxs = Vector(5, 5, 5), mask = MASK_SHOT })
		who = P.OwnerOf(tr.Entity)
	end

	if not who or who == ply or not who:Alive() then return nil, nil, tr end
	local rag = who.FakeRagdoll
	if not IsValid(rag) then rag = who:GetNWEntity("FakeRagdoll") end
	return who, IsValid(rag) and rag or nil, tr
end

function P.CanGrab(ply, who, rag)
	if not IsValid(who) then return false end
	if who.InVehicle and who:InVehicle() then return false end
	if P.PairOf(who) or P.PairOf(ply) then return false end
	local now = CurTime()
	if who:GetNWFloat("MH2Z_Kill", 0) > now or who:GetNWFloat("MH_Kill", 0) > now then return false end
	local at = rag and rag:GetPos() or who:GetPos()
	if at:DistToSqr(ply:GetPos()) > P.REACH * P.REACH then return false end
	return rag ~= nil or P.Behind(ply, who)
end

------------------------------------------------------------------------------------------------------------------------
-- Walking with somebody in the arm (both sides: movement is predicted)
------------------------------------------------------------------------------------------------------------------------
hook.Add("HG_MovementCalc_2", "ChudProfessional", function(mul, ply)
	local e, attacker = P.PairOf(ply)
	if e and attacker then mul[1] = mul[1] * (P.Free[e:GetClip()] and 0.3 or 0.01) end
end)

P.MOVE_KEYS = bit.bor(IN_FORWARD, IN_BACK, IN_MOVELEFT, IN_MOVERIGHT)

hook.Add("StartCommand", "ChudProfessional", function(ply, cmd)
	local e, attacker = P.PairOf(ply)
	if not e then return end

	cmd:RemoveKey(IN_ATTACK)
	cmd:RemoveKey(IN_RELOAD)
	if not attacker then
		cmd:RemoveKey(IN_ATTACK2)
		cmd:ClearMovement()
		return
	end

	cmd:RemoveKey(IN_JUMP)
	cmd:RemoveKey(IN_DUCK)
	cmd:RemoveKey(IN_SPEED)
	-- without a movement key he stands still (the game itself steers players out of each other, and these two overlap)
	if e:GetClip() ~= "hold" or bit.band(cmd:GetButtons(), P.MOVE_KEYS) == 0 then cmd:ClearMovement() end
end)

hook.Add("PlayerCanLegAttack", "ChudProfessional", function(ply)
	if P.PairOf(ply) then return false end
end)

-- The one he holds takes up room in front of him too: when he walks or turns into a wall he is moved back out.
local LOW, HIGH = Vector(-11, -11, 18), Vector(11, 11, 62)
local OUT = 35 -- units per second; faster looks like being shoved
local PASS = { [COLLISION_GROUP_WEAPON] = true, [COLLISION_GROUP_WORLD] = true, [COLLISION_GROUP_DEBRIS] = true, [COLLISION_GROUP_DEBRIS_TRIGGER] = true,
	[COLLISION_GROUP_IN_VEHICLE] = true, [COLLISION_GROUP_PASSABLE_DOOR] = true }
local function solid(e)
	return not (e:IsPlayer() or e:IsNPC() or e:IsRagdoll() or e:IsWeapon() or e:GetClass() == "chud_takedown" or PASS[e:GetCollisionGroup()])
end

local function onFloor(ply)
	if not ply:OnGround() then return false end
	local g = ply:GetGroundEntity()
	return not IsValid(g) -- a lift or a train may carry him
end

hook.Add("SetupMove", "ChudProfessional", function(ply, mv)
	local e, attacker = P.PairOf(ply)
	if not e or not attacker then ply.ChudProFrom, ply.ChudProAt = nil, nil return end

	local at = mv:GetOrigin()
	-- pushed by something between two moves (server only, a client goes over old moves again)
	if SERVER and ply.ChudProAt and onFloor(ply) then
		local d = at - ply.ChudProAt
		d.z = 0
		local len = d:LengthSqr()
		if len > 0.01 and len < 64 * 64 then
			at = Vector(ply.ChudProAt.x, ply.ChudProAt.y, at.z)
			mv:SetOrigin(at)
		end
	end
	ply.ChudProFrom = at
end)

hook.Add("FinishMove", "ChudProfessional", function(ply, mv)
	local e, attacker = P.PairOf(ply)
	if not e or not attacker then return end

	-- he only goes where his own keys take him
	local from = ply.ChudProFrom
	if from and onFloor(ply) and (e:GetClip() ~= "hold" or bit.band(mv:GetButtons(), P.MOVE_KEYS) == 0) then
		mv:SetOrigin(Vector(from.x, from.y, mv:GetOrigin().z))
		mv:SetVelocity(Vector(0, 0, mv:GetVelocity().z))
	end
	if SERVER then ply.ChudProAt = mv:GetOrigin() end
	if not P.Free[e:GetClip()] then return end

	local fwd = Angle(0, mv:GetMoveAngles().y, 0):Forward()
	local at, vel, room, moved = mv:GetOrigin(), mv:GetVelocity(), OUT * FrameTime(), false

	for _ = 1, 2 do
		local to = at + fwd * 18
		local t = util.TraceHull({ start = at, endpos = to, mins = LOW, maxs = HIGH, mask = MASK_SOLID, filter = solid })
		if not t.Hit or t.StartSolid or t.HitNormal.z > 0.7 then break end

		local n = Vector(t.HitNormal.x, t.HitNormal.y, 0)
		if n:Length2D() < 0.1 or room <= 0 then break end
		n:Normalize()

		local deep = (t.HitPos - to):Dot(n)
		if deep <= 0.05 then break end

		local step = math.min(deep, room)
		local low, high = ply:GetHull()
		local b = util.TraceHull({ start = at, endpos = at + n * step, mins = low, maxs = high, mask = MASK_PLAYERSOLID, filter = solid })
		if not b.StartSolid then at, moved = b.HitPos, true end

		room = room - step
		local into = vel:Dot(n)
		if into < 0 then vel = vel - n * into end
	end

	if moved then
		mv:SetOrigin(at)
		mv:SetVelocity(vel)
		if SERVER then ply.ChudProAt = at end
	end
end)

------------------------------------------------------------------------------------------------------------------------
-- The Workshop originals. Somebody who is subscribed to them (or has them in the server's collection) runs them next to
-- this: the takedown addon then grabs people and picks up every ragdoll with E, in the middle of a choke hold too, and
-- the Manhunt 2 one puts its taunts, triangles and camera on the screen. Everything of theirs that acts is taken out.
------------------------------------------------------------------------------------------------------------------------
local ORIGINALS = {
	cyberpunk_carry = { "KeyPress", "PlayerUse", "PlayerSwitchWeapon", "DoPlayerDeath", "PlayerDisconnected", "PreCleanupMap",
		"StartCommand", "SetupMove", "FinishMove", "PrePlayerDraw", "PlayerBindPress", "CalcView", "Think", "PreDrawViewModel",
		"InputMouseApply", "HUDPaint", "PopulateToolMenu" },
	cyberpunk_carry_catch = { "PostRender" },
	cyberpunk_carry_sounds = { "InitPostEntity" },
	mh2z_taunt = { "Think", "HUDPaint", "OnScreenSizeChanged" },
	mh2z_triangles = { "PostDrawTranslucentRenderables" },
	mh2z_cam = { "RenderScene", "Think", "ShutDown", "PostCleanupMap" },
	mh2z_camfix = { "RenderScene", "InitPostEntity" },
	mh2z_wpos = { "Think" },
	mh2z_kpos_hold = { "Think" },
	mh2z_kpos_save = { "ShutDown" },
	mh2z_self_quiet = { "ChatText" },
	mh2z_self_gate = { "InitPostEntity" },
	mh2z_menu = { "PopulateToolMenu" },
}

function P.DropOriginals()
	-- remembered: this runs a few times, their files are not all loaded at the first one
	local found = P.Originals or {}
	P.Originals = found
	local function has(name)
		if SERVER and not found[name] then
			print("[Professional] " .. name .. " is running from the Workshop too. It is built into Chudmorse already, so its own controls were switched off. Better to unsubscribe from it / take it out of the collection.")
		end
		found[name] = true
	end
	if istable(CPC) and CPC.Clips then has("Cyberpunk takedowns (3857335335)") end
	if istable(MH2Z) and (MH2Z.Cams or MH2Z.Taunts or MH2Z.KPos) then has("Manhunt 2 executions (3851877880)") end
	if not next(found) then return end

	for id, events in pairs(ORIGINALS) do
		for _, event in ipairs(events) do hook.Remove(event, id) end
	end
	timer.Remove("mh2z_self_gate")
	if istable(MH2Z) then MH2Z.Cams = nil end
end

P.DropOriginals()
hook.Add("Initialize", "ChudProOriginals", P.DropOriginals)
hook.Add("InitPostEntity", "ChudProOriginals", P.DropOriginals)
timer.Create("ChudProOriginals", 5, 3, P.DropOriginals) -- and after a Lua refresh
