--;; ===================================
--;; CO-OP: nobody gets stuck behind a character (server)
--;; - push against a friendly character that stands in the way and you walk through them
--;; - a character whose script tells them to walk somewhere, but who does not get there, is put there
--;; - map specific: doors, invisible walls and standing spots that only make sense for one player
--;; The entity names and spots come from the public co-op fixes of
--;; Lambda (MIT, (c) 2017 Zeh Matt, github.com/GMLambda/Lambda) and Synergy-SM.
--;; ===================================
hg = hg or {}
hg.CoopStory = hg.CoopStory or {}
local S = hg.CoopStory
local C = zb.CoopCampaign

local PUSH_TIME = 1.2      -- seconds of walking into someone before they let you through
local PUSH_TIME_COP = 3    -- guards are meant to be in the way for a moment
local GHOST_TIME = 6
local SCRIPT_TIME = 10     -- seconds without a step before a scripted walk counts as stuck

local PASSABLE = {
    npc_citizen = true, npc_metropolice = true, npc_combine_s = true, npc_barney = true, npc_alyx = true, npc_eli = true,
    npc_kleiner = true, npc_mossman = true, npc_monk = true, npc_dog = true, npc_vortigaunt = true, npc_magnusson = true,
    npc_odessa = true, npc_breen = true, npc_gman = true, npc_fisherman = true, npc_stalker = true,
}

--;; ---------- walking through characters ----------
S.Ghosts = S.Ghosts or {}
local Ghosts = S.Ghosts

-- time = nil: for good (until the map is rebuilt)
function S.Ghost(npc, time)
    local g = Ghosts[npc]
    if not g then
        g = {old = npc:GetCollisionGroup(), till = 0}
        Ghosts[npc] = g
        npc:SetCollisionGroup(COLLISION_GROUP_WEAPON) -- still solid to bullets and the world
    end
    g.till = math.max(g.till, time and CurTime() + time or math.huge)
end

local function NearPlayer(npc)
    local pos = npc:GetPos()
    for _, ply in player.Iterator() do
        if ply:Alive() and ply:GetPos():DistToSqr(pos) < 44 * 44 then return true end
    end
    return false
end

local function EndGhosts()
    for npc, g in pairs(Ghosts) do
        if not IsValid(npc) then
            Ghosts[npc] = nil
        elseif g.till < CurTime() and not NearPlayer(npc) then -- never turn solid around somebody
            Ghosts[npc] = nil
            if npc:GetCollisionGroup() == COLLISION_GROUP_WEAPON then npc:SetCollisionGroup(g.old) end
        end
    end
end

local PMIN, PMAX = Vector(-14, -14, 8), Vector(14, 14, 64)

local function Wish(ply)
    local ang = Angle(0, ply:EyeAngles().y, 0)
    local dir = Vector(0, 0, 0)
    if ply:KeyDown(IN_FORWARD) then dir = dir + ang:Forward() end
    if ply:KeyDown(IN_BACK) then dir = dir - ang:Forward() end
    if ply:KeyDown(IN_MOVERIGHT) then dir = dir + ang:Right() end
    if ply:KeyDown(IN_MOVELEFT) then dir = dir - ang:Right() end
    if dir:LengthSqr() < 0.1 then return end
    dir:Normalize()
    return dir
end

local function Hostile(npc, ply)
    return npc:Disposition(ply) == D_HT or npc:GetEnemy() == ply
end

local function WatchPushing(dt)
    for _, ply in player.Iterator() do
        local dir = C.IsFriendly(ply) and not ply:InVehicle() and not IsValid(ply.FakeRagdoll) and ply:GetVelocity():Length2DSqr() < 60 * 60 and Wish(ply)
        local hit
        if dir then
            local from = ply:GetPos()
            local tr = util.TraceHull({
                start = from, endpos = from + dir * 26, mins = PMIN, maxs = PMAX, mask = MASK_PLAYERSOLID,
                filter = function(e) return e:IsNPC() and not Ghosts[e] end, ignoreworld = true,
            })
            local npc = tr.Entity
            if IsValid(npc) and npc:IsNPC() and PASSABLE[npc:GetClass()] and not Hostile(npc, ply) then hit = npc end
        end
        if hit and ply.CoopPush == hit then
            ply.CoopPushed = (ply.CoopPushed or 0) + dt
            local cop = hit:GetClass() == "npc_metropolice" or hit:GetClass() == "npc_combine_s"
            if ply.CoopPushed >= (cop and PUSH_TIME_COP or PUSH_TIME) then S.Ghost(hit, GHOST_TIME) end
        else
            ply.CoopPush, ply.CoopPushed = hit, 0
        end
    end
