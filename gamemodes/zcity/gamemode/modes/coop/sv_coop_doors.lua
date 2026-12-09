--;; ===================================
--;; CO-OP: doors that characters open stay open for the team (server)
--;; Half-Life 2 shuts many doors the moment the character leading you has walked through, e.g. the vending
--;; machine at Kleiner's lab (d1_trainstation_05). One player right behind them makes it, a team does not.
--;; So when the map closes a door with a friendly character on the far side and the team still on this side:
--;; - the door waits until everybody is through, GRACE seconds after enough of them are (zb_coop_story_percent),
--;;   or STRAGGLERS seconds after the first one. Then it closes as the map wanted
--;; - whoever is left uses !stuck to get to the team
--;; ===================================
hg = hg or {}
hg.CoopStory = hg.CoopStory or {}
local S = hg.CoopStory
local C = zb.CoopCampaign

local cvHold = CreateConVar("zb_coop_hold_doors", "1", FCVAR_ARCHIVE, "Doors that characters walk through in CO-OP stay open until the team is through", 0, 1)

local LEADER_RANGE = 400  -- how far from the door the character may be when it closes
local TEAM_RANGE = 900    -- nobody closer than this: let it close
local THROUGH_RANGE = 700
local STRAGGLERS = 45     -- seconds after the first player is through before it closes anyway
local GRACE = 10          -- seconds for the rest once enough are through

local DOORS = {func_door = true, func_door_rotating = true, prop_door_rotating = true}
local LEADERS = {
    npc_alyx = true, npc_barney = true, npc_eli = true, npc_kleiner = true, npc_mossman = true, npc_monk = true, npc_dog = true,
    npc_citizen = true, npc_vortigaunt = true, npc_magnusson = true, npc_odessa = true, npc_fisherman = true,
}

S.HeldDoors = S.HeldDoors or {}
local Held = S.HeldDoors

-- Doors whose shape does not tell which way you walk through them.
local KNOWN = {
    d1_trainstation_05 = {soda_machine_entry_door_1 = {pos = Vector(-6485, -1055, 46), normal = Vector(0, 1, 0)}},
}

-- Where the closed door is and which way you walk through it. Noted at map start, while it is shut.
local function Note(door)
    if IsValid(door:GetParent()) then return end -- part of a train or lift
    local known = KNOWN[C.MapName()]
    known = known and known[string.lower(door:GetName() or "")]
    if known then door.CoopDoor = known return end
    local size = door:OBBMaxs() - door:OBBMins()
    local ang = door:GetAngles()
    local normal = size.x < size.y and ang:Forward() or ang:Right()
    normal.z = 0
    if normal:LengthSqr() < 0.1 then return end -- hatches
    normal:Normalize()
    door.CoopDoor = {pos = door:WorldSpaceCenter(), normal = normal}
end

hook.Add("PostCleanupMap", "Coop_Doors", function()
    for door in pairs(Held) do Held[door] = nil end
    if not C.IsActive() then return end
    for class in pairs(DOORS) do
        for _, door in ipairs(ents.FindByClass(class)) do Note(door) end
    end
end)

local function Side(d, pos) return (pos - d.pos):Dot(d.normal) >= 0 and 1 or -1 end

local function IsShut(door)
    if door:GetClass() == "prop_door_rotating" then return door:GetInternalVariable("m_eDoorState") == 0 end
    return door:GetInternalVariable("m_toggle_state") == 1
end

local function Where(ply) return (IsValid(ply.FakeRagdoll) and ply.FakeRagdoll or ply):GetPos() end

local function Team()
    local list = {}
    for _, ply in player.Iterator() do
        if C.IsFriendly(ply) and not S.IsWaiting(ply) then list[#list + 1] = ply end
    end
    return list
end

local function Leader(d)
    local best, dist
    for _, npc in ipairs(ents.FindInSphere(d.pos, LEADER_RANGE)) do
        if npc:IsNPC() and LEADERS[npc:GetClass()] and npc:Health() > 0 then
            local far = npc:GetPos():DistToSqr(d.pos)
            if not dist or far < dist then best, dist = npc, far end
        end
    end
    return best
end

-- The side the team still has to get to, or nil when nobody is being shut out.
local function FarSide(d)
    local leader = Leader(d)
    if not leader then return end
    local far = Side(d, leader:GetPos())
    local near, left = 0, 0
    for _, ply in ipairs(Team()) do
        local pos = Where(ply)
        if pos:DistToSqr(d.pos) < TEAM_RANGE * TEAM_RANGE then
            near = near + 1
            if Side(d, pos) ~= far then left = left + 1 end
        end
    end
    if left > 0 then return far end
end

hook.Add("AcceptInput", "Coop_Doors", function(ent, input)
    if not IsValid(ent) or not C.IsActive() then return end
    local class = ent:GetClass()
    input = string.lower(input or "")

    -- A shut area portal hides everything behind a door that is being held open.
    if input == "close" and class == "func_areaportal" and next(Held) then return true end

    if not DOORS[class] or not ent.CoopDoor then return end
    if input == "open" then
        Held[ent] = nil
        -- Some shut again by themselves after a few seconds. Not with a character leading the way.
        if cvHold:GetBool() and Leader(ent.CoopDoor) then
            local key = class == "prop_door_rotating" and "m_flAutoReturnDelay" or "m_flWait"
            local wait = ent:GetInternalVariable(key)
            if isnumber(wait) and wait >= 0 then ent:SetSaveValue(key, -1) end
        end
    elseif input == "close" then
        if ent.CoopDoorShut then ent.CoopDoorShut = nil return end -- our own
        if Held[ent] then return true end
        if not cvHold:GetBool() or zb.ROUND_STATE ~= 1 or IsShut(ent) then return end
        local far = FarSide(ent.CoopDoor)
        if not far then return end
        Held[ent] = {far = far, been = {}}
        return true
    end
end)

local function Shut(door)
    Held[door] = nil
    door.CoopDoorShut = true
    door:Fire("Close")
end

local function Watch(door, h)
    local d, team = door.CoopDoor, Team()
    if #team == 0 then return end
    local through = 0
    for _, ply in ipairs(team) do
        local pos = Where(ply)
        if pos:DistToSqr(d.pos) < THROUGH_RANGE * THROUGH_RANGE then
            local there = Side(d, pos) == h.far and math.abs((pos - d.pos):Dot(d.normal)) > 40 -- clear of the doorway
            if there then h.been[ply] = true elseif Side(d, pos) ~= h.far then h.been[ply] = nil end
        end
        if h.been[ply] then through = through + 1 end
    end
    if through == 0 then return end -- nobody is through yet: closing it now would end the game here
    h.since = h.since or CurTime()
    if through < #team then
        local now = CurTime()
        if not h.closeAt then
            if not C.Enough(through, #team, true) and now - h.since < STRAGGLERS - GRACE then return end
            h.closeAt = now + GRACE
            for _, ply in ipairs(team) do
                if not h.been[ply] then ply:ChatPrint("[CO-OP] The door to the team closes in " .. GRACE .. " seconds. If you do not make it, type !stuck.") end
            end
        end
        if now < h.closeAt then return end
        S.LeftBehind(team, h.been, true)
    end
    Shut(door)
end

timer.Create("Coop_Doors", 0.25, 0, function()
    if not next(Held) then return end
    if not C.IsActive() or zb.ROUND_STATE ~= 1 then return end
    for door, h in pairs(Held) do
        if not IsValid(door) then
            Held[door] = nil
        elseif not cvHold:GetBool() then
            Shut(door)
        else
            Watch(door, h)
        end
    end
end)
