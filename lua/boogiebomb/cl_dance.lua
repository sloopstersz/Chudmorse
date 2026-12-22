-- Client side: the dance animation (everyone sees it), forced third person, and weapon switching
-- blocked for whoever is dancing.

local C = BoogieBomb.Config
local IsDancing = BoogieBomb.IsDancing

-- Animation : on relance le geste « taunt » en boucle sur chaque danseur.
-- Chaque client le fait pour tous les joueurs, donc tout le monde le voit.
hook.Add("Think", "BoogieBomb_DanceAnim", function()
    local now = CurTime()
    for _, ply in ipairs(player.GetAll()) do
        if IsDancing(ply) and not BoogieBomb.FindDanceSeq(ply) then -- ActMod dance plays as the main animation instead
            if (ply.BoogieBomb_NextGesture or 0) <= now then
                local seq = ply:SelectWeightedSequence(C.DanceAct)
                if seq and seq >= 0 then
                    ply:AnimRestartGesture(GESTURE_SLOT_CUSTOM, C.DanceAct, true)
                    ply.BoogieBomb_NextGesture = now + math.max(ply:SequenceDuration(seq) - 0.05, 0.5)
                else
                    ply.BoogieBomb_NextGesture = now + 1
                end
            end
        elseif ply.BoogieBomb_NextGesture then
            ply.BoogieBomb_NextGesture = nil
            ply:AnimResetGestureSlot(GESTURE_SLOT_CUSTOM)
        end
    end
end)

-- Caméra 3e personne obligatoire
local hullMin, hullMax = Vector(-4, -4, -4), Vector(4, 4, 4)

-- Builds the camera from scratch every frame (the player's own eye position and angles, fresh
-- copies, no roll, the player's normal FOV). Reusing the angle/FOV the camera code passes in let
-- Z-City's per-frame camera tweaks pile up on them, so the view spun off and went black.
local fovDesired = GetConVar("fov_desired")

local function DanceView(ply)
    if not IsDancing(ply) then return end

    local eye = ply:EyePos()
    local ea = ply:EyeAngles()
    local ang = Angle(ea.p, ea.y, 0)
    local tr = util.TraceHull({
        start  = eye,
        endpos = eye - ang:Forward() * C.CameraDistance + ang:Up() * 10,
        mins   = hullMin,
        maxs   = hullMax,
        filter = ply,
        mask   = MASK_SOLID,
    })

    local fov = math.Clamp(fovDesired and fovDesired:GetFloat() or 90, 75, 110)
    return { origin = Vector(tr.HitPos), angles = ang, fov = fov, drawviewer = true }
end

hook.Add("CalcView", "BoogieBomb_ThirdPerson", function(ply)
    if hg and hg.ExternalView then return end -- Z-City: handled by HG_OverrideView below
    return DanceView(ply)
end)
-- Z-City renders the scene itself and only asks this hook for outside cameras
hook.Add("HG_OverrideView", "BoogieBomb_ThirdPerson", DanceView)

hook.Add("ShouldDrawLocalPlayer", "BoogieBomb_ThirdPerson", function(ply)
    if IsDancing(ply) then return true end
end)

-- Pas de viewmodel (CW 2.0 / M9K / TFA) pendant la danse
hook.Add("PreDrawViewModel", "BoogieBomb_HideVM", function(vm, ply)
    if IsDancing(ply) then return true end
end)

-- Molette, touches 1-6, dernière arme : bloquées
local blockedBinds = { invnext = true, invprev = true, lastinv = true }

hook.Add("PlayerBindPress", "BoogieBomb_BlockBinds", function(ply, bind, pressed)
    if not IsDancing(ply) then return end
    local b = string.lower(bind)
    if blockedBinds[b] or string.StartsWith(b, "slot") then
        return true
    end
end)

hook.Add("HUDShouldDraw", "BoogieBomb_HideWeaponSelect", function(name)
    if name == "CHudWeaponSelection" and IsDancing(LocalPlayer()) then
        return false
    end
end)