end

timer.Create("Coop_Pushing", 0.2, 0, function()
    if not C.IsActive() then return end
    EndGhosts()
    WatchPushing(0.2)
end)

--;; ---------- scripted walks that never arrive ----------
hook.Add("EntityKeyValue", "Coop_ScriptMove", function(ent, key, value)
    if ent:GetClass() == "scripted_sequence" and string.lower(key) == "m_fmoveto" then ent.CoopMoveTo = tonumber(value) end
end)

local WALKS = {[1] = true, [2] = true, [3] = true} -- walk, run, custom movement

local function WatchScript(npc)
    local cine = npc:GetInternalVariable("m_hCine")
    local waiting = isentity(cine) and IsValid(cine) and cine:GetClass() == "scripted_sequence" and WALKS[cine.CoopMoveTo or 0]
        and cine:GetInternalVariable("m_bIsPlayingScript") ~= true
        and not (S.Fights and S.Fights[npc]) and not IsValid(npc:GetParent())
    local pos = npc:GetPos()
    if not waiting or pos:DistToSqr(cine:GetPos()) < 48 * 48 then npc.CoopScript = nil return end

    local w = npc.CoopScript
    if not w or w.cine ~= cine or w.pos:DistToSqr(pos) > 24 * 24 then
        npc.CoopScript = {cine = cine, pos = pos, at = CurTime()}
        return
    end
    local stuck = CurTime() - w.at
    if stuck > SCRIPT_TIME / 2 then S.Ghost(npc, GHOST_TIME) end -- maybe it is only the crowd around them
    if stuck > SCRIPT_TIME then
        npc.CoopScript = nil
        print("[CO-OP] " .. npc:GetClass() .. " '" .. npc:GetName() .. "' could not reach '" .. cine:GetName() .. "', moved there.")
        npc:SetPos(cine:GetPos() + Vector(0, 0, 2))
        npc:SetAngles(Angle(0, cine:GetAngles().y, 0))
    end
end

timer.Create("Coop_ScriptStuck", 1, 0, function()
    if zb.ROUND_STATE ~= 1 or not C.IsActive() then return end
    for class in pairs(PASSABLE) do
        for _, npc in ipairs(ents.FindByClass(class)) do
            if npc:IsNPC() and npc:Health() > 0 and not (hg.NPCOrganism and hg.NPCOrganism.Down[npc]) then WatchScript(npc) end
        end
    end
end)

