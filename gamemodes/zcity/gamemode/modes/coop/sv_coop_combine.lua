--;; ===================================
--;; NPCs use the organism the way players do (server)
--;; CO-OP: Combine, Metrocops and citizens who are not part of the story. Switch: "ulx combineorganism" (!combineorganism)
--;; All other modes: every human NPC, from Half-Life 2 and from add-ons (VJ Base and so on).
--;; Switch: "ulx npcorganism" (!npcorganism)
--;; - same organs, armor, limb strength and limits as a player in Combine gear; engine health plays no part
--;; - everything that stuns or knocks down a player (hg.Fake, hg.StunPlayer, hg.LightStunPlayer) works on them
--;; - pain, shock or blackout drops them as a ragdoll; they get back up if they recover
--;;   (not Combine soldiers and Metrocops: they stay down until they die. Switch: "ulx combinegetup" (!combinegetup))
--;; - ruined arms spoil their aim or make them drop the gun
--;; Off = the old behaviour: they have an organism, but die the moment they would fall over.
--;; ===================================
hg.NPCOrganism = hg.NPCOrganism or {}
local N = hg.NPCOrganism

local enabled = CreateConVar("zb_coop_combine_organism", "1", FCVAR_ARCHIVE + FCVAR_NOTIFY, "Combine and ordinary citizens in CO-OP use the full organism system like players", 0, 1)

local outside = CreateConVar("zb_npc_organism", "1", FCVAR_ARCHIVE + FCVAR_NOTIFY, "Human NPCs use the full organism system like players in every mode except CO-OP, which has zb_coop_combine_organism", 0, 1)

local getup = CreateConVar("zb_combine_getup", "0", FCVAR_ARCHIVE + FCVAR_NOTIFY, "Combine soldiers and Metrocops get back up after being knocked down (0 = they stay down until they die)", 0, 1)
local STAY_DOWN = {npc_combine_s = true, npc_metropolice = true}

-- People only: the organs, bones and limbs are those of a human body.
local CLASSES = {npc_combine_s = true, npc_metropolice = true, npc_citizen = true}

-- In CO-OP these are story characters. Everywhere else they are people like the rest.
local OTHERS = {npc_alyx = true, npc_barney = true, npc_breen = true, npc_eli = true, npc_fisherman = true, npc_gman = true,
    npc_kleiner = true, npc_magnusson = true, npc_monk = true, npc_mossman = true, npc_odessa = true}

-- Add-on NPCs count when their model has a human skeleton.
local BONES = {"ValveBiped.Bip01_Pelvis", "ValveBiped.Bip01_Spine2", "ValveBiped.Bip01_Head1", "ValveBiped.Bip01_R_Hand", "ValveBiped.Bip01_R_Foot"}
local function IsHuman(npc)
    if not npc:IsNPC() then return false end
    local class = npc:GetClass()
    if CLASSES[class] or OTHERS[class] then return true end
    if not npc:IsScripted() then return false end
    local model = npc:GetModel() or ""
    if model == "" then return false end
    if npc.hgHumanModel ~= model then
        npc.hgHumanModel, npc.hgHuman = model, true
        for _, bone in ipairs(BONES) do
            if not npc:LookupBone(bone) then npc.hgHuman = false break end
        end
    end
    return npc.hgHuman
end

local INCAPACITATED_TIME = 25 -- same as players: unconscious with no way back
local MAX_DOWN_TIME = 60      -- nobody lies around forever, the story may be waiting for them to die
local MIN_DOWN_TIME = 3

N.Down = N.Down or {}
local Down = N.Down

-- Does this kind of NPC have the full organism in the mode that is running?
local function Wanted(npc)
    if not IsValid(npc) then return false end
    local class = npc:GetClass()
    if zb.CoopCampaign.IsActive() then return enabled:GetBool() and CLASSES[class] == true end
    return outside:GetBool() and IsHuman(npc) -- on purpose whatever hg_noorganismnpcs says, as in CO-OP
end

function N.Uses(npc)
    return Wanted(npc) and npc.organism ~= nil and not npc.organism.godmode
end

