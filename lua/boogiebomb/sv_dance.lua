-- Server side: the blast, who it catches, starting and ending the dance.
-- Chudmorse / Z-City changes: people lying ragdolled can't be made to dance (and falling over ends
-- it), Z-City's damage system counts as a hit even when it handles the damage itself, standing up
-- from a ragdoll isn't treated as a respawn, and dancers are put on their hands so no TPIK weapon
-- model stays drawn in their hands.

local C = BoogieBomb.Config

if C.AddResources then
    resource.AddSingleFile("sound/" .. C.SoundImpact)
    resource.AddSingleFile("sound/" .. C.SoundDance)
    resource.AddFile(C.BombModel) -- ajoute aussi .vvd/.vtx/.phy
    for _, mat in ipairs({ "boggie", "gray", "orange", "plateado", "rojoneon", "rosaneon", "verdeneon" }) do
        resource.AddFile("materials/models/boogiebomb/" .. mat .. ".vmt")
    end
end

util.PrecacheSound(C.SoundImpact)
util.PrecacheSound(C.SoundDance)

sound.Add({
    name    = "BoogieBomb.Dance",
    channel = CHAN_STATIC,
    volume  = 1.0,
    level   = C.SoundLevelDance,
    pitch   = 100,
    sound   = C.SoundDance,
})

-- Danseurs en cours : [joueur] = { sound = CSoundPatch, ends = CurTime }
local dancers = {}

local function endDance(ply, reason)
    local data = dancers[ply]
    if not data then return false end

    dancers[ply] = nil
    if data.sound then data.sound:Stop() end

    -- On réaffiche les armes cachées. Une arme rangée reste gérée par le moteur
    -- (il la cache lui-même) : on ne touche qu'à l'arme en main ou tombée au sol.
    for wep in pairs(data.hidden) do
        if IsValid(wep) then
            local owner = wep:GetOwner()
            if not IsValid(owner) or owner:GetActiveWeapon() == wep then
                wep:SetNoDraw(false)
            end
        end
    end

    if IsValid(ply) then
        ply:SetNW2Float(BoogieBomb.NW_END, 0)
    end

    hook.Run("BoogieBomb_DanceEnd", ply, reason)
    return true
end

-- Arrête la danse d'un joueur (raison « forced »). Renvoie true s'il dansait.
function BoogieBomb.StopDance(ply, reason)
    return endDance(ply, reason or "forced")
end

-- Fait danser un joueur. Utilisé par l'explosion ; le gamemode peut aussi
-- l'appeler directement (aucun hook CanAffect n'est consulté ici).
local function Ragdolled(ply)
    return IsValid(ply.FakeRagdoll)
end

function BoogieBomb.StartDance(ply, thrower, duration)
    if not IsValid(ply) or not ply:Alive() or Ragdolled(ply) then return false end
    duration = duration or C.DanceDuration

    if dancers[ply] then
        endDance(ply, "restart")
    end

    -- empty hands (Z-City draws TPIK weapons with its own models, hiding the weapon isn't enough)
    if ply:HasWeapon("weapon_hands_sh") then ply:SelectWeapon("weapon_hands_sh") end

    local snd = CreateSound(ply, "BoogieBomb.Dance")
    snd:SetSoundLevel(C.SoundLevelDance)
    snd:Play()

    -- stop exactly when the ActMod dance finishes (whole loops only, so it never restarts for a
    -- moment before the music would have ended); the music is cut at the same time
    local seq = BoogieBomb.FindDanceSeq and BoogieBomb.FindDanceSeq(ply)
    local len = seq and ply:SequenceDuration(seq) or 0
    if len > 0.5 then
        duration = math.max(1, math.floor(duration / len + 0.05)) * len
    end

    local now = CurTime()
    dancers[ply] = { sound = snd, ends = now + duration, hidden = {} }
    ply:SetNW2Float(BoogieBomb.NW_START, now)
    ply:SetNW2Float(BoogieBomb.NW_END, now + duration)

    hook.Run("BoogieBomb_DanceStart", ply, thrower or NULL, duration)
    return true
end

local function canReach(pos, ply)
    if not C.RequireLineOfSight then return true end
    local tr = util.TraceLine({
        start  = pos,
        endpos = ply:WorldSpaceCenter(),
        mask   = MASK_SOLID_BRUSHONLY,
    })
    return not tr.Hit
end

-- Explosion de la grenade à pos. Appelée par l'entité projectile.
function BoogieBomb.Explode(pos, thrower)
    local fx = EffectData()
    fx:SetOrigin(pos)
    util.Effect("boogiebomb_burst", fx, true, true)

    local victims = {}
    for _, ply in ipairs(player.GetAll()) do
        if ply:Alive() and not Ragdolled(ply)
            and ply:WorldSpaceCenter():DistToSqr(pos) <= C.Radius * C.Radius
            and canReach(pos, ply)
            and hook.Run("BoogieBomb_CanAffect", ply, thrower or NULL) ~= false then
            victims[#victims + 1] = ply
        end
    end

    -- the bang at the blast, the music on each dancer straight away
    sound.Play(C.SoundImpact, pos, C.SoundLevelImpact, 100, 1)
    for _, ply in ipairs(victims) do
        BoogieBomb.StartDance(ply, thrower, C.DanceDuration)
    end
    return victims
end

-- Fin naturelle (fin de la musique)
hook.Add("Think", "BoogieBomb_DanceTimer", function()
    if next(dancers) == nil then return end
    local now = CurTime()
    for ply, data in pairs(dancers) do
        if not IsValid(ply) then
            endDance(ply, "disconnect")
        elseif now >= data.ends then
            endDance(ply, "finished")
        elseif Ragdolled(ply) then
            endDance(ply, "ragdoll")
        else
            -- Rien en main pendant la danse : l'arme active est cachée pour tous
            -- (y compris celle choisie automatiquement après le lancer de la bombe).
            local wep = ply:GetActiveWeapon()
            if IsValid(wep) and not data.hidden[wep] then
                data.hidden[wep] = true
                wep:SetNoDraw(true)
            end
        end
    end
end)

-- Premier coup reçu (tout dégât réellement appliqué)
-- Z-City's damage handler often blocks the engine damage and applies it to the organism itself,
-- so "took" can be false on a real hit: any hit of 1+ damage counts.
hook.Add("PostEntityTakeDamage", "BoogieBomb_DanceHit", function(ent, dmg, took)
    local ply = ent
    if IsValid(ent) and not ent:IsPlayer() and hg and hg.RagdollOwner then ply = hg.RagdollOwner(ent) end
    if IsValid(ply) and dancers[ply] and dmg:GetDamage() >= 1 then
        endDance(ply, "damage")
    end
end)

-- Une arme lâchée pendant la danse (mort, gamemode…) doit rester visible au sol
hook.Add("PlayerDroppedWeapon", "BoogieBomb_DanceDrop", function(ply, wep)
    local data = dancers[ply]
    if data and IsValid(wep) and data.hidden[wep] then
        data.hidden[wep] = nil
        wep:SetNoDraw(false)
    end
end)

hook.Add("PostPlayerDeath", "BoogieBomb_DanceDeath", function(ply)
    endDance(ply, "death")
end)

hook.Add("PlayerSpawn", "BoogieBomb_DanceSpawn", function(ply)
    if OverrideSpawn then return end -- Z-City standing up from a ragdoll, not a respawn
    endDance(ply, "spawn")
end)

hook.Add("PlayerDisconnected", "BoogieBomb_DanceLeave", function(ply)
    endDance(ply, "disconnect")
end)
