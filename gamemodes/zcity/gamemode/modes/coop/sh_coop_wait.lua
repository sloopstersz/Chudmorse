--;; ===================================
--;; CO-OP: the rebels wait for Gordon (shared part)
--;; Keeps waiting players inside a box. Runs on client and server so it does not rubber-band.
--;; ===================================
hg = hg or {}

-- box = where waiting players may walk. d1_trainstation_01: the platform, from just beside the train
-- door (so the train and Gordon have room), and the hall behind it, up to the corridor to the checkpoint.
hg.CoopWaitZones = {
    d1_trainstation_01 = {
        mins = Vector(-5130, -3300, -200),
        maxs = Vector(-3500, -1330, 400),
    },
}

function hg.CoopWaitZone()
    local map = string.lower(game.GetMap())
    return hg.CoopWaitZones[map] or hg.CoopWaitZones[string.gsub(map, "_?d$", "")]
end

hook.Add("FinishMove", "Coop_WaitForGordon", function(ply, mv)
    if not ply:GetNWBool("CoopWaiting", false) or IsValid(ply.FakeRagdoll) then return end
    local zone = hg.CoopWaitZone()
    if not zone then return end
    local pos, vel = mv:GetOrigin(), mv:GetVelocity()
    local x, y = math.Clamp(pos.x, zone.mins.x, zone.maxs.x), math.Clamp(pos.y, zone.mins.y, zone.maxs.y)
    if x == pos.x and y == pos.y then return end
    if math.abs(x - pos.x) > 64 or math.abs(y - pos.y) > 64 then return end -- far outside: the server brings them back
    if x ~= pos.x then vel.x = 0 end
    if y ~= pos.y then vel.y = 0 end
    mv:SetOrigin(Vector(x, y, pos.z))
    mv:SetVelocity(vel)
end)
