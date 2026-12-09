--;; ===================================
--;; How well the Combine shoot (server)
--;; Our guns took the NPC's exact aim, so every bullet went where it was pointed. This adds the miss.
--;; zb_combine_accuracy: 100 = never off (how it was), 0 = hits by luck only. Admins: "ulx combineaccuracy" (!combineaccuracy).
--;; At the default a standing target is hit by about 3 of 10 bullets at 12 m and by 1 of 10 at 25 m. Less while
--;; it moves, less in the first moments after they spot somebody, less with a ruined arm.
--;; ===================================
local cvAccuracy = CreateConVar("zb_combine_accuracy", "35", FCVAR_ARCHIVE + FCVAR_NOTIFY, "How accurate Combine soldiers, Metrocops, turrets and snipers are. 100 = every bullet goes exactly where they aim, 0 = very bad", 0, 100)

local WORST = 5.4        -- degrees (standard deviation) at accuracy 0
local REACTION = 1.5     -- seconds until they have settled on a new target
local LIMIT = 20         -- degrees, never further off than this

local AIMS = {npc_combine_s = true, npc_metropolice = true, npc_turret_floor = true, npc_turret_ceiling = true}

-- Normal distribution: mostly close to the middle, sometimes far off.
local function Gauss()
    return math.sqrt(-2 * math.log(1 - math.random())) * math.cos(2 * math.pi * math.random())
end

function hg.NPCAimError(npc)
    local off = WORST * (1 - math.Clamp(cvAccuracy:GetFloat(), 0, 100) / 100)
    if off <= 0 then return 0 end

    local enemy = npc:GetEnemy()
    if IsValid(enemy) then
        local now = CurTime()
        -- Not seen for a while counts as new.
        if npc.hgAimEnemy ~= enemy or now - (npc.hgAimLast or 0) > 6 then npc.hgAimEnemy, npc.hgAimSince = enemy, now end
        npc.hgAimLast = now
        off = off * (1 + 0.8 * math.Clamp(1 - (now - npc.hgAimSince) / REACTION, 0, 1))
        off = off * (1 + 0.5 * math.Clamp(enemy:GetVelocity():Length() / 250, 0, 1))
    end
    if npc.hgShaky then off = off * 1.8 end
    return off
end

function hg.NPCAim(npc, dir)
    if not IsValid(npc) or not AIMS[npc:GetClass()] then return dir end
    local off = hg.NPCAimError(npc)
    if off <= 0 then return dir end
    local ang = dir:Angle()
    local right, up = ang:Right(), ang:Up()
    local x = math.tan(math.rad(math.Clamp(Gauss() * off, -LIMIT, LIMIT)))
    local y = math.tan(math.rad(math.Clamp(Gauss() * off, -LIMIT, LIMIT)))
    local new = dir + right * x + up * y
    new:Normalize()
    return new
end

-- Half-Life guns that were not swapped for ours. Ours are fired by the weapon, so they do not come through here.
hook.Add("EntityFireBullets", "hg_npcaim", function(ent, bullet)
    if not IsValid(ent) or bullet.NpcShoot then return end
    local class = ent:GetClass()
    if class ~= "npc_combine_s" and class ~= "npc_metropolice" then return end
    bullet.Dir = hg.NPCAim(ent, bullet.Dir)
    return true
end)

-- Snipers: the laser was on you for 0.1 s and the first shot was always a hit.
function hg.SetSniperAim(npc)
    local good = math.Clamp(cvAccuracy:GetFloat() / 100, 0, 1)
    npc:SetKeyValue("misses", tostring(math.Round((1 - good) * 2)))
    npc:SetKeyValue("PaintInterval", tostring(math.Round(Lerp(good, 2, 0.1), 2)))
    npc:SetKeyValue("PaintIntervalVariance", tostring(math.Round((1 - good) * 0.75, 2)))
end

cvars.AddChangeCallback("zb_combine_accuracy", function()
    for _, npc in ipairs(ents.FindByClass("npc_sniper")) do hg.SetSniperAim(npc) end
end, "hg_npcaim")