--;; ---------- single maps ----------
-- move:   standing spots that leave the way free
-- remove: invisible walls that shut out everybody but the first player
-- ignore: inputs that never arrive (doors closing behind the first player, the guard taking his blocking post)
-- pass:   characters that are never solid to players
-- nowait: triggers that fire something whose name starts like this go off for the first player
-- keys:   changed settings of map entities
-- together: story points that shut a door or leave with whoever is there. They want everybody, but wait no longer than
--           !storywait. A spot instead of true = a platform: only who is standing on it counts
-- protect: things with names starting like this cannot be damaged by players
-- nudge:  somebody standing at pos for too long: fire this again
local FIXES = {
    d1_trainstation_01 = {
        move = {
            mark_cop_security_room_leave = Vector(-4304, -464, -16),
            razor_gate_retreat_block_2 = Vector(-4272.3, -658.9, -23),
            mark_barney_03 = Vector(-3466, -486.9, -32),
            mark_barneyroom_comblock_4 = Vector(-3588, 3, -31),
        },
        remove = {"cage_playerclip", "barney_hallway_clip", "barney_room_blocker", "barney_room_blocker_2"},
        ignore = {
            train_door_2_counter = {add = true},
            cage_door_counter = {add = true},
            razortrain_gate_cop_2 = {setpolicegoal = true},
            barney_door_1 = {close = true, lock = true},
            storage_room_door = {close = true, lock = true},
        },
        -- The checkpoint queue: the citizen at the front only walks on (to the exit or the Nova Prospekt train)
        -- when a player comes close, so waiting for half of the team there blocks the way for everyone.
        pass = {npc_citizen = true},
        nowait = {"customs_", "actbusy_customs_queue"},
        keys = {
            customs_schedule_walk_to_exit = {m_flRadius = "110", m_iszEntity = "citizen_queue_start*"},
            customs_schedule_walk_to_train = {m_flRadius = "110", m_iszEntity = "citizen_queue_start*"},
        },
        nudge = {class = "npc_citizen", pos = Vector(-4322, -922, -28), radius = 90, time = 6, target = "customs_relay_send_to_train", input = "Trigger"},
    },
    d1_trainstation_05 = {
        -- Invisible walls behind the vending machine door (the door itself: sv_coop_doors.lua).
        remove = {"brush_soda_clip_player", "brush_soda_clip_player_2"},
        ignore = {soda_door_areaportal_1 = {close = true}}, -- would hide the room while the door is still open
        move = {mark_alyx_intro = Vector(-6432, -880, 9)}, -- she stood in the way in
        -- Kleiner and the others walk around inside their scenes. A crowd in their way stops the scene for good.
        pass = {npc_kleiner = true, npc_alyx = true, npc_barney = true},
        keys = {kleiner_console_lift_1 = {spawnflags = "256"}}, -- players standing at it held it up
        together = {
            lab_entry_script_trigger = true, -- Barney cannot appear outside while somebody stands there
            start_first_teleport_01 = true,  -- the lab door shuts behind this one
            player_in_teleport = Vector(-7184, -1176, 8), -- only who is on the platform gets teleported
        },
        protect = {"lamarr"}, -- her, and what she has to break at the right moment
    },
}

local function Fix() return FIXES[C.MapName()] end

-- Asked by the story points in sv_coop_story.lua.
function S.NeverWait(trigger)
    local fix = Fix()
    if not fix or not fix.nowait then return false end
    for _, out in ipairs(trigger.CoopOutputs or {}) do
        for _, start in ipairs(fix.nowait) do
            if string.StartWith(string.lower(out.value), start) then return true end
        end
    end
    return false
end

function S.Together(trigger)
    local fix = Fix()
    return fix and fix.together and fix.together[string.lower(trigger:GetName() or "")]
end

hook.Add("EntityTakeDamage", "Coop_MapFixes", function(ent, dmg)
    local fix = Fix()
    if not fix or not fix.protect or not C.IsActive() then return end
    local by = dmg:GetAttacker()
    if not IsValid(by) or not by:IsPlayer() then return end
    local name = string.lower(ent:GetName() or "")
    for _, start in ipairs(fix.protect) do
        if string.StartWith(name, start) then return true end
    end
end)

--;; ---------- scenes that stop ----------
-- A scene waits for a character to finish walking. When its clock stands still, let them through the crowd;
-- if that does not help, put them where they want to go.
local function Var(ent, key)
    local ok, value = pcall(ent.GetInternalVariable, ent, key)
    if ok then return value end
end

