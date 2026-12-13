--;; ===================================
--;; Chudmorse CO-OP story support (server)
--;; - story characters cannot die; if a player other than Gordon keeps hitting one, the
--;;   character pauses, fights back (gun, or a Dragon / default martial arts move; the disarm
--;;   if the player is armed), then goes back to exactly where they were and carries on
--;; - the third time they are angered, whoever did it is disintegrated with a laser and the count starts again
--;; - Dog's catch game cannot get stuck or lose its prop
--;; - outputs of replaced pickups, single-player teleports, vehicles, relationships
--;; ===================================
hg = hg or {}
hg.CoopStory = hg.CoopStory or {}
local S = hg.CoopStory
local C = zb.CoopCampaign

local cvRetaliate = CreateConVar("zb_coop_story_retaliate", "1", FCVAR_ARCHIVE, "Story characters fight back when a player other than Gordon attacks them", 0, 1)
local cvGordon = CreateConVar("zb_coop_story_retaliate_gordon", "0", FCVAR_ARCHIVE + FCVAR_NOTIFY, "Story characters also defend themselves against Gordon", 0, 1)
local cvShot = CreateConVar("zb_coop_story_shot_damage", "16", FCVAR_ARCHIVE, "Damage per bullet when a story character shoots back", 0, 200)
local cvMelee = CreateConVar("zb_coop_story_move_damage", "40", FCVAR_ARCHIVE, "Damage of a story character's martial arts move", 0, 200)

local cvHits = CreateConVar("zb_coop_story_hits", "3", FCVAR_ARCHIVE, "Hits from one player before a story character defends themselves", 1, 20)
local cvLaser = CreateConVar("zb_coop_story_laser_after", "3", FCVAR_ARCHIVE, "Which time a story character is angered brings the laser: 3 = the third (0 = never)", 0, 20)

util.AddNetworkString("coop_story_laser")
util.AddNetworkString("coop_story_reached") -- the banner at the top of the screen (cl_coop.lua)
local LASER_CHARGE, LASER_BEAM = 0.7, 0.5 -- seconds of aiming, then of firing (cl_coop_laser.lua)
local HIT_GAP = 0.25     -- a shotgun blast or a burst is one hit
local HIT_MEMORY = 20    -- seconds until earlier hits are forgiven

local RETALIATE_COOLDOWN = 4
local RUN_SPEED = 240
local REACH = 68

local function Active() return C.IsActive() end

--;; ---------- what the map says about its entities ----------
local STORY = {
    npc_alyx = true, npc_barney = true, npc_eli = true, npc_kleiner = true, npc_mossman = true,
    npc_monk = true, npc_dog = true, npc_magnusson = true, npc_odessa = true, npc_breen = true,
    npc_gman = true, npc_fisherman = true,
}
-- These only count when the map's scripts use them by name.
local MAYBE_STORY = {npc_citizen = true, npc_vortigaunt = true}

-- Nobody has to fight the police here, and their scenes (the officer who opens the door for Barney, the
-- gates, the checkpoint) carry the map. So every one of them counts as a story character.
local COP_MAPS = {d1_trainstation_01 = true}

S.ScriptNames = S.ScriptNames or {}
S.Autos = S.Autos or {}     -- logic_auto entities of the current map build
S.Pickups = S.Pickups or {} -- replaced weapons the story is waiting for

local ACTOR_KEYS = {
    scripted_sequence = {m_iszentity = true},
    aiscripted_schedule = {m_iszentity = true},
    ai_goal_lead = {actor = true},
    ai_goal_follow = {actor = true},
    ai_goal_standoff = {actor = true},
    logic_choreographed_scene = {target1 = true, target2 = true, target3 = true, target4 = true, target5 = true, target6 = true, target7 = true, target8 = true},
}

local function KeepsOutputs(class)
    return class == "trigger_once" or class == "logic_relay" or string.StartWith(class, "weapon_") or string.StartWith(class, "item_") or string.StartWith(class, "prop_physics")
end

hook.Add("EntityKeyValue", "Coop_StoryKeys", function(ent, key, value)
    local class, low = ent:GetClass(), string.lower(key)

    local actor = ACTOR_KEYS[class]
    if actor and actor[low] and value ~= "" then
        local name = string.lower(value)
        S.ScriptNames[name] = true
        ent.CoopActors = ent.CoopActors or {}
        ent.CoopActors[name] = true
    elseif class == "logic_auto" then
        if low == "globalstate" then
            ent.CoopGlobal = value
        elseif string.StartWith(low, "on") then
            ent.CoopOutputs = ent.CoopOutputs or {}
            table.insert(ent.CoopOutputs, {key = key, low = low, value = value})
            S.Autos[ent] = true
        end
    elseif class == "point_teleport" and low == "target" then
        ent.CoopTarget = string.lower(value)
    elseif low == "ondeath" and MAYBE_STORY[class] then
        ent.CoopMayDie = true -- the story reacts to this one dying, so leave it mortal
    elseif class == "trigger_once" and (low == "startdisabled" or low == "filtername") then
        ent["Coop_" .. low] = value
    elseif string.StartWith(low, "on") and KeepsOutputs(class) then
        ent.CoopOutputs = ent.CoopOutputs or {}
        table.insert(ent.CoopOutputs, {key = key, low = low, value = value})
    end
end)

local function NameMatches(names, name)
    if name == "" then return false end
    if names[name] then return true end
    for pattern in pairs(names) do
        if string.EndsWith(pattern, "*") and string.StartWith(name, string.sub(pattern, 1, -2)) then return true end
    end
    return false
end

function S.IsStory(npc)
    if not IsValid(npc) or not npc:IsNPC() then return false end
    local class = npc:GetClass()
    if STORY[class] then return true end
    if class == "npc_metropolice" then return COP_MAPS[C.MapName()] == true end
    if not MAYBE_STORY[class] or npc.CoopMayDie then return false end
    return NameMatches(S.ScriptNames, string.lower(npc:GetName() or ""))
end

--;; ---------- firing outputs that the engine no longer can ----------
local function FireOutputs(outputs, wanted, activator, caller)
    for _, out in ipairs(outputs or {}) do
        if wanted[out.low] then
            local sep = string.find(out.value, "\27", 1, true) and "\27" or ","
            local part = string.Explode(sep, out.value)
            local target, input, param, delay = string.lower(part[1] or ""), part[2], part[3] or "", tonumber(part[4]) or 0
            if input and input ~= "" then
                local list
                if target == "!activator" or target == "!player" then
                    list = {activator}
                elseif target == "!self" or target == "!caller" then
                    list = {caller}
                else
                    list = ents.FindByName(target)
                    if #list == 0 then list = ents.FindByClass(target) end
                end
                for _, ent in ipairs(list) do
                    if IsValid(ent) then ent:Fire(input, param, delay, activator, caller) end
                end
            end
        end
    end
end

-- sv_util swaps Half-Life weapons for ours. Keep the name and what picking it up should trigger.
hook.Add("ZB_EntReplaced", "Coop_KeepOutputs", function(old, new)
    if not Active() or not IsValid(new) then return end
    new.CoopOutputs = old.CoopOutputs
    new.CoopReplaced = true
    if new.CoopOutputs then S.Pickups[new] = true end
    local name = old.GetName and old:GetName() or ""
    if name ~= "" then new:SetName(name) end
end)

local PICKUP = {onplayerpickup = true, oncacheinteraction = true, onplayeruse = true}
function S.FirePickup(wep, ply)
    S.Pickups[wep] = nil
    if not wep.CoopOutputs or not wep.CoopReplaced or not Active() then return end
    local outputs = wep.CoopOutputs
    wep.CoopOutputs = nil
    FireOutputs(outputs, PICKUP, ply, wep)
end
hook.Add("WeaponEquip", "Coop_PickupOutputs", S.FirePickup)