-- They need an organism even when hg_noorganismnpcs is on or they were made before this round.
local GEAR = {
    npc_combine_s = {torso = "cmb_armor", head = "cmb_helmet"},
    npc_metropolice = {torso = "metrocop_armor", head = "metrocop_helmet"},
}
function N.Ensure(npc)
    if not Wanted(npc) then return end
    if npc.organism or npc:Health() <= 0 or Down[npc] then return end
    hg.organism.Add(npc)
    hg.organism.Clear(npc.organism)
    npc.organism.fakePlayer = true
    npc.organism.godmode = zb.CoopCampaign.IsActive() and hg.CoopStory.IsStory(npc) or nil -- story characters cannot be hurt
    npc.organism.CantCheckPulse = npc:GetClass() == "npc_combine_s"
    npc.armors = table.Copy(GEAR[npc:GetClass()] or {})
    npc:SyncArmor()
end

hook.Add("OnEntityCreated", "Coop_CombineOrganism", function(ent)
    if not IsValid(ent) or not ent:IsNPC() then return end
    timer.Simple(0.2, function() N.Ensure(ent) end)
end)
timer.Create("Coop_CombineOrganism", 2, 0, function()
    for _, npc in ipairs(ents.FindByClass("npc_*")) do
        if not npc.organism then N.Ensure(npc) end
    end
end)

-- The toggle is remembered between restarts, so say it when it was left off.
hook.Add("ZB_StartRound", "Coop_CombineOrganism", function()
    if enabled:GetBool() or not zb.CoopCampaign.IsActive() then return end
    for _, ply in player.Iterator() do
        if ply:IsAdmin() then ply:ChatPrint("[CO-OP] The NPC organism system is switched OFF. !combineorganism turns it on.") end
    end
end)

-- The organism modules talk to their owner as if it were a player.
local function Nothing() end
local function Shim(npc)
    if npc.CoopOrgShim then return end
    npc.CoopOrgShim = true
    npc.Notify, npc.ResetNotification, npc.Thought, npc.NotifyBerserk = Nothing, Nothing, Nothing, Nothing
end

local function SetHidden(npc, hidden)
    npc:SetNoDraw(hidden)
    npc:SetNotSolid(hidden)
    local wep = npc:GetActiveWeapon()
    if IsValid(wep) then wep:SetNoDraw(hidden) end
    if hidden then
        npc:AddFlags(FL_NOTARGET)
        npc:AddEFlags(EFL_NO_THINK_FUNCTION)
    else
        npc:RemoveFlags(FL_NOTARGET)
        npc:RemoveEFlags(EFL_NO_THINK_FUNCTION)
        npc:NextThink(CurTime())
    end
end

local function GoDown(npc, org)
    if IsValid(npc:GetParent()) then return false end
    local vel = npc:GetVelocity()
    local body = hg.CoopStory.MakeBody(npc)
    if not body then return false end
    body.CoopStoryBody = nil -- this one can be hurt
    body.NPCBody = npc
    body.organism = org      -- hits on the body go to the same organism
    npc.armors = npc.armors or {} -- without a list every kind of armor counts as worn
    body.armors = npc.armors
    for i = 0, body:GetPhysicsObjectCount() - 1 do
        local phys = body:GetPhysicsObjectNum(i)
        if IsValid(phys) then phys:SetVelocity(vel) end
    end
    npc.FakeRagdoll = body -- hg.GetCurrentCharacter(npc) then finds the body
    npc:SetNWEntity("FakeRagdoll", body) -- clients show the wounds and bleeding on it
    body:SetNetVar("wounds", org.wounds)
    body:SetNetVar("arterialwounds", org.arterialwounds)
    body:SetNetVar("Armor", npc.armors)
    -- Hitting the ground or a wall hurts the body like a player's.
    timer.Simple(0.3, function()
        if not IsValid(body) then return end
        body:AddCallback("PhysicsCollide", function(_, data) hook.Run("Ragdoll Collide", body, data) end)
    end)
    Down[npc] = {body = body, time = 0, incap = 0, pos = npc:GetPos()}
    SetHidden(npc, true)
    return true
end

local HULL_MIN, HULL_MAX = Vector(-14, -14, 0), Vector(14, 14, 70)
local function StandSpot(npc, d)
    if IsValid(d.body) then
        local from = d.body:GetPos() + Vector(0, 0, 12)
        local tr = util.TraceHull({start = from, endpos = from - Vector(0, 0, 80), mins = HULL_MIN, maxs = HULL_MAX, mask = MASK_SOLID, filter = {npc, d.body}})
        if tr.Hit and not tr.StartSolid then return tr.HitPos end
    end
    return d.pos
end

function N.StandUp(npc)
    local d = Down[npc]
    if not d then return end
    Down[npc] = nil
    local valid = IsValid(npc)
    local pos = valid and StandSpot(npc, d)
    if IsValid(d.body) then d.body:Remove() end
    if not valid then return end
    npc.FakeRagdoll = nil
    npc:SetNWEntity("FakeRagdoll", NULL)
    npc.falling = false
    npc:SetPos(pos)
    SetHidden(npc, false)
