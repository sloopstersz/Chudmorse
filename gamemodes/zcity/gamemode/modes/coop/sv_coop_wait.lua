--;; ===================================
--;; CO-OP: the rebels wait for Gordon (server)
--;; First map: Gordon gets the G-Man intro and the train ride alone. Everyone else starts at the benches in
--;; the station and cannot go on to the checkpoint until he steps off the train.
--;; ===================================
hg = hg or {}
hg.CoopStory = hg.CoopStory or {}
local S = hg.CoopStory
local C = zb.CoopCampaign

local MAX_WAIT = 360 -- seconds. If the ride never arrives, Gordon is put on the platform instead.

-- floor:   points in the hall and on the platform that are connected on foot (the map's own AI path nodes).
--          The benches are looked up in the map file; players start beside them, on the side of these points.
-- spawns:  used when no bench turns up
-- before:  story points here are only Gordon's business: the others never walk through them
-- arrived: true once Gordon stands on the platform (its floor is about 50 units below the train's)
local WAITS = {
    d1_trainstation_01 = {
        floor = {
            Vector(-4110, -1510, -8), Vector(-4096, -1696, -8), Vector(-4048, -1632, -8), Vector(-3994, -1510, -8), Vector(-3999, -1865, -8),
            Vector(-3906, -1605, -24), Vector(-4136, -1959, -24), Vector(-4024, -2112, -8), Vector(-4192, -2144, -24), Vector(-4016, -2360, -8),
            Vector(-3936, -2304, -24), Vector(-4048, -2552, -8), Vector(-4288, -2112, -24), Vector(-4288, -1984, -24), Vector(-4496, -1984, -24),
            Vector(-4544, -2112, -24), Vector(-4656, -2112, -24), Vector(-4656, -1984, -24), Vector(-4832, -1984, -24), Vector(-4976, -2112, -24),
        },
        spawns = {Vector(-3999, -1865, -8), Vector(-4024, -2112, -8), Vector(-3936, -2304, -24), Vector(-4096, -1696, -8)},
        yaw = 180, -- towards the train
        before = function(pos) return pos.y < -1330 end,
        arrived = function(pos)
            return pos.x > -5290 and pos.x < -3000 and pos.y > -3200 and pos.y < 200 and pos.z < 4
        end,
    },
}

-- S.Wait = {cfg, gordon, since, away} while somebody is waiting

--;; ---------- finding the benches ----------
-- Most of them are static props: not entities, only listed in the map file.
local function Long(s, i) -- little endian, i = first byte
    local a, b, c, d = string.byte(s, i, i + 3)
    return a + b * 256 + c * 65536 + d * 16777216
end

local function Float(s, i)
    local n = Long(s, i)
    local sign = n >= 2147483648 and -1 or 1
    local exp = math.floor(n / 8388608) % 256
    if exp == 0 then return 0 end
    return sign * (1 + (n % 8388608) / 8388608) * 2 ^ (exp - 127)
end

-- Returns positions of static props whose model name contains the text.
function S.StaticProps(text)
    local found = {}
    local f = file.Open("maps/" .. game.GetMap() .. ".bsp", "rb", "GAME")
    if not f then return found end
    local function At(offset, size)
        f:Seek(offset)
        return f:Read(size) or ""
    end

    local lump = At(8 + 35 * 16, 16) -- header: ident, version, 64 lumps of 16 bytes; 35 = game lump
    if #lump < 16 or At(0, 4) ~= "VBSP" then f:Close() return found end
    local dir = Long(lump, 1)
    local count = Long(At(dir, 4), 1)
    local data
    for i = 0, math.min(count, 64) - 1 do
        local entry = At(dir + 4 + i * 16, 16)
        if #entry == 16 and string.sub(entry, 1, 4) == "prps" then -- "sprp"
            local offset, size = Long(entry, 9), Long(entry, 13)
            data = At(offset, size)
            if string.sub(data, 1, 4) == "LZMA" then
                local real, packed = Long(data, 5), Long(data, 9)
                data = At(offset, 17 + packed)
                data = util.Decompress(string.sub(data, 13, 17) .. string.sub(data, 5, 8) .. "\0\0\0\0" .. string.sub(data, 18), real)
            end
        end
    end
    f:Close()
    if not data or #data < 12 then return found end

    local models, names = Long(data, 1), {}
    for i = 0, models - 1 do
        local raw = string.sub(data, 5 + i * 128, 4 + (i + 1) * 128)
        local name = string.lower(string.sub(raw, 1, (string.find(raw, "\0", 1, true) or 129) - 1))
        if string.find(name, text, 1, true) then names[i] = name end
    end
    local pos = 5 + models * 128
    pos = pos + 4 + Long(data, pos) * 2 -- leafs
    local props = Long(data, pos)
    pos = pos + 4
    if props <= 0 then return found end
    local size = math.floor((#data - pos + 1) / props)
    if size < 26 then return found end
    for i = 0, props - 1 do
        local at = pos + i * size
        local a, b = string.byte(data, at + 24, at + 25)
        if names[a + b * 256] then found[#found + 1] = Vector(Float(data, at), Float(data, at + 4), Float(data, at + 8)) end
    end
    return found
end

local HMIN, HMAX = Vector(-16, -16, 0), Vector(16, 16, 72)

local function BenchSpots(cfg)
    if not S.Benches then -- the map file does not change, read it once
        local ok, list = pcall(S.StaticProps, "bench")
        if not ok then ErrorNoHalt("[CO-OP] could not read the benches from the map: " .. tostring(list) .. "\n") end
        S.Benches = ok and list or {}
    end
    local benches = table.Copy(S.Benches)
    for _, ent in ipairs(ents.FindByClass("prop_*")) do
        if string.find(string.lower(ent:GetModel() or ""), "bench", 1, true) then benches[#benches + 1] = ent:GetPos() end
    end

    local solid = function(e) return not (e:IsPlayer() or e:IsNPC() or e:IsRagdoll() or e:IsWeapon()) end
    local spots = {}
    for _, bench in ipairs(benches) do
        local best, bestDist
        for _, node in ipairs(cfg.floor) do
            local goal = Vector(bench.x, bench.y, node.z)
            local dist = node:Distance(goal)
            if math.abs(bench.z - node.z) < 80 and dist < 420 and (not best or dist < bestDist) then
                -- Walk from the floor point towards the bench. A fence or wall in between stops short of it.
                local from = node + Vector(0, 0, 18)
                local tr = util.TraceHull({start = from, endpos = goal + Vector(0, 0, 18), mins = HMIN, maxs = HMAX, mask = MASK_PLAYERSOLID, filter = solid})
                if not tr.StartSolid and tr.HitPos:Distance(goal) < 90 then
                    local dir = (goal - node):GetNormalized()
                    local stand = tr.Hit and tr.HitPos - dir * 6 or tr.HitPos
                    local down = util.TraceHull({start = stand, endpos = stand - Vector(0, 0, 70), mins = HMIN, maxs = HMAX, mask = MASK_PLAYERSOLID, filter = solid})
                    if down.Hit and not down.StartSolid then best, bestDist = down.HitPos + Vector(0, 0, 1), dist end
                end
            end
        end
        if best then spots[#spots + 1] = best end
    end

    -- The group: the bench with the most others around it, nearest first.
    local centre, most = nil, -1
    for _, a in ipairs(spots) do
        local n = 0
        for _, b in ipairs(spots) do
            if a:DistToSqr(b) < 400 * 400 then n = n + 1 end
        end
        if n > most then centre, most = a, n end
    end
    local group = {}
    for _, spot in ipairs(spots) do
        if spot:DistToSqr(centre) < 400 * 400 then group[#group + 1] = spot end
    end
    table.sort(group, function(a, b) return a:DistToSqr(centre) < b:DistToSqr(centre) end)
    print("[CO-OP] Benches in the map: " .. #benches .. ", spawn spots beside them: " .. #group)
    return #group > 0 and group or nil
end

-- A story point that lies before the place where the others joined in.
function S.OnlyGordons(pos)
    local cfg = WAITS[C.MapName()]
    return cfg ~= nil and cfg.before(pos)
end

function S.IsWaiting(ply) return ply.CoopWaiting == true end

local function SetWaiting(ply, on)
    if (ply.CoopWaiting == true) == on then return end
    ply.CoopWaiting = on or nil
    ply:SetNWBool("CoopWaiting", on)
end

local function Clear()
    S.Wait = nil
    for _, ply in player.Iterator() do SetWaiting(ply, false) end
end

-- The G-Man intro is drawn by a "script_intro" entity, and that takes over the screen of every player who
-- is sent it. So only Gordon is, and nobody at all before he is known.
local function HideIntro()
    if not WAITS[C.MapName()] or not C.IsActive() then return end
    for _, intro in ipairs(ents.FindByClass("script_intro")) do
        for _, ply in player.Iterator() do intro:SetPreventTransmit(ply, ply ~= S.IntroFor) end
    end
end

hook.Add("PostCleanupMap", "Coop_HideIntro", HideIntro)
hook.Add("PlayerInitialSpawn", "Coop_HideIntro", HideIntro) -- before their first update from the server

-- Same for the cameras. If one has hold of somebody else, give them their own eyes back.
timer.Create("Coop_HideIntro", 0.1, 0, function()
    if not WAITS[C.MapName()] or not C.IsActive() then return end
    HideIntro()
    local gordon = S.IntroFor
    for _, ply in player.Iterator() do
        local cam = ply ~= gordon and ply:GetViewEntity()
        if IsValid(cam) and cam:GetClass() == "point_viewcontrol" then
            if S.Wait and IsValid(gordon) and gordon:GetViewEntity() ~= cam then
                cam:Fire("Disable")
                cam:Fire("Enable", "", 0.05, gordon, cam)
            end
            ply:SetViewEntity(ply)
            ply:SetFOV(0, 0)
            if ply:Alive() then
                ply:Freeze(false)
                ply:SetNotSolid(false)
            end
        end
    end
end)

-- Round start, as soon as Gordon is known (sv_coop.lua).
function S.BeginWait(gordon)
    Clear()
    local cfg = WAITS[C.MapName()]
    if not cfg or not C.IsActive() or not IsValid(gordon) then return end
    S.IntroFor = gordon
    HideIntro()
    S.Wait = {cfg = cfg, gordon = gordon, since = CurTime(), spawns = BenchSpots(cfg) or cfg.spawns}
end

-- Puts a rebel at the benches. False when nobody has to wait, or this is Gordon.
function S.PlaceWaiting(ply, slot)
    local w = S.Wait
    if not w or ply == w.gordon then return false end
    local spawns = w.spawns
    local spot = spawns[slot % #spawns + 1]
    local tr = util.TraceLine({start = spot + Vector(0, 0, 24), endpos = spot - Vector(0, 0, 48), mask = MASK_PLAYERSOLID_BRUSHONLY})
    SetWaiting(ply, true)
    C.Place(ply, tr.Hit and not tr.StartSolid and tr.HitPos + Vector(0, 0, 1) or spot, math.floor(slot / #spawns), w.cfg.yaw)
    return true
end

local function Body(ply) return IsValid(ply.FakeRagdoll) and ply.FakeRagdoll or ply end

local function Release(text)
    Clear()
    PrintMessage(HUD_PRINTCENTER, text)
    PrintMessage(HUD_PRINTTALK, "[CO-OP] " .. text)
end

timer.Create("Coop_WaitForGordon", 0.25, 0, function()
    local w = S.Wait
    if not w then return end
    if not C.IsActive() or zb.ROUND_STATE == 3 then Clear() return end

    local gordon = w.gordon
    if not IsValid(gordon) or not gordon:Alive() or gordon:Team() == TEAM_SPECTATOR then
        for _, intro in ipairs(ents.FindByClass("script_intro")) do intro:Fire("Deactivate") end -- or it stays on his screen
        Release("Gordon is not coming. Move on without him.")
        return
    end
    -- He can stand in the station for a moment before the map sends him off to the intro. Only if that
    -- never happens (edited map without the intro) does it count as arriving.
    if not w.cfg.arrived(Body(gordon):GetPos()) then
        w.away = true
    elseif w.away or CurTime() - w.since > 20 then
        Release("Gordon has arrived. Move out!")
        return
    end
    if CurTime() - w.since > MAX_WAIT then
        S.Bring(gordon, w.spawns[1] + Vector(0, 0, 6), 0, w.cfg.yaw)
        Release("Gordon has arrived. Move out!")
        return
    end

    -- Ragdolled, thrown or glitched out of the station: back to the benches.
    local zone = hg.CoopWaitZone()
    local slot = 0
    for _, ply in player.Iterator() do
        if ply ~= gordon and C.IsFriendly(ply) then
            slot = slot + 1
            local pos = Body(ply):GetPos()
            local out = zone and (pos.x < zone.mins.x - 64 or pos.x > zone.maxs.x + 64 or pos.y < zone.mins.y - 64 or pos.y > zone.maxs.y + 64
                or pos.z < zone.mins.z or pos.z > zone.maxs.z)
            if not ply.CoopWaiting or out then
                if IsValid(ply.FakeRagdoll) and hg.FakeUp then hg.FakeUp(ply, true, true) end
                S.PlaceWaiting(ply, slot)
            end
        end
    end
end)

hook.Add("PreCleanupMap", "Coop_WaitForGordon", function()
    Clear()
    S.IntroFor = nil
end)

hook.Add("PlayerDeath", "Coop_WaitForGordon", function(ply) SetWaiting(ply, false) end)

-- The intro is written for "the player". With several, the engine takes the first one on the server, so hand
-- cameras, zooms and speed changes to Gordon while the others wait.
local PERSONAL = {point_viewcontrol = true, env_zoom = true, player_speedmod = true}
hook.Add("AcceptInput", "Coop_WaitForGordon", function(ent, input, activator, caller, value)
    local w = S.Wait
    if not w or not IsValid(ent) or not IsValid(w.gordon) then return end
    local class = ent:GetClass()
    if PERSONAL[class] and activator ~= w.gordon then
        local low = string.lower(input or "")
        if low ~= "enable" and low ~= "zoom" and low ~= "unzoom" and low ~= "modifyspeed" then return end
        ent:Fire(input, value ~= nil and tostring(value) or "", 0, w.gordon, IsValid(caller) and caller or ent)
        return true
    end
    -- The intro's black screens are for Gordon only.
    if class == "env_fade" and string.lower(input or "") == "fade" then
        timer.Simple(0.1, function()
            for _, ply in player.Iterator() do
                if ply.CoopWaiting then ply:ScreenFade(bit.bor(SCREENFADE.IN, SCREENFADE.PURGE), Color(0, 0, 0, 0), 0.1, 0) end
            end
        end)
    end
end)