-- Somebody who already carries that weapon never picks it up, so walking up to it counts.
local function WatchPickups()
    for wep in pairs(S.Pickups) do
        if not IsValid(wep) then
            S.Pickups[wep] = nil
        elseif not IsValid(wep:GetOwner()) then
            for _, ply in player.Iterator() do
                if C.IsFriendly(ply) and ply:HasWeapon(wep:GetClass()) and ply:GetPos():DistToSqr(wep:GetPos()) < 64 * 64 then
                    S.FirePickup(wep, ply)
                    break
                end
            end
        end
    end
end

-- "OnMapTransition" is what a map does when you walk in from the previous one. The server loads every
-- map fresh, so the engine never fires it and whatever it should start stays off.
local cvTransition = CreateConVar("zb_coop_map_transition", "1", FCVAR_ARCHIVE, "Run what Half-Life 2 maps do when the player arrives from the previous map", 0, 1)
local TRANSITION = {onmaptransition = true}
local ALREADY = {onmapspawn = true, onnewgame = true, onmultinewmap = true, onmultinewround = true}

local function FireTransition()
    if not cvTransition:GetBool() or not C.Index or C.Index <= 1 then return end
    local done, run = {}, {}
    for _, auto in ipairs(S.AutoList or {}) do
        if auto.global == "" or game.GetGlobalState(auto.global) == GLOBAL_ON then
            for _, out in ipairs(auto.outputs) do
                -- The same target and input from OnMapSpawn has already run.
                local part = string.Explode(string.find(out.value, "\27", 1, true) and "\27" or ",", string.lower(out.value))
                out.id = (part[1] or "") .. "\n" .. (part[2] or "") .. "\n" .. (part[3] or "")
                if ALREADY[out.low] then done[out.id] = true end
                if TRANSITION[out.low] then run[#run + 1] = out end
            end
        end
    end
    local list = {}
    for _, out in ipairs(run) do
        if not done[out.id] then
            done[out.id] = true
            list[#list + 1] = out
        end
    end
    local who = player.GetAll()[1] or NULL
    FireOutputs(list, TRANSITION, who, game.GetWorld())
end

--;; ---------- single-player teleports move the whole team ----------
hook.Add("AcceptInput", "Coop_TeamTeleport", function(ent, input)
    if not IsValid(ent) or ent:GetClass() ~= "point_teleport" or string.lower(input or "") ~= "teleport" then return end
    if not Active() or (ent.CoopTarget ~= "!player" and ent.CoopTarget ~= "player") then return end
    local pos, ang = ent:GetPos(), ent:GetAngles()
    local onlyGordon = S.Wait ~= nil
    timer.Simple(0, function()
        local i = 0
        for _, ply in player.Iterator() do
            if C.IsFriendly(ply) and not S.IsWaiting(ply) then
                i = i + 1
                S.Bring(ply, pos, i - 1, ang.y)
            end
        end
    end)
    if onlyGordon then return true end -- the engine would move the first player on the server
end)

function S.Bring(ply, pos, slot, yaw)
    if ply:InVehicle() then ply:ExitVehicle() end
    if IsValid(ply.FakeRagdoll) and hg.FakeUp then hg.FakeUp(ply, true, true) end
    C.Place(ply, pos, slot, yaw)
end

--;; ---------- relationships ----------
local RESISTANCE = {
    npc_barney = true, npc_citizen = true, npc_dog = true, npc_eli = true, npc_kleiner = true,
    npc_magnusson = true, npc_monk = true, npc_mossman = true, npc_odessa = true,
    npc_vortigaunt = true, npc_alyx = true, npc_fisherman = true,
}

-- Changing class used to leave the resistance hating a player, Gordon included.
function S.FixRelations(ply)
    if not C.IsFriendly(ply) then return end
    hook.Remove("OnEntityCreated", "relation_shipdo" .. ply:EntIndex())
    for _, npc in ipairs(ents.FindByClass("npc_*")) do
        if RESISTANCE[npc:GetClass()] and npc:IsNPC() then
            npc:AddEntityRelationship(ply, D_LI, 99)
            if npc:GetEnemy() == ply then npc:SetEnemy(NULL) npc:ClearEnemyMemory() end
        end
    end
end

hook.Add("OnEntityCreated", "Coop_StoryNPC", function(ent)
    if not ent:IsNPC() then return end
    timer.Simple(0.2, function()
        if not IsValid(ent) or not Active() then return end
        if RESISTANCE[ent:GetClass()] then
            for _, ply in player.Iterator() do
                if C.IsFriendly(ply) then ent:AddEntityRelationship(ply, D_LI, 99) end
            end
        end
        if S.IsStory(ent) and ent.organism then ent.organism.godmode = true end
    end)
end)

--;; ===================================
--;; Fighting back
--;; The character's own thinking is frozen while this code drives them, so whatever
--;; script they were in is simply paused and resumes from the same spot afterwards.
--;; ===================================
S.Fights = S.Fights or {}
local Fights = S.Fights

local HL2_GUNS = {
    weapon_alyxgun = true, weapon_pistol = true, weapon_smg1 = true, weapon_ar2 = true, weapon_shotgun = true,
    weapon_357 = true, weapon_annabelle = true, weapon_crossbow = true,
}

local function GunOf(npc)
    local wep = npc.GetActiveWeapon and npc:GetActiveWeapon()
    if not IsValid(wep) then return end
    local class = wep:GetClass()
    if HL2_GUNS[class] or weapons.IsBasedOn(class, "homigrad_base") then return wep end
end

local function Body(ply)
    return IsValid(ply.FakeRagdoll) and ply.FakeRagdoll or ply
end

local function PickSequence(npc, acts)
    for _, act in ipairs(acts) do
        local seq = npc:SelectWeightedSequence(act)
        if seq and seq > 0 then return seq end
    end
end

local function Play(npc, seq)
    if not seq or npc:GetSequence() == seq then return end
    npc:ResetSequence(seq)
    npc:SetCycle(0)
    npc:SetPlaybackRate(1)
end

local function Freeze(npc) npc:AddEFlags(EFL_NO_THINK_FUNCTION) end

local function SetHidden(npc, hidden)
    npc:SetNoDraw(hidden)
    local wep = npc.GetActiveWeapon and npc:GetActiveWeapon()
    if IsValid(wep) then wep:SetNoDraw(hidden) end
end

-- Scenes keep their own clock, so pause the ones this character is acting in.
local function PauseScenes(npc)
    local name, list = string.lower(npc:GetName() or ""), {}
    for _, scene in ipairs(ents.FindByClass("logic_choreographed_scene")) do
        local playing = scene:GetInternalVariable("m_bIsPlayingBack")
        local paused = scene:GetInternalVariable("m_bPaused")
        if playing == true and paused ~= true and (not scene.CoopActors or NameMatches(scene.CoopActors, name)) then
            scene:Fire("Pause")
            list[#list + 1] = scene
        end
    end
    return list
end

local function EndFight(npc)
    local f = Fights[npc]
    if not f then return end
    Fights[npc] = nil
    if IsValid(f.body) then f.body:Remove() end
    for _, scene in ipairs(f.scenes) do
        if IsValid(scene) then scene:Fire("Resume") end
    end
    if not IsValid(npc) then return end

    SetHidden(npc, false)
    npc:SetPos(f.pos)
    npc:SetAngles(f.ang)
    npc:ResetSequence(f.seq)
    npc:SetCycle(f.cycle)
    npc:SetPlaybackRate(f.rate)
    npc:RemoveEFlags(EFL_NO_THINK_FUNCTION)
    npc:NextThink(CurTime())
    npc.CoopNextFight = CurTime() + RETALIATE_COOLDOWN
end
S.EndFight = EndFight

function S.StartFight(npc, ply)
    if not cvRetaliate:GetBool() or Fights[npc] or (npc.CoopNextFight or 0) > CurTime() then return end
    if not IsValid(ply) or not ply:Alive() or ply:InVehicle() then return end
    if IsValid(npc:GetParent()) or npc:GetNoDraw() then return end -- riding something or hidden by the map

    local gun = GunOf(npc)
    local laser = cvLaser:GetInt() > 0 and (npc.CoopAngered or 0) + 1 >= cvLaser:GetInt()
    if not laser then npc.CoopAngered = (npc.CoopAngered or 0) + 1 end
    Fights[npc] = {
        target = ply, gun = gun, phase = laser and "laser" or gun and "shoot" or "chase",
        pos = npc:GetPos(), ang = npc:GetAngles(),
        seq = npc:GetSequence(), cycle = npc:GetCycle(), rate = npc:GetPlaybackRate(),
        scenes = PauseScenes(npc),
        started = CurTime(), last = CurTime(), shots = math.random(4, 6), nextShot = CurTime() + 0.6, seen = CurTime(),
        best = math.huge, bestAt = CurTime(),
    }
    Freeze(npc)
    return true
end

-- One stray bullet is forgiven. Several hits by the same player are not.
function S.Provoke(npc, ply)
    if not cvRetaliate:GetBool() or Fights[npc] or (npc.CoopNextFight or 0) > CurTime() then return end
    npc.CoopHits = npc.CoopHits or {}
    local now, h = CurTime(), npc.CoopHits[ply]
    if not h or now - h.last > HIT_MEMORY then
        h = {count = 0, last = -1}
        npc.CoopHits[ply] = h
    end
    if now - h.last < HIT_GAP then return end
    h.count, h.last = h.count + 1, now
    if h.count >= cvHits:GetInt() and S.StartFight(npc, ply) then npc.CoopHits = nil end
end

local function Passable(e)
    return e:IsPlayer() or e:IsNPC() or e:IsRagdoll() or e:IsWeapon()
end

local HULL_MIN, HULL_MAX = Vector(-13, -13, 0), Vector(13, 13, 70)
local function Hull(from, to, npc)
    return util.TraceHull({
        start = from, endpos = to, mins = HULL_MIN, maxs = HULL_MAX, mask = MASK_SOLID,
        filter = function(e) return e ~= npc and not Passable(e) end,
    })
end

-- One walking step towards goal: steps up kerbs, slides along walls, refuses ledges.
local function StepTowards(npc, goal, dt)
    local pos = npc:GetPos()
    local dir = goal - pos
    dir.z = 0
    local dist = dir:Length()
    if dist < 1 then return 0 end
    dir:Normalize()
    npc:SetAngles(Angle(0, math.ApproachAngle(npc:GetAngles().y, dir:Angle().y, 540 * dt), 0))

    local move = dir * math.min(RUN_SPEED * dt, dist)
    local up = Vector(0, 0, 18)
    local tr = Hull(pos + up, pos + up + move, npc)
    if tr.StartSolid then tr = Hull(pos + Vector(0, 0, 2), pos + Vector(0, 0, 2) + move, npc) end
    if tr.Hit and not tr.StartSolid then
        local slide = move - tr.HitNormal * move:Dot(tr.HitNormal)
        slide.z = 0
        tr = Hull(tr.HitPos, tr.HitPos + slide, npc)
    end
    if tr.StartSolid then return dist end

    local down = Hull(tr.HitPos, tr.HitPos - Vector(0, 0, 18 + 40), npc)
    if not down.Hit or down.StartSolid then return dist end
    npc:SetPos(down.HitPos)
    return dist
end

--;; moves ------------------------------------------------------------
local DRAGON = {
    {id = "dragon_beast_piledive", a = "c_limbs_beasthact", v = "bsmodimations_beasthact", seq = "killmove_beasthact_piledive", f = 20, r = 0, u = 0},
    {id = "dragon_brawling", a = "killmove_brawlerhact_player", v = "killmove_brawlerhact_target", seq = "killmove_brawlerhact_brawling", f = 25, r = 0, u = 0},
    {id = "dragon_rush_barrage", a = "killmove_rushhact_player", v = "killmove_rushhact_target", seq = "killmove_rushhact_barrage", f = 70, r = 0, u = 0},
    {id = "dragon_rush_crushing", a = "killmove_rushhact_player", v = "killmove_rushhact_target", seq = "killmove_rushhact_crushing", f = 35, r = 5, u = 0},
    {id = "dragon_tigerdrop", a = "killmove_tigerdrop_player", v = "killmove_tigerdrop_target", seq = "killmove_tigerdrop", f = 50, r = 0, u = -5},
}
local DISARM = {id = "dragon_disarming", a = "killmove_brawlerhact_player", v = "killmove_brawlerhact_target", seq = "killmove_brawlerhact_disarming", f = 60, r = 5, u = 0}
local HITS = include("wwe_matchup/dragon_hit_settings.lua") or {}

local DEFAULT = {
    {key = "31", sound = ")tdmg/takedown/execution_031_stand.ogg"},
    {key = "29", sound = ")tdmg/takedown/execution_031_stand.ogg"},
    {key = "30", sound = ")tdmg/takedown/execution_101_stand.ogg"},
}

-- (also used for downed Combine, see sv_coop_combine.lua)
-- A posable copy of the character that performs the move while the real one waits, hidden.
local function MakeBody(npc)
    if not npc:LookupBone("ValveBiped.Bip01_Pelvis") then return end
    local rag = ents.Create("prop_ragdoll")
    if not IsValid(rag) then return end
    rag:SetModel(npc:GetModel())
    rag:SetPos(npc:GetPos())
    rag:SetAngles(npc:GetAngles())
    rag:SetSkin(npc:GetSkin() or 0)
    for _, group in ipairs(npc:GetBodyGroups() or {}) do rag:SetBodygroup(group.id, npc:GetBodygroup(group.id)) end
    rag:Spawn()
    rag:Activate()
    if rag:GetPhysicsObjectCount() < 8 then rag:Remove() return end
    rag:SetCollisionGroup(COLLISION_GROUP_WEAPON)
    rag.CoopStoryBody = npc
    for i = 0, rag:GetPhysicsObjectCount() - 1 do
        local phys, bone = rag:GetPhysicsObjectNum(i), rag:TranslatePhysBoneToBone(i)
        if IsValid(phys) and bone and bone >= 0 then
            local pos, ang = npc:GetBonePosition(bone)
            if pos and ang then phys:SetPos(pos) phys:SetAngles(ang) end
        end
    end
    return rag
end
S.MakeBody = MakeBody

-- The gun or melee weapon in the player's hands, if any.
local function ArmOf(ply)
    local wep = ply:GetActiveWeapon()
    if not IsValid(wep) or wep.NoDrop then return end
    local class = wep:GetClass()
    if class == "weapon_hands_sh" or class == "weapon_hg_coolhands" then return end
    if HL2_GUNS[class] or class == "weapon_crowbar" or class == "weapon_stunstick" or class == "weapon_melee" or wep.ishgweapon or wep.ismelee2
        or weapons.IsBasedOn(class, "homigrad_base") or weapons.IsBasedOn(class, "weapon_melee") then return wep end
end

local function Disarm(ply, wep)
    if IsValid(ply) and IsValid(wep) and wep:GetOwner() == ply then ply:DropWeapon(wep) end
end

local function FlatYaw(from, to)
    local d = to - from
    d.z = 0
    return Angle(0, d:LengthSqr() > 1 and d:Angle().y or 0, 0)
end

local function RunPaired(npc, f, info)
    local ply = f.target
    local aDur, vDur = WWE.SeqDuration(info.aModel, info.aSeq), WWE.SeqDuration(info.vModel, info.vSeq)
    if aDur <= 0 or vDur <= 0 then return false end

    local body = MakeBody(npc)
    if not body then return false end
    local dur = math.max(aDur, vDur)
    local now = CurTime()
    ply:SetEyeAngles(info.ang)
    local ragT = WWE.RagdollDown(ply, info.vModel, info.vSeq, dur, {pos = info.vPos, angles = info.ang, syncStart = now, syncDuration = vDur, fullAnimation = true, dragonFullBody = info.dragon})
    local driver = IsValid(ragT) and WWE.AnimateRagdoll(body, info.aModel, info.aSeq, {pos = info.aPos, angles = info.ang, syncStart = now, syncDuration = aDur, fullAnimation = true})
    if not IsValid(driver) or not IsValid(ragT.AnimModule) then
        body:Remove()
        if IsValid(ragT) then
            if IsValid(ragT.AnimModule) then ragT.AnimModule:Remove() end
            WWE.StandUp(ply)
        end
        return false
    end
    driver.PairRagdoll, ragT.AnimModule.PairRagdoll = ragT, body
    constraint.NoCollide(body, ragT, 0, 0)

    f.body, f.phase, f.doneAt = body, "move", now + dur + 0.05
    SetHidden(npc, true)
    if info.sound then body:EmitSound(info.sound) end

    local organism = ply.organism
    local function Same()
        return IsValid(ply) and ply:Alive() and IsValid(ragT) and ply.FakeRagdoll == ragT and ply.organism == organism
    end
    for _, t in ipairs(info.hits) do
        timer.Simple(math.min(t, dur), function()
            if not Same() then return end
            Disarm(ply, info.disarm) -- gone with the first hit
            ragT:EmitSound("physics/body/body_medium_impact_hard" .. math.random(1, 6) .. ".wav", 75, math.random(95, 105))
            hg.BloodAt(ragT, "ValveBiped.Bip01_Head1")
        end)
    end
    timer.Simple(dur * 0.7, function()
        if Same() and IsValid(npc) then WWE.ApplyMoveDamage(ply, npc, cvMelee:GetFloat(), DMG_CLUB) end
    end)
    return true
end

local function TryDragon(npc, f, moves, arm)
    local origin = f.target:GetPos()
    local ang = FlatYaw(origin, npc:GetPos()) -- the player faces the character
    local list = table.Copy(moves or DRAGON)
    table.Shuffle(list)
    for _, m in ipairs(list) do
        local hits = {}
        for _, hit in ipairs(HITS[m.id] and HITS[m.id].hits or {}) do
            if hit.time then hits[#hits + 1] = hit.time end
        end
        if #hits == 0 then hits[1] = 1 end
        if RunPaired(npc, f, {
            dragon = true, ang = ang, hits = hits, disarm = arm,
            aModel = "models/chudmorse/dragon/" .. m.a .. ".mdl", vModel = "models/chudmorse/dragon/" .. m.v .. ".mdl",
            aSeq = m.seq, vSeq = m.seq, vPos = origin,
            aPos = origin + ang:Forward() * m.f + ang:Right() * m.r + Vector(0, 0, m.u),
        }) then return true end
    end
    return false
end

local function TryDefault(npc, f)
    local origin = f.target:GetPos()
    local ang = FlatYaw(npc:GetPos(), origin) -- grabbed from behind
    -- The takedown animations live on player models, so the player's own model drives both bodies.
    local model = f.target:GetModel()
    local list = table.Copy(DEFAULT)
    table.Shuffle(list)
    for _, m in ipairs(list) do
        local aSeq, vSeq = "execution_" .. m.key .. "_attacker_stand", "execution_" .. m.key .. "_victim_stand"
        local dur = WWE.SeqDuration(model, aSeq)
        if dur > 0 and RunPaired(npc, f, {
            ang = ang, hits = {math.max(0.2, dur - 0.5)}, sound = m.sound,
            aModel = model, vModel = model, aSeq = aSeq, vSeq = vSeq, vPos = origin, aPos = origin,
        }) then return true end
    end
    return false
end

-- Dog, vortigaunts, or missing animation content: a plain, heavy shove.
local function Slam(npc, f)
    local ply = f.target
    local arm = ArmOf(ply)
    Play(npc, PickSequence(npc, {ACT_MELEE_ATTACK1, ACT_MELEE_ATTACK_SWING, ACT_RANGE_ATTACK1}))
    f.phase, f.doneAt = "move", CurTime() + 1.2
    timer.Simple(0.35, function()
        if not IsValid(npc) or not IsValid(ply) or not ply:Alive() then return end
        local push = ply:GetPos() - npc:GetPos()
        push.z = 0
        push:Normalize()
        Disarm(ply, arm)
        hg.LightStunPlayer(ply, 2)
        npc:EmitSound("physics/body/body_medium_impact_hard" .. math.random(1, 6) .. ".wav", 80)
        timer.Simple(0, function()
            if not IsValid(ply) or not ply:Alive() then return end
            local rag = ply.FakeRagdoll
            if IsValid(rag) then
                for i = 0, rag:GetPhysicsObjectCount() - 1 do
                    local phys = rag:GetPhysicsObjectNum(i)
                    if IsValid(phys) then phys:SetVelocity(push * 420 + Vector(0, 0, 220)) end
                end
            end
            if IsValid(npc) and WWE then WWE.ApplyMoveDamage(ply, npc, cvMelee:GetFloat() * 0.75, DMG_CLUB) end
        end)
    end)
end

local function DoMove(npc, f)
    if WWE and WWE.RagdollDown and npc:LookupBone("ValveBiped.Bip01_Pelvis") then
        local arm = ArmOf(f.target)
        if arm and TryDragon(npc, f, {DISARM}, arm) then return end
        local first, second = TryDragon, TryDefault
        if math.random(2) == 1 then first, second = second, first end
        if first(npc, f) or second(npc, f) then return end
    end
    Slam(npc, f)
end

--;; shooting ---------------------------------------------------------
local function Shoot(npc, f)
    local ply = f.target
    local body = Body(ply)
    local aim = body:WorldSpaceCenter()
    local src = npc:EyePos()
    npc:SetAngles(Angle(0, math.ApproachAngle(npc:GetAngles().y, FlatYaw(src, aim).y, 30), 0))
    Play(npc, f.aimSeq)

    local wep = f.gun
    if not IsValid(wep) then f.phase = "chase" f.started = CurTime() return end
    local tr = util.TraceLine({start = src, endpos = src + (aim - src) * 1.1, filter = {npc, wep}, mask = MASK_SHOT})
    if tr.Entity == ply or tr.Entity == body then
        f.seen = CurTime()
    elseif CurTime() - f.seen > 2.5 then
        f.phase = "return"
        return
    else
        return
    end
    if CurTime() < f.nextShot then return end
    f.nextShot = CurTime() + 0.35
    f.shots = f.shots - 1

    local snd = wep.Primary and wep.Primary.Sound
    snd = istable(snd) and snd[1] or snd
    if not isstring(snd) or snd == "" then snd = "weapons/pistol/pistol_fire2.wav" end
    npc:EmitSound(snd, 90, math.random(95, 105), 1, CHAN_WEAPON)

    local dir = (aim + VectorRand() * 5 - src):GetNormalized()
    local fx = EffectData()
    fx:SetStart(wep:WorldSpaceCenter())
    fx:SetOrigin(tr.HitPos)
    fx:SetEntity(npc)
    fx:SetScale(6000)
    util.Effect("Tracer", fx)
    local flash = EffectData()
    flash:SetOrigin(wep:WorldSpaceCenter() + dir * 14)
    flash:SetAngles(dir:Angle())
    flash:SetScale(1)
    util.Effect("MuzzleEffect", flash)

    local dmg = DamageInfo()
    dmg:SetAttacker(npc)
    dmg:SetInflictor(npc)
    dmg:SetDamage(cvShot:GetFloat())
    dmg:SetDamageType(DMG_BULLET)
    dmg:SetDamagePosition(tr.HitPos)
    dmg:SetDamageForce(dir * 1500)
    body:TakeDamageInfo(dmg)

    if f.shots <= 0 then f.phase = "return" end
end

--;; the laser --------------------------------------------------------
-- Dies like anyone else, and the body burns away to nothing.
local function Disintegrate(ply, dir)
    if not IsValid(ply) or not ply:Alive() or ply:HasGodMode() or (ply.organism and ply.organism.godmode) then return end
    if ply:InVehicle() then ply:ExitVehicle() end
    ply:Kill()
    timer.Simple(0, function() -- the engine is done with the death by then
        if not IsValid(ply) or ply:Alive() then return end
        local rag = ply:GetNWEntity("RagdollDeath")
        if not IsValid(rag) then rag = ply.RagdollDeath end
        if not IsValid(rag) then return end
        rag.hg_no_fullbody_remove_gib = true -- a body that vanishes normally bursts into gibs
        for i = 0, rag:GetPhysicsObjectCount() - 1 do
            local phys = rag:GetPhysicsObjectNum(i)
            if IsValid(phys) then phys:SetVelocity(dir * 60 + Vector(0, 0, 40)) end
        end
        rag:Dissolve(0, 0, rag:GetPos())
        SafeRemoveEntityDelayed(rag, 5) -- in case something stops it from dissolving
    end)
end

local function Laser(npc, f)
    local now, ply = CurTime(), f.target
    if f.fired then
        if now > f.fired + LASER_BEAM then f.phase = "return" end
        return
    end
    if not IsValid(ply) or not ply:Alive() then f.phase = "return" return end -- somebody else got them: still angry

    local aim, src = Body(ply):WorldSpaceCenter(), npc:EyePos()
    npc:SetAngles(Angle(0, math.ApproachAngle(npc:GetAngles().y, FlatYaw(src, aim).y, 30), 0))
    f.aimSeq = f.aimSeq or PickSequence(npc, {ACT_IDLE_ANGRY, ACT_IDLE}) or f.seq
    Play(npc, f.aimSeq)

    if not f.charge then
        f.charge = now
        npc:EmitSound("weapons/cguard/charging.wav", 90, 130)
        net.Start("coop_story_laser")
            net.WriteEntity(npc)
            net.WriteEntity(ply)
            net.WriteFloat(LASER_CHARGE)
            net.WriteFloat(LASER_BEAM)
        net.Broadcast()
        return
    end
    if now - f.charge < LASER_CHARGE then return end

    f.fired = now
    npc.CoopAngered = 0 -- that settles it
    npc:EmitSound("ambient/energy/weld" .. math.random(1, 2) .. ".wav", 95, 80)
    npc:EmitSound("npc/strider/fire.wav", 95, 120)
    Disintegrate(ply, (aim - src):GetNormalized())
end

local function FightThink(npc, f)
    local now = CurTime()
    local dt = math.Clamp(now - f.last, 0, 0.1)
    f.last = now
    Freeze(npc) -- map inputs can wake the character up early
    npc:FrameAdvance(dt)

    local ply = f.target
    if f.phase == "move" then
        if now < f.doneAt then return end
        if IsValid(f.body) then f.body:Remove() end
        SetHidden(npc, false)
        f.phase, f.returnAt = "return", now
        return
    end

    if f.phase == "shoot" or f.phase == "chase" then
        if not IsValid(ply) or not ply:Alive() or ply:InVehicle() or now - f.started > 10 then f.phase = "return" end
    end

    if f.phase == "laser" then
        Laser(npc, f)
    elseif f.phase == "shoot" then
        f.aimSeq = f.aimSeq or PickSequence(npc, {ACT_RANGE_ATTACK1, ACT_IDLE_ANGRY, ACT_IDLE}) or f.seq
        Shoot(npc, f)
    elseif f.phase == "chase" then
        f.runSeq = f.runSeq or PickSequence(npc, {ACT_RUN, ACT_WALK}) or f.seq
        Play(npc, f.runSeq)
        local goal = Body(ply):GetPos()
        local dist = StepTowards(npc, goal, dt)
        if dist <= REACH and math.abs(goal.z - npc:GetPos().z) < 72 then DoMove(npc, f) return end
        if dist < f.best - 12 then
            f.best, f.bestAt = dist, now
        elseif now - f.bestAt > 2.5 then
            f.phase = "return" -- cannot get to them
        end
    end

    if f.phase == "return" then
        f.returnAt = f.returnAt or now
        f.runSeq = f.runSeq or PickSequence(npc, {ACT_RUN, ACT_WALK}) or f.seq
        Play(npc, f.runSeq)
        local dist = StepTowards(npc, f.pos, dt)
        if dist < 20 or now - f.returnAt > 4 then EndFight(npc) end
    end
end

hook.Add("Think", "Coop_StoryFights", function()
    for npc, f in pairs(Fights) do
        if not IsValid(npc) then
            EndFight(npc)
        else
            local ok, err = pcall(FightThink, npc, f)
            if not ok then
                ErrorNoHalt("[CO-OP] story fight: " .. tostring(err) .. "\n")
                EndFight(npc) -- never leave a story character frozen
            end
        end
    end
end)

hook.Add("PreCleanupMap", "Coop_StoryFights", function()
    for npc, f in pairs(Fights) do
        if IsValid(f.body) then f.body:Remove() end
        Fights[npc] = nil
    end
end)

--;; ---------- nobody can hurt them ----------
local function AttackingPlayer(dmg)
    for _, ent in ipairs({dmg:GetAttacker(), dmg:GetInflictor()}) do
        if IsValid(ent) then
            if ent:IsPlayer() then return ent end
            local owner = hg.RagdollOwner and ent:IsRagdoll() and hg.RagdollOwner(ent) or ent:GetOwner()
            if IsValid(owner) and owner:IsPlayer() then return owner end
            local thrower = ent.GetPhysicsAttacker and ent:GetPhysicsAttacker(3)
            if IsValid(thrower) and thrower:IsPlayer() then return thrower end
        end
    end
end

hook.Add("EntityTakeDamage", "Coop_StoryProtect", function(ent, dmg)
    if ent.CoopStoryBody or (ent.CoopUnbreakable and Active()) then return true end
    if not ent:IsNPC() or not Active() or not S.IsStory(ent) then return end

    local ply = AttackingPlayer(dmg)
    if ply and (ply.PlayerClassName ~= "Gordon" or cvGordon:GetBool()) and dmg:GetDamage() >= 1 then
        timer.Simple(0, function()
            if IsValid(ent) and IsValid(ply) then S.Provoke(ent, ply) end
        end)
    end
    return true
end, -1) -- ULib runs this before the organism damage hook; without ULib the number is ignored

--;; ===================================
--;; Watchdogs
--;; ===================================

--;; Dog's catch game: its prop cannot break, comes back when stuck, is remade when lost.
local function DogFront(dog)
    local start = dog:WorldSpaceCenter()
    local tr = util.TraceHull({
        start = start, endpos = start + dog:GetForward() * 110, filter = dog,
        mins = Vector(-18, -18, -18), maxs = Vector(18, 18, 18), mask = MASK_SOLID,
    })
    return tr.HitPos + Vector(0, 0, 10)
end

local function Protect(prop)
    prop.CoopUnbreakable = true
end

local function RestoreProp(dog, memory)
    local prop = ents.Create(memory.class)
    if not IsValid(prop) then return end
    prop:SetModel(memory.model)
    prop:SetPos(DogFront(dog))
    if memory.name ~= "" then prop:SetName(memory.name) end
    for _, out in ipairs(memory.outputs or {}) do prop:SetKeyValue(out.key, out.value) end
    prop:Spawn()
    prop:Activate()
    Protect(prop)
    return prop
end

local function WatchDog(dog)
    local now = CurTime()
    if C.MapName() == "d1_eli_02" then
        for _, near in ipairs(ents.FindInSphere(dog:GetPos(), 500)) do
            if string.StartWith(near:GetClass(), "prop_physics") and near:GetName() ~= "" then Protect(near) end
        end
    end

    local playing = dog:GetInternalVariable("m_bDoCatchThrowBehavior") == true
    local prop = dog:GetInternalVariable("m_hPhysicsEnt")
    if isentity(prop) and IsValid(prop) and string.StartWith(prop:GetClass(), "prop_physics") then
        if not dog.CoopToy or dog.CoopToy.ent ~= prop then
            dog.CoopToy = {ent = prop, class = prop:GetClass(), model = prop:GetModel(), name = prop:GetName(), outputs = prop.CoopOutputs, movedAt = now, pos = prop:GetPos()}
        end
        Protect(prop)
    end

    local toy = dog.CoopToy
    if not toy or not playing then
        if toy then toy.movedAt = now end
        return
    end

    if not IsValid(toy.ent) then
        toy.goneAt = toy.goneAt or now
        if now - toy.goneAt > 2 then
            local new = RestoreProp(dog, toy)
            if IsValid(new) then toy.ent, toy.goneAt, toy.movedAt, toy.pos = new, nil, now, new:GetPos() end
        end
        return
    end

    local held = toy.ent:IsPlayerHolding() or dog:GetInternalVariable("m_bHasObject") == true or IsValid(toy.ent:GetParent())
    if held or toy.ent:GetPos():DistToSqr(toy.pos) > 24 * 24 then
        toy.movedAt, toy.pos = now, toy.ent:GetPos()
        return
    end

    -- Lying still: give players and Dog a fair chance to fetch it first.
    if now - toy.movedAt > 10 then
        toy.ent:SetPos(DogFront(dog))
        local phys = toy.ent:GetPhysicsObject()
        if IsValid(phys) then
            phys:EnableMotion(true)
            phys:SetVelocity(vector_origin)
            phys:Wake()
        end
        toy.movedAt, toy.pos = now, toy.ent:GetPos()
    end
end

-- A character walking on the spot against players gets to pass through them for a moment.
local function WatchBlocked(npc)
    if Fights[npc] or not npc:IsMoving() then npc.CoopWalk = nil return end
    local now, pos = CurTime(), npc:GetPos()
    local w = npc.CoopWalk
    if not w or w.pos:DistToSqr(pos) > 12 * 12 then npc.CoopWalk = {pos = pos, at = now} return end
    if now - w.at < 5 then return end
    for _, near in ipairs(ents.FindInSphere(pos, 56)) do
        if near:IsPlayer() and near:Alive() or near:IsRagdoll() then
            S.Ghost(npc, 4) -- sv_coop_mapfixes.lua
            npc.CoopWalk = nil
            return
        end
    end
end

-- Players always wear the engine's suit, so touching the HEV suit never counted and Kleiner's lab stopped there.
local SUIT = {onplayertouch = true, oncacheinteraction = true, onplayerpickup = true}
local SUIT_WAIT = 30 -- seconds at the open locker until somebody else may get it going for Gordon

-- Near it, with nothing (the locker's door) in between.
local function AtSuit(ply, suit)
    local to, from = suit:WorldSpaceCenter(), ply:GetPos()
    if from:DistToSqr(suit:GetPos()) > 80 * 80 then return false end
    for _, up in ipairs({60, 36}) do
        local tr = util.TraceLine({start = from + Vector(0, 0, up), endpos = to, mask = MASK_SOLID, filter = function(e) return e ~= suit and not e:IsPlayer() and not e:IsNPC() and not e:IsRagdoll() and not e:IsWeapon() end})
        if not tr.Hit then return true end
    end
    return from:DistToSqr(suit:GetPos()) < 32 * 32
end

local function WatchSuit()
    local suits = ents.FindByClass("item_suit")
    if #suits == 0 then return end
    local gordon
    for _, ply in player.Iterator() do
        if C.IsFriendly(ply) and ply.PlayerClassName == "Gordon" then gordon = ply end
    end
    for _, suit in ipairs(suits) do
        for _, ply in player.Iterator() do
            local here = C.IsFriendly(ply) and AtSuit(ply, suit)
            if here then suit.CoopReached = suit.CoopReached or CurTime() end
            if here and (ply == gordon or not gordon or CurTime() - suit.CoopReached > SUIT_WAIT) then
                -- He used to have to touch it and still be there a moment later, or the lab stopped here.
                if gordon and not gordon:GetNetVar("HEVSuit") then hook.Run("PlayerCanPickupItem", gordon, suit) end
                local outputs = suit.CoopOutputs
                suit.CoopOutputs = nil
                FireOutputs(outputs, SUIT, ply, suit)
                suit:Remove()
                break
            end
        end
    end
end

--;; ---------- story points ----------
-- One-shot triggers that move the story on (scenes, scripted moves, doors, teleports) are taken over. They go off when
-- enough living survivors have been inside (zb_coop_story_percent), one after the other is fine, or zb_coop_story_wait
-- seconds after the first one. Everybody counts the same, Gordon too.
-- Nobody is teleported. Where the rest would be shut out (a door closes, a lift or train leaves) they are told
-- WARN_TIME seconds before. Whoever does not make it uses !stuck, which takes them to the team.
S.Gates = S.Gates or {}
local Gates = S.Gates

local TOUCH = {ontrigger = true, onstarttouch = true, onstarttouchall = true}
local RELAY = {ontrigger = true}
local DOOR = {open = true, close = true, toggle = true, lock = true, unlock = true}
local STORY_INPUT = {
    logic_choreographed_scene = {start = true, resume = true},
    scripted_sequence = {beginsequence = true, movetoposition = true},
    ai_goal_lead = {activate = true},
    ai_goal_follow = {activate = true},
    point_teleport = {teleport = true},
    trigger_changelevel = {changelevel = true},
    func_door = DOOR, func_door_rotating = DOOR, prop_door_rotating = DOOR,
    func_tracktrain = {startforward = true, startbackward = true, resume = true, toggle = true},
    func_movelinear = {open = true, close = true},
}

-- Whoever is not there by then is left behind.
local SHUT = {close = true, lock = true, toggle = true}
local RIDE = {startforward = true, startbackward = true, resume = true, toggle = true}
local LEAVES = {
    func_door = SHUT, func_door_rotating = SHUT, prop_door_rotating = SHUT,
    func_tracktrain = RIDE,
    func_movelinear = {open = true, close = true},
}
local WARN_TIME = 6

local function MovesStory(outputs, wanted, depth, seen, inputs)
    inputs = inputs or STORY_INPUT
    for _, out in ipairs(outputs or {}) do
        if wanted[out.low] then
            local part = string.Explode(string.find(out.value, "\27", 1, true) and "\27" or ",", string.lower(out.value))
            local name, input = part[1] or "", part[2] or ""
            for _, ent in ipairs(name ~= "" and ents.FindByName(name) or {}) do
                local class = ent:GetClass()
                if inputs[class] and inputs[class][input] then return true end
                if class == "logic_relay" and input == "trigger" and depth < 4 and not seen[ent] then
                    seen[ent] = true
                    if MovesStory(ent.CoopOutputs, RELAY, depth + 1, seen, inputs) then return true end
                end
            end
        end
    end
    return false
end

local function BuildGates()
    for trigger in pairs(Gates) do Gates[trigger] = nil end
    if not C.WaitForAll(2) then return end
    for _, trigger in ipairs(ents.FindByClass("trigger_once")) do
        local flags = trigger:GetSpawnFlags()
        -- Players only. Triggers for NPCs, physics, vehicles or with a filter stay with the engine.
        if flags % 2 == 1 and flags % 4 < 2 and flags % 128 < 32 and flags % 1024 < 512 and (trigger.Coop_filtername or "") == ""
            and not S.NeverWait(trigger) and MovesStory(trigger.CoopOutputs, TOUCH, 0, {}) then
            Gates[trigger] = {
                on = (trigger.Coop_startdisabled or "0") == "0", been = {},
                leaves = S.Together(trigger) ~= nil or MovesStory(trigger.CoopOutputs, TOUCH, 0, {}, LEAVES),
            }
            trigger:SetTrigger(false)
        end
    end
end

-- The engine would start touching again by itself, so keep on/off here.
hook.Add("AcceptInput", "Coop_StoryGates", function(ent, input)
    local gate = Gates[ent]
    if not gate then return end
    input = string.lower(input or "")
    if input == "enable" then gate.on = true return true end
    if input == "disable" then gate.on = false return true end
    if input == "toggle" then gate.on = not gate.on return true end
end)

local function Crossed(from, to, mins, maxs)
    local move = to - from
    local dist = move:Length()
    if dist < 48 or dist > 900 then return C.InHull(to, mins, maxs) end -- further than that is a teleport
    local steps = math.ceil(dist / 32)
    for i = 1, steps do
        if C.InHull(from + move * (i / steps), mins, maxs) then return true end
    end
    return false
end

-- Remember who the team went on without, for !stuck. there = the players who made it, cut = there is no way to walk after them.
function S.LeftBehind(alive, there, cut)
    for _, ply in ipairs(alive) do
        if not there[ply] then
            ply.CoopBehind = {with = there, cut = cut or (ply.CoopBehind and ply.CoopBehind.cut) or false}
            if cut then ply:ChatPrint("[CO-OP] You were left behind. Type !stuck to get to the team.") end
        end
    end
end

-- Somebody to put them next to: one who was there, else anybody who is not behind as well.
local function Teammate(ply)
    local best, rank = nil, -1
    for _, other in player.Iterator() do
        if other ~= ply and C.IsFriendly(other) and not S.IsWaiting(other) and not other.CoopBehind
            and not IsValid(other.FakeRagdoll) and not other:InVehicle() and other:OnGround() then
            local at = ply.CoopBehind.with[other]
            local r = at and (isnumber(at) and at or 1) or 0
            if r > rank then best, rank = other, r end
        end
    end
    return best
end

hook.Add("PlayerDeath", "Coop_LeftBehind", function(ply) ply.CoopBehind = nil end)
hook.Add("PreCleanupMap", "Coop_LeftBehind", function()
    for _, ply in player.Iterator() do ply.CoopBehind = nil end
end)

-- The small line on everybody's screen (cl_coop.lua). Only sent when it changes.
local shown = ""
local function Show(here, need, at, leaving)
    local key = here .. " " .. need .. " " .. math.Round(at) .. " " .. tostring(leaving)
    if key == shown then return end
    shown = key
    SetGlobalInt("coop_story_here", here)
    SetGlobalInt("coop_story_need", need)
    SetGlobalBool("coop_story_leaving", leaving)
    SetGlobalFloat("coop_story_at", at)
end

-- Banner at the top of everybody's screen when a story point goes off. Several at once only show once.
local lastAnnounce = 0
local function Announce(who)
    if CurTime() - lastAnnounce < 3 then return end
    lastAnnounce = CurTime()
    net.Start("coop_story_reached")
    net.WriteString(IsValid(who) and who:IsPlayer() and who:Nick() or "")
    net.Broadcast()
end

local lastPos = {}
local function WatchGates()
    if not next(Gates) then Show(0, 0, 0, false) return end
    local now = CurTime()
    local alive, pos, able = {}, {}, {}
    for _, ply in player.Iterator() do
        if C.IsFriendly(ply) and not S.IsWaiting(ply) then
            alive[#alive + 1] = ply
            pos[ply] = Body(ply):GetPos()
            -- Nobody waits for somebody who is unconscious.
            if not (ply.organism and ply.organism.otrub) then able[ply] = true end
        end
    end

    local best -- the point to show: the one that goes off next
    for trigger, gate in pairs(Gates) do
        if not IsValid(trigger) then
            Gates[trigger] = nil
        elseif gate.on and #alive > 0 then
            local mins, maxs = trigger:WorldSpaceAABB()
            local here, total, new = 0, 0, nil
            local together = S.Together(trigger)
            for _, ply in ipairs(alive) do
                -- A platform only takes who is standing on it right now.
                if isvector(together) and gate.been[ply] and not C.InHull(pos[ply], mins, maxs) then gate.been[ply] = nil end
                if not gate.been[ply] and Crossed(lastPos[ply] or pos[ply], pos[ply], mins, maxs) then
                    gate.been[ply] = now
                    ply.CoopBehind = nil -- caught up
                    new = ply
                end
                if gate.been[ply] then
                    here = here + 1
                    gate.who = IsValid(gate.who) and gate.who:Alive() and gate.who or ply
                end
                if gate.been[ply] or able[ply] then total = total + 1 end
            end

            if here == 0 then
                gate.first, gate.leaveAt, gate.since = nil, nil, nil
            else
                -- The "goes on anyway" timer only runs while enough of the team is there (zb_coop_story_timer_percent).
                if here >= C.StoryTimerNeeds(total) then
                    gate.first = gate.first or now
                else
                    gate.first = nil
                end
                -- On the first map the others join in further on, so what lies before that is up to whoever rides the train.
                local single = not C.WaitForAll(2) or S.OnlyGordons((mins + maxs) / 2)
                local need, wait = together and total or C.StoryNeeds(total), C.StoryWait()
                local goesAt = wait > 0 and gate.first and gate.first + wait or 0
                local enough = single or gate.leaveAt ~= nil or here >= need or (goesAt > 0 and now >= goesAt)

                if enough and not single and gate.leaves and here < #alive then
                    if not gate.leaveAt then
                        gate.leaveAt = now + WARN_TIME
                        for _, ply in ipairs(alive) do
                            if not gate.been[ply] then ply:ChatPrint("[CO-OP] The team is moving on in " .. WARN_TIME .. " seconds. If you do not make it, type !stuck.") end
                        end
                    end
                    if now < gate.leaveAt then enough = false end
                end

                if enough then
                    Gates[trigger] = nil
                    if not single then S.LeftBehind(alive, gate.been, gate.leaves) end
                    FireOutputs(trigger.CoopOutputs, TOUCH, new or gate.who, trigger)
                    SafeRemoveEntityDelayed(trigger, 0.1) -- what trigger_once does
                    Announce(gate.who or new)
                elseif not single then
                    local at = gate.leaveAt or goesAt
                    if not best or (gate.leaveAt and not best.leaving) or (at > 0 and (best.at == 0 or at < best.at) and (gate.leaveAt ~= nil) == best.leaving) then
                        best = {here = here, need = need, at = at, leaving = gate.leaveAt ~= nil}
                    end
                end
            end
        end
    end
    if best then Show(best.here, best.need, best.at, best.leaving) else Show(0, 0, 0, false) end
    lastPos = pos
end

timer.Create("Coop_StoryGates", 0.1, 0, function()
    if not Active() or (zb.ROUND_STATE ~= 0 and zb.ROUND_STATE ~= 1) or (S.GatesFrom or 0) > CurTime() then Show(0, 0, 0, false) return end
    WatchGates()
end)

--;; ---------- stuck players ----------
-- "!stuck": takes somebody the team went on without to the team. Everybody else is put at the next story point, or at
-- the exit when there is none left. It still takes enough of the team to set the point off.
local cvStuck = CreateConVar("zb_coop_stuck_cooldown", "60", FCVAR_ARCHIVE, "Seconds before a player can use !stuck again in CO-OP", 0, 600)

-- Somewhere inside the box a player can stand.
local STAND_MIN, STAND_MAX = Vector(-16, -16, 0), Vector(16, 16, 72)
local function FloorIn(mins, maxs)
    local mid, half = (mins + maxs) / 2, (maxs - mins) / 2
    for _, o in ipairs({{0, 0}, {0.5, 0}, {-0.5, 0}, {0, 0.5}, {0, -0.5}, {0.5, 0.5}, {-0.5, -0.5}, {0.5, -0.5}, {-0.5, 0.5}}) do
        for _, up in ipairs({0, -0.5, 0.5}) do
            local from = mid + Vector(half.x * o[1], half.y * o[2], half.z * up)
            local tr = util.TraceHull({start = from, endpos = from - Vector(0, 0, half.z * 2 + 64), mins = STAND_MIN, maxs = STAND_MAX, mask = MASK_PLAYERSOLID, filter = function(e) return not e:IsPlayer() and not e:IsNPC() and not e:IsRagdoll() end})
            if tr.Hit and not tr.StartSolid and tr.HitPos.z > mins.z - 72 then return tr.HitPos + Vector(0, 0, 1) end
        end
    end
end

local function NextPoint(ply)
    local from, best, dist = Body(ply):GetPos(), nil, math.huge
    local function Try(ent)
        local mins, maxs = ent:WorldSpaceAABB()
        local far = ((mins + maxs) / 2):DistToSqr(from)
        if far >= dist then return end
        local floor = FloorIn(mins, maxs)
        if floor then best, dist = floor, far end
    end
    for trigger, gate in pairs(Gates) do
        if IsValid(trigger) and gate.on and not gate.been[ply] then Try(trigger) end
    end
    if best then return best, false end
    for _, exit in ipairs(ents.FindByClass("coop_mapend")) do Try(exit) end
    return best, true
end

-- Returns true, or false and the reason.
function S.Unstick(ply)
    if not Active() or zb.ROUND_STATE ~= 1 then return false, "That only works during a CO-OP round." end
    if not IsValid(ply) or not C.IsFriendly(ply) then return false, "You have to be alive for that." end
    if S.IsWaiting(ply) then return false, "You are waiting for Gordon's train." end
    if ply.organism and ply.organism.otrub then return false, "You are unconscious." end
    for _, f in pairs(Fights) do
        if f.target == ply then return false, "Not while a story character is after you." end
    end
    local behind = ply.CoopBehind
    local mate = behind and Teammate(ply)
    if mate and mate:GetPos():DistToSqr(Body(ply):GetPos()) < 250 * 250 then mate = nil end -- already with them
    if mate and behind.cut then -- no waiting time for this
        ply.CoopStuckNext = math.min(ply.CoopStuckNext or 0, CurTime())
    end

    local left = math.ceil((ply.CoopStuckNext or 0) - CurTime())
    if left > 0 then return false, "You can do that again in " .. left .. " seconds." end

    if mate then
        if not behind.cut then ply.CoopStuckNext = CurTime() + cvStuck:GetFloat() end
        ply.CoopBehind = nil
        S.Bring(ply, mate:GetPos(), math.random(1, 8), mate:EyeAngles().y)
        for _, gate in pairs(Gates) do gate.been[ply] = gate.been[ply] or gate.been[mate] end -- no walking back for those
        return true, "the team"
    end

    local pos, exit = NextPoint(ply)
    if not pos then return false, "There is no story point to go to right now." end
    ply.CoopStuckNext = CurTime() + cvStuck:GetFloat()
    S.Bring(ply, pos, 0)
    return true, exit and "the exit" or "the next story point"
end

--;; ---------- late joiners ----------
-- Anyone still loading when the round began gets one spawn, next to the team.
function S.PlaceLateJoiner(ply)
    if S.PlaceWaiting(ply, ply:EntIndex()) then return end
    local best
    for _, other in player.Iterator() do
        if other ~= ply and C.IsFriendly(other) and not other:InVehicle() and other:OnGround() then
            best = other
            if other.PlayerClassName == "Gordon" then break end
        end
    end
    if best then
        C.Place(ply, best:GetPos(), math.random(1, 8), best:EyeAngles().y)
        for _, gate in pairs(Gates) do gate.been[ply] = gate.been[best] end -- no walking back for those
    else
        CurrentRound():GetPlySpawn(ply)
    end
end

local function SpawnLateJoiners()
    if hg.MapCompleted or C.Advancing then return end
    for _, ply in ipairs(player.GetHumans()) do
        if not ply:Alive() and ply:Team() ~= TEAM_SPECTATOR and not C.Spawned[ply:SteamID()] and ply:TimeConnected() > 8 then
            C.Spawned[ply:SteamID()] = true
            ply.CoopLateJoin = true
            ply:Spawn()
            if hg.CreateInv then hg.CreateInv(ply) end
        end
    end
end

timer.Create("Coop_StoryWatchdog", 1, 0, function()
    if zb.ROUND_STATE ~= 1 or not Active() then return end
    for _, npc in ipairs(ents.FindByClass("npc_*")) do
        if S.IsStory(npc) then
            if npc:GetClass() == "npc_dog" then WatchDog(npc) end
            WatchBlocked(npc)
        elseif npc:GetClass() == "npc_citizen" or (npc:GetClass() == "npc_metropolice" and not IsValid(npc:GetEnemy())) then
            WatchBlocked(npc)
        end
    end
    WatchSuit()
    WatchPickups()
    C.CheckExit()
    SpawnLateJoiners()
end)

--;; ===================================
--;; Map start
--;; ===================================

-- World states that single player carries from map to map.
local function SetGlobals()
    local map = C.MapName()
    local index = C.Index
    if not index then return end
    local function From(name) return index >= C.FirstIndex[name] end
    -- Metrocops only push people around until the raid on the apartments.
    game.SetGlobalState("gordon_precriminal", From("d1_trainstation_04") and GLOBAL_OFF or GLOBAL_ON)
    game.SetGlobalState("antlion_allied", (map == "d2_coast_12" or string.StartWith(map, "d2_prison_")) and GLOBAL_ON or GLOBAL_OFF)
    game.SetGlobalState("super_phys_gun", From("d3_citadel_04") and GLOBAL_ON or GLOBAL_OFF)

    -- The bridge field was switched off on the map we are coming back from.
    if map == "d2_coast_07" and C.IsRevisit() then
        for _, ent in ipairs(ents.FindByName("*field*")) do
            if ent:GetClass() == "func_brush" or string.StartWith(ent:GetClass(), "trigger_") then
                ent:Fire("Disable")
            elseif ent:GetClass() == "func_wall_toggle" then
                ent:Fire("Toggle")
            end
        end
    end
end

local AIRBOAT = {d1_canals_07 = true, d1_canals_08 = true, d1_canals_09 = true, d1_canals_10 = true, d1_canals_11 = true, d1_canals_12 = true, d1_canals_13 = true}
local JEEP = {d2_coast_03 = true, d2_coast_04 = true, d2_coast_05 = true, d2_coast_07 = true, d2_coast_09 = true, d2_coast_10 = true}

-- Single player drives its vehicle through the level change. Here it has to be waiting at the start.
function S.SpawnVehicles()
    local map = C.MapName()
    local boat = AIRBOAT[map]
    if not boat and not JEEP[map] then return end
    local class = boat and "prop_vehicle_airboat" or "prop_vehicle_jeep"
    for _, old in ipairs(ents.FindByClass(class)) do
        if not old.CoopSpawned then return end
    end

    local players, origin = 0, nil
    for _, ply in player.Iterator() do
        if C.IsFriendly(ply) then
            players = players + 1
            if not origin or ply.PlayerClassName == "Gordon" then origin = ply:GetPos() end
        end
    end
    if not origin then return end

    local want = math.Clamp(math.ceil(players / (boat and 9 or 3)), 1, 4)
    local mins, maxs = Vector(-70, -70, 0), Vector(70, 70, 80)
    for dist = 150, 600, 75 do
        for yaw = 0, 315, 45 do
            if want <= 0 then return end
            local goal = origin + Angle(0, yaw, 0):Forward() * dist + Vector(0, 0, 40)
            local path = util.TraceLine({start = origin + Vector(0, 0, 40), endpos = goal, mask = MASK_SOLID_BRUSHONLY})
            local down = util.TraceHull({start = goal, endpos = goal - Vector(0, 0, 260), mins = mins, maxs = maxs, mask = bit.bor(MASK_SOLID, boat and MASK_WATER or 0), filter = function(e) return not e:IsWeapon() end})
            if not path.Hit and down.Hit and not down.StartSolid then
                local car = ents.Create(class)
                if not IsValid(car) then return end
                car.CoopSpawned = true
                car:SetModel(boat and "models/airboat.mdl" or "models/buggy.mdl")
                car:SetKeyValue("vehiclescript", boat and "scripts/vehicles/airboat.txt" or "scripts/vehicles/jeep_test.txt")
                car:SetKeyValue("EnableGun", (not boat or map == "d1_canals_12" or map == "d1_canals_13") and "1" or "0")
                car:SetPos(down.HitPos + Vector(0, 0, 12))
                car:SetAngles(Angle(0, yaw - 90, 0))
                car:Spawn()
                car:Activate()
                want = want - 1
            end
        end
    end
end

hook.Add("PostCleanupMap", "Coop_StoryMapStart", function()
    if not Active() then return end
    C.CreateMapEnds()
    SetGlobals()
    BuildGates()
    S.GatesFrom = CurTime() + 0.6 -- everyone is at the start by then
    lastPos = {}

    -- These entities remove themselves once they have fired, so note down what they say now.
    S.AutoList = {}
    for auto in pairs(S.Autos) do
        if IsValid(auto) then S.AutoList[#S.AutoList + 1] = {global = auto.CoopGlobal or "", outputs = auto.CoopOutputs} end
    end
    S.Autos = {}
    timer.Create("Coop_MapTransition", 0.4, 1, function()
        if Active() then FireTransition() end
    end)
end)