local function WatchScene(scene)
    local time = Var(scene, "m_flCurrentTime")
    if not isnumber(time) or Var(scene, "m_bIsPlayingBack") ~= true or Var(scene, "m_bPaused") ~= false then scene.CoopStall = nil return end
    local w = scene.CoopStall
    if not w or w.time ~= time then scene.CoopStall = {time = time, at = CurTime()} return end
    local stuck = CurTime() - w.at
    if stuck < 5 then return end
    if not w.said then
        w.said = true
        print("[CO-OP] The scene '" .. scene:GetName() .. "' has stopped at " .. math.Round(time, 1) .. " s, waiting for somebody to walk.")
    end
    for class in pairs(PASSABLE) do
        for _, npc in ipairs(ents.FindByClass(class)) do
            if S.IsStory(npc) and npc:IsMoving() and not (S.Fights and S.Fights[npc]) then
                S.Ghost(npc, GHOST_TIME)
                local pos = npc:GetPos()
                if not npc.CoopStallPos or npc.CoopStallPos:DistToSqr(pos) > 24 * 24 then
                    npc.CoopStallPos, npc.CoopStallAt = pos, CurTime()
                elseif CurTime() - npc.CoopStallAt > SCRIPT_TIME and npc.GetGoalPos then
                    npc.CoopStallPos = nil
                    local goal = npc:GetGoalPos()
                    if isvector(goal) and not goal:IsZero() and goal:DistToSqr(pos) < 1000 * 1000 and goal:DistToSqr(pos) > 48 * 48 then
                        print("[CO-OP] " .. npc:GetClass() .. " could not walk on in '" .. scene:GetName() .. "', moved.")
                        npc:SetPos(goal + Vector(0, 0, 2))
                    end
                end
            end
        end
    end
end

timer.Create("Coop_SceneStuck", 1, 0, function()
    if zb.ROUND_STATE ~= 1 or not C.IsActive() then return end
    for _, scene in ipairs(ents.FindByClass("logic_choreographed_scene")) do WatchScene(scene) end
end)

--;; ---------- report for finding out why a map stopped (!coopreport) ----------
local inputs, at = {}, 0
local LOG = 250
hook.Add("PreCleanupMap", "Coop_Report", function() inputs, at = {}, 0 end)
hook.Add("AcceptInput", "Coop_Report", function(ent, input, activator, caller, value)
    if not IsValid(ent) or not C.IsActive() then return end
    local name = ent:GetName() or ""
    if name == "" or ent:IsPlayer() then return end
    at = at % LOG + 1
    inputs[at] = {CurTime(), name, ent:GetClass(), input, value, IsValid(caller) and (caller:GetName() ~= "" and caller:GetName() or caller:GetClass()) or "-"}
end, HOOK_MONITOR_HIGH or -2)

