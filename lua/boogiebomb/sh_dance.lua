-- Shared dance state (a NW2 float only the server writes) and blocking weapon use while dancing.

local NW_END = "BoogieBomb_DanceEnd"
local NW_START = "BoogieBomb_DanceStart"

-- Vrai si le joueur danse en ce moment.
function BoogieBomb.IsDancing(ply)
    if not IsValid(ply) or not ply:IsPlayer() then return false end
    return ply:GetNW2Float(NW_END, 0) > CurTime()
end

-- Heure (CurTime) de fin de danse, 0 si le joueur ne danse pas.
function BoogieBomb.GetDanceEnd(ply)
    if not IsValid(ply) then return 0 end
    return ply:GetNW2Float(NW_END, 0)
end

BoogieBomb.NW_END = NW_END
BoogieBomb.NW_START = NW_START

function BoogieBomb.GetDanceStart(ply)
    if not IsValid(ply) then return 0 end
    return ply:GetNW2Float(NW_START, 0)
end

-- Touches retirées pendant la danse : tir, visée, rechargement, zoom.
-- Ça couvre CW 2.0, M9K et TFA, qui lisent tous KeyDown / KeyPressed.
local BLOCKED = bit.bor(IN_ATTACK, IN_ATTACK2, IN_RELOAD, IN_ZOOM,
    IN_JUMP, IN_DUCK, IN_FORWARD, IN_BACK, IN_MOVELEFT, IN_MOVERIGHT, IN_SPEED, IN_WALK)

hook.Add("StartCommand", "BoogieBomb_BlockWeapon", function(ply, cmd)
    if not BoogieBomb.IsDancing(ply) then return end

    cmd:RemoveKey(BLOCKED)
    cmd:ClearMovement() -- rooted to the spot while dancing

    local impulse = cmd:GetImpulse()
    if impulse ~= 0 and impulse ~= 100 then -- 100 = lampe torche, on la laisse
        cmd:SetImpulse(0)
    end
end)

-- Pose de base « mains vides » pendant la danse : sinon la danse se superpose
-- à la pose de l'arme (bras serrés comme pour viser). Ce hook passe avant
-- la traduction propre à l'arme (CW 2.0, M9K, TFA…).
local EMPTY_HANDS = {
    [ACT_MP_STAND_IDLE]  = ACT_HL2MP_IDLE,
    [ACT_MP_WALK]        = ACT_HL2MP_WALK,
    [ACT_MP_RUN]         = ACT_HL2MP_RUN,
    [ACT_MP_CROUCH_IDLE] = ACT_HL2MP_IDLE_CROUCH,
    [ACT_MP_CROUCHWALK]  = ACT_HL2MP_WALK_CROUCH,
    [ACT_MP_JUMP]        = ACT_HL2MP_JUMP_SLAM,
    [ACT_MP_SWIM]        = ACT_HL2MP_SWIM,
    [ACT_LAND]           = ACT_LAND,
}

hook.Add("TranslateActivity", "BoogieBomb_EmptyHands", function(ply, act)
    if BoogieBomb.IsDancing(ply) then
        return EMPTY_HANDS[act]
    end
end)

-- Interdit de changer d'arme. On laisse passer si l'arme actuelle n'existe plus
-- (ex. la grenade vient d'être retirée après le lancer).
hook.Add("PlayerSwitchWeapon", "BoogieBomb_BlockSwitch", function(ply, old, new)
    if BoogieBomb.IsDancing(ply) and IsValid(old) then
        return true
    end
end)


-- ---------------------------------------------------------------------------
-- ActMod "Dance Moves": find the sequence on the player's model and play it as their main animation.
-- ---------------------------------------------------------------------------
local C = BoogieBomb.Config
local seqCache = {}

function BoogieBomb.FindDanceSeq(ply)
    local model = ply:GetModel() or ""
    local cached = seqCache[model]
    if cached ~= nil then return cached or nil end
    local found = false
    if C.DanceSequence then
        local id = ply:LookupSequence(C.DanceSequence)
        if id and id >= 0 then found = id end
    end
    if not found then
        local best
        for id, name in pairs(ply:GetSequenceList() or {}) do
            local low = string.lower(name)
            for rank, pat in ipairs(C.DanceSeqPatterns) do
                if string.find(low, pat, 1, true) then
                    -- prefer ActMod's own names (amod_ / f_), then the earliest pattern
                    local score = rank + ((string.StartsWith(low, "amod_") or string.StartsWith(low, "f_")) and 0 or 10)
                    if not best or score < best[1] then best = { score, id } end
                    break
                end
            end
        end
        found = best and best[2] or false
    end
    seqCache[model] = found
    return found or nil
end

hook.Add("CalcMainActivity", "BoogieBomb_DanceSeq", function(ply, vel)
    if not BoogieBomb.IsDancing(ply) then return end
    local seq = BoogieBomb.FindDanceSeq(ply)
    if not seq then return end -- no ActMod: the taunt gesture is used instead
    ply.BoogieBomb_Seq = seq
    return ACT_INVALID, seq
end)

-- drive the dance's frame from the time the dance started, so it loops and stays in sync for everyone
hook.Add("UpdateAnimation", "BoogieBomb_DanceSeq", function(ply)
    if not BoogieBomb.IsDancing(ply) then
        ply.BoogieBomb_Seq = nil
        return
    end
    local seq = ply.BoogieBomb_Seq
    if not seq then return end
    local len = ply:SequenceDuration(seq)
    if not len or len <= 0 then return end
    local started = BoogieBomb.GetDanceStart(ply)
    local ends = BoogieBomb.GetDanceEnd(ply)
    local t = math.Clamp(CurTime(), started, ends - 0.02) - started -- never wraps back to frame 0 at the end
    ply:SetCycle((t / len) % 1)
    ply:SetPlaybackRate(0)
end)

concommand.Add("boogiebomb_findseq", function(ply, _, args)
    if not IsValid(ply) then return end
    local want = string.lower(args[1] or "dance")
    local n = 0
    for id, name in pairs(ply:GetSequenceList() or {}) do
        if string.find(string.lower(name), want, 1, true) then
            print(id, name)
            n = n + 1
        end
    end
    local seq = BoogieBomb.FindDanceSeq(ply)
    print(n .. " matches. Boogie Bomb will use: " .. (seq and ply:GetSequenceName(seq) or "the default taunt (nothing found)"))
end)

-- no sliding around either: kill sideways speed (gravity still works)
hook.Add("SetupMove", "BoogieBomb_Rooted", function(ply, mv)
    if not BoogieBomb.IsDancing(ply) then return end
    mv:SetForwardSpeed(0)
    mv:SetSideSpeed(0)
    mv:SetUpSpeed(0)
    local v = mv:GetVelocity()
    mv:SetVelocity(Vector(0, 0, math.min(v.z, 0)))
end)