end

function N.Kill(npc, org)
    if org.npcDying then return end
    org.npcDying = true
    org.alive = false

    local d = Down[npc]
    if d then
        -- Stay invisible: the corpse takes over the body's pose (CreateEntityRagdoll below).
        d.dying = true
        d.exploded = org.fullbodyexploded
        if IsValid(d.body) then npc:SetPos(d.body:GetPos()) end
        npc:SetNotSolid(false)
        npc:RemoveEFlags(EFL_NO_THINK_FUNCTION)
        npc:NextThink(CurTime())
    end

    local dmg = DamageInfo()
    dmg:SetDamage(10000)
    dmg:SetAttacker(IsValid(org.npcAttacker) and org.npcAttacker or npc)
    dmg:SetInflictor(npc)
    dmg:SetDamagePosition(npc:WorldSpaceCenter())
    npc:SetHealth(1)
    npc:TakeDamageInfo(dmg)

    -- Something refused the damage: do not leave an unkillable soldier behind.
    timer.Simple(3, function()
        if IsValid(npc) and npc:Health() > 0 then npc:Remove() end
    end)
end

-- Called by the organism tick after it has worked out needfake / otrub / alive.
function N.Think(npc, org, dt)
    Shim(npc)
    if org.npcDying then return end
    if not org.alive or org.npcFatal or org.fullbodyexploded or org.headamputated then N.Kill(npc, org) return end

    local d = Down[npc]
    if d and not IsValid(d.body) then N.Kill(npc, org) return end

    -- Players fall over from shock the moment they are hit and stay down until it wears off.
    if d and (org.shock or 0) <= math.max(org.shock_turn or 0, 5) then org.npcKnocked = nil end
    local now = CurTime()
    local stunned = (org.stun or 0) > now or (org.lightstun or 0) > now
    local tumbling = d and d.body:GetVelocity():LengthSqr() > 200 * 200

    if org.needfake or org.needotrub or org.npcKnocked or stunned or tumbling then
        if not d then
            if not GoDown(npc, org) then
                if org.needfake or org.needotrub then N.Kill(npc, org) end
                org.npcKnocked, org.stun, org.lightstun = nil, 0, 0
            end
            return
        end
        d.time = d.time + dt
        d.incap = (org.otrub and org.incapacitated) and d.incap + dt or 0
        if d.incap > INCAPACITATED_TIME or d.time > MAX_DOWN_TIME then N.Kill(npc, org) return end
    elseif d then
        d.time = d.time + dt
        if STAY_DOWN[npc:GetClass()] and not getup:GetBool() then
            if d.time > MAX_DOWN_TIME then N.Kill(npc, org) return end -- lying there, until it is over
        elseif d.time > MIN_DOWN_TIME then
            N.StandUp(npc)
            return
        end
    end

    if d then
        npc:AddEFlags(EFL_NO_THINK_FUNCTION)
        npc.falling = false
        npc:SetPos(d.body:GetPos())
        return
    end

    -- Standing, but hurt.
    local right = org.rarmamputated or (org.rarm or 0) >= 1
    local left = org.larmamputated or (org.larm or 0) >= 1
    local wep = npc:GetActiveWeapon()
    if IsValid(wep) and (org.rarmamputated or (right and left)) then
        npc:DropWeapon(wep)
        wep.IsSpawned = true
        wep.init = true
    end
    npc.CoopAim = npc.CoopAim or npc:GetCurrentWeaponProficiency()
    local shaky = right or left or (org.pain or 0) > 30 or (org.disorientation or 0) > 1
    npc.hgShaky = shaky or nil -- sv_npcaim.lua
    local want = shaky and WEAPON_PROFICIENCY_POOR or npc.CoopAim
    if npc:GetCurrentWeaponProficiency() ~= want then npc:SetCurrentWeaponProficiency(want) end
end

-- Put them on the floor. They get up the way players may: once shock and stun have worn off.
function N.Knock(npc)
    local org = npc.organism
    if not N.Uses(npc) or org.npcDying or org.godmode then return end
    org.npcKnocked = true
    if Down[npc] then return end
    -- Next frame: the engine may still be busy with the hit.
    timer.Simple(0, function()
        if IsValid(npc) and npc.organism == org and not Down[npc] and not org.npcDying and N.Uses(npc) then N.Think(npc, org, 0) end
    end)
end