-- Returns the file name.
function S.Report()
    local out = {"CO-OP report, " .. game.GetMap() .. ", " .. os.date("%Y-%m-%d %H:%M") .. ", time " .. math.Round(CurTime(), 1)}
    local function Add(...) out[#out + 1] = string.format(...) end
    Add("\n-- players")
    for _, ply in player.Iterator() do
        Add("%s  class %s  alive %s  waiting %s  at %s", ply:Nick(), tostring(ply.PlayerClassName), tostring(ply:Alive()), tostring(S.IsWaiting(ply)), tostring(ply:GetPos()))
    end
    Add("\n-- story points")
    for trigger, gate in pairs(S.Gates or {}) do
        if IsValid(trigger) then
            Add("'%s'  on %s  been %d  at %s", trigger:GetName(), tostring(gate.on), table.Count(gate.been), tostring(trigger:WorldSpaceCenter()))
            for _, o in ipairs(trigger.CoopOutputs or {}) do Add("    %s  %s", o.key, (string.gsub(o.value, "\27", ","))) end
        end
    end
    Add("\n-- scenes")
    for _, scene in ipairs(ents.FindByClass("logic_choreographed_scene")) do
        if Var(scene, "m_bIsPlayingBack") or Var(scene, "m_bWaitingForActor") then
            Add("'%s'  %s  time %s  paused %s  waits for actor %s", scene:GetName(), tostring(Var(scene, "m_iszSceneFile")), tostring(Var(scene, "m_flCurrentTime")), tostring(Var(scene, "m_bPaused")), tostring(Var(scene, "m_bWaitingForActor")))
        end
    end
    Add("\n-- characters")
    for _, npc in ipairs(ents.FindByClass("npc_*")) do
        if npc:IsNPC() and S.IsStory(npc) then
            local cine = Var(npc, "m_hCine")
            Add("%s '%s'  at %s  moving %s  script %s", npc:GetClass(), npc:GetName(), tostring(npc:GetPos()), tostring(npc:IsMoving()), isentity(cine) and IsValid(cine) and cine:GetName() or "-")
        end
    end
    Add("\n-- doors being held: %d, suits left: %d", table.Count(S.HeldDoors or {}), #ents.FindByClass("item_suit"))
    Add("\n-- last inputs (time, target, class, input, value, from)")
    for i = 1, LOG do
        local e = inputs[(at + i - 1) % LOG + 1]
        if e then Add("%.1f  %s  %s  %s  %s  %s", e[1], e[2], e[3], tostring(e[4]), tostring(e[5] or ""), e[6]) end
    end
    file.Write("coop_report.txt", table.concat(out, "\n"))
    return "garrysmod/data/coop_report.txt"
end

hook.Add("PostCleanupMap", "Coop_MapFixes", function()
    for npc in pairs(Ghosts) do Ghosts[npc] = nil end
    local fix = Fix()
    if not fix or not C.IsActive() then return end
    for name, pos in pairs(fix.move or {}) do
        for _, ent in ipairs(ents.FindByName(name)) do ent:SetPos(pos) end
    end
    for name, keys in pairs(fix.keys or {}) do
        for _, ent in ipairs(ents.FindByName(name)) do
            for key, value in pairs(keys) do ent:SetKeyValue(key, value) end
        end
    end
    for _, name in ipairs(fix.remove or {}) do
        for _, ent in ipairs(ents.FindByName(name)) do ent:Remove() end
    end
end)

hook.Add("AcceptInput", "Coop_MapFixes", function(ent, input)
    local fix = Fix()
    if not fix or not fix.ignore or not IsValid(ent) or not C.IsActive() then return end
    local inputs = fix.ignore[string.lower(ent:GetName() or "")]
    if inputs and inputs[string.lower(input or "")] then return true end
end)

-- A queue that is told to move up while it is still moving stops for good (players rushing ahead set off
-- several triggers at once). Space the orders out.
local QUEUE_GAP = 4
hook.Add("AcceptInput", "Coop_QueueGap", function(ent, input)
    if not IsValid(ent) or ent:GetClass() ~= "ai_goal_actbusy_queue" or string.lower(input or "") ~= "movequeueup" or not C.IsActive() then return end
    local now = CurTime()
    if now >= (ent.CoopQueueNext or 0) then
        ent.CoopQueueNext = now + QUEUE_GAP
        return
    end
    if (ent.CoopQueueWaiting or 0) < 4 then
        ent.CoopQueueWaiting = (ent.CoopQueueWaiting or 0) + 1
        timer.Simple(ent.CoopQueueNext - now + 0.1 + (ent.CoopQueueWaiting - 1) * (QUEUE_GAP + 0.2), function()
            if not IsValid(ent) then return end
            ent.CoopQueueWaiting = math.max(ent.CoopQueueWaiting - 1, 0)
            ent:Fire("MoveQueueUp")
        end)
    end
    return true
end)

local function Nudge(n)
    local someone = false
    for _, ply in player.Iterator() do
        if C.IsFriendly(ply) and ply:GetPos():DistToSqr(n.pos) < 400 * 400 then someone = true break end
    end
    for _, npc in ipairs(ents.FindByClass(n.class)) do
        local pos = npc:GetPos()
        if someone and pos:DistToSqr(n.pos) < n.radius * n.radius then
            local w = npc.CoopNudge
            if not w or w.pos:DistToSqr(pos) > 20 * 20 then
                npc.CoopNudge = {pos = pos, at = CurTime()}
            elseif CurTime() - w.at > n.time then
                w.at = CurTime()
                for _, ent in ipairs(ents.FindByName(n.target)) do ent:Fire(n.input) end
                return
            end
        else
            npc.CoopNudge = nil
        end
    end
end

-- Also catches the ones the map spawns later.
timer.Create("Coop_MapFixes", 1, 0, function()
    local fix = Fix()
    if not fix or not C.IsActive() then return end
    if fix.nudge then Nudge(fix.nudge) end
    if not fix.pass then return end
    for class in pairs(fix.pass) do
        for _, npc in ipairs(ents.FindByClass(class)) do
            if not Ghosts[npc] then S.Ghost(npc) end
        end
    end
end)
