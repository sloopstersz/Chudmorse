--;; ===================================
--;; Round start: players can walk through each other for a while (server)
--;; From the moment they spawn until zb_grace_time seconds after the round has begun, in every mode.
--;; The collision group is networked, so the player's own game agrees and nobody rubber-bands.
--;; ===================================
local cvTime = CreateConVar("zb_grace_time", "30", FCVAR_ARCHIVE + FCVAR_NOTIFY, "Seconds after the round starts during which players can walk through each other (0 = off)", 0, 300)

local PHASED = COLLISION_GROUP_PASSABLE_DOOR -- solid to everything except players, same as the spawn protection
local phased = {} -- players we changed and still have to change back

zb.GraceUntil = zb.GraceUntil or 0

hook.Add("ZB_PreRoundStart", "zb_RoundGrace", function()
    zb.GraceUntil = cvTime:GetFloat() > 0 and math.huge or 0 -- the countdown before the round counts too
end)

hook.Add("ZB_StartRound", "zb_RoundGrace", function()
    zb.GraceUntil = CurTime() + cvTime:GetFloat()
end)

hook.Add("ZB_EndRound", "zb_RoundGrace", function() zb.GraceUntil = 0 end)

hook.Add("PlayerDisconnected", "zb_RoundGrace", function(ply) phased[ply] = nil end)

local function Standing(ply)
    return ply:Alive() and not ply:InVehicle() and not IsValid(ply.FakeRagdoll)
end

-- Turning solid inside somebody would leave both stuck.
local function Overlaps(ply)
    local pos = ply:GetPos()
    for _, other in player.Iterator() do
        if other ~= ply and Standing(other) then
            local d = other:GetPos() - pos
            if math.abs(d.x) < 36 and math.abs(d.y) < 36 and math.abs(d.z) < 76 then return true end
        end
    end
    return false
end

timer.Create("zb_RoundGrace", 0.1, 0, function()
    if zb.GraceUntil > CurTime() then
        for _, ply in player.Iterator() do
            if Standing(ply) then
                local group = ply:GetCollisionGroup()
                -- Anything else (vehicle, ragdoll, cloak, noclip) is none of our business.
                if group == COLLISION_GROUP_PLAYER then ply:SetCollisionGroup(PHASED) group = PHASED end
                if group == PHASED then phased[ply] = true end
            end
        end
        return
    end

    for ply in pairs(phased) do
        if not IsValid(ply) or ply:GetCollisionGroup() ~= PHASED then
            phased[ply] = nil
        elseif not Standing(ply) or not Overlaps(ply) then
            phased[ply] = nil
            ply:SetCollisionGroup(COLLISION_GROUP_PLAYER)
        end
    end
end)