-- Organs, bones, kicks, tasers and blasts all use these three, and all three ignore anything but players.
local function NPCOf(ent)
    if not IsValid(ent) then return end
    if ent:IsNPC() then return ent end
    return IsValid(ent.NPCBody) and ent.NPCBody or nil
end

local function Wrap(name, onNPC)
    local key = "Old" .. name
    if hg[name] and hg[name] ~= N[name .. "Wrapper"] then N[key] = hg[name] end
    if not N[key] then return end
    N[name .. "Wrapper"] = function(ent, ...)
        local npc = NPCOf(ent)
        if npc then
            if N.Uses(npc) then onNPC(npc, ...) end
            return
        end
        return N[key](ent, ...)
    end
    hg[name] = N[name .. "Wrapper"]
end

local function WrapAll()
    Wrap("Fake", function(npc) N.Knock(npc) end)
    Wrap("StunPlayer", function(npc, time)
        npc.organism.stun = math.max(npc.organism.stun or 0, CurTime() + (time or 1))
        N.Knock(npc)
    end)
    Wrap("LightStunPlayer", function(npc, time)
        npc.organism.lightstun = math.max(npc.organism.lightstun or 0, CurTime() + (time or 1))
        N.Knock(npc)
    end)
end
WrapAll()
hook.Add("InitPostEntity", "Coop_CombineStun", WrapAll) -- in case one of them was defined after this file

-- End of the organism damage hook. Returning nil keeps the old handling.
function N.PostDamage(ent, org, dmg, amount)
    local npc = ent:IsNPC() and ent or ent.NPCBody
    if not IsValid(npc) or org.npcDying or not N.Uses(npc) then return end
    org.hgNextThink = 0 -- do not wait for their next turn

    local attacker = dmg:GetAttacker()
    if IsValid(attacker) and attacker ~= npc then org.npcAttacker = attacker end
    if amount >= 500 then org.npcFatal = true end -- trigger_hurt and other scripted kills
    if ent ~= npc then return true end

    -- A hard enough push sweeps players off their feet, whatever the armor stopped.
    local now = CurTime()
    local rest = math.max((org.npcForceAt or 0) + 0.25 - now, 0) / 0.25
    org.npcForce = (org.npcForce or 0) * rest + dmg:GetDamageForce():Length() * 0.5
    org.npcForceAt = now
    if org.npcForce > 7000 then
        hg.StunPlayer(npc, 0.5)
        hg.LightStunPlayer(npc, 2)
    elseif org.npcForce > 4500 or (dmg:IsDamageType(DMG_FALL) and amount >= 100) then
        hg.LightStunPlayer(npc, 2)
    end

    -- Let a scratch through so the soldier still notices being hit, and hand the health back.
    npc:SetHealth(math.max(npc:Health(), npc:GetMaxHealth(), 40))
    dmg:SetDamage(math.min(dmg:GetDamage(), 1))
    return false
end

hook.Add("CreateEntityRagdoll", "Coop_CombineCorpse", function(npc, rag)
    local d = Down[npc]
    if not d then return end
    Down[npc] = nil
    rag:SetNoDraw(false)
    if d.exploded then SafeRemoveEntityDelayed(rag, 0) return end
    local body = d.body
    if not IsValid(body) then return end
    for i = 0, math.min(rag:GetPhysicsObjectCount(), body:GetPhysicsObjectCount()) - 1 do
        local to, from = rag:GetPhysicsObjectNum(i), body:GetPhysicsObjectNum(i)
        if IsValid(to) and IsValid(from) then
            to:SetPos(from:GetPos())
            to:SetAngles(from:GetAngles())
            to:SetVelocity(from:GetVelocity())
        end
    end
    body:Remove()
end)

hook.Add("EntityRemoved", "Coop_CombineBody", function(ent)
    local d = Down[ent]
    if not d then return end
    Down[ent] = nil
    if IsValid(d.body) then d.body:Remove() end
end)

hook.Add("PreCleanupMap", "Coop_CombineBody", function()
    for npc, d in pairs(Down) do
        Down[npc] = nil
        if IsValid(d.body) then d.body:Remove() end
    end
end)

-- Switched off while some are down: give them back to the engine.
local function Off()
    for npc, d in pairs(Down) do
        if not d.dying and not Wanted(npc) then N.StandUp(npc) end
    end
end
cvars.AddChangeCallback("zb_coop_combine_organism", Off, "Coop_CombineOrganism")
cvars.AddChangeCallback("zb_npc_organism", Off, "Coop_CombineOrganism")

