-- What the player class "neighbor" can do (lua/homigrad/playerclass/classes/sh_neighbor.lua), in every mode.
-- Bear traps from the radial menu (one a minute) and glue bottles (weapon_chud_gluebottle).
-- Entities: ent_chud_beartrap, ent_chud_gluebottle, ent_chud_glue
if SERVER then AddCSLuaFile() end
ChudNeighbor = ChudNeighbor or {}
local B = ChudNeighbor

B.TrapCooldown = 60   -- seconds between traps
B.TrapLimit = 6       -- traps per Neighbor, the oldest goes when there are more
B.EscapePresses = 5   -- times G
B.GlueSpeed = 0.35    -- walking speed in glue
B.GlueRadius = 90
B.GlueLimit = 30      -- puddles on the map. They stay until the round is over, like the splats you see
B.GlueHold = 60       -- seconds a body sticks at most, for people who cannot press anything
B.Fury = 2            -- as much as one Fury-13

local REACH = 100

function B.IsNeighbor(ply)
    return IsValid(ply) and ply:IsPlayer() and ply.PlayerClassName == "neighbor"
end

function B.CanAct(ply)
    if not B.IsNeighbor(ply) or not ply:Alive() or ply:InVehicle() then return false end
    if IsValid(ply.FakeRagdoll) or IsValid(ply:GetNWEntity("FakeRagdoll")) then return false end
    local org = ply.organism or {}
    return not org.otrub and not org.larmamputated and not org.rarmamputated
end

-- Both sides work this out from the same networked values, so it does not rubber-band.
hook.Add("HG_MovementCalc_2", "ChudNeighborGlue", function(mul, ply)
    if ply:GetNW2Bool("ChudGlued", false) then mul[1] = mul[1] * B.GlueSpeed end
    if ply:GetNW2Bool("ChudTrapped", false) then mul[1] = 0 end
end)

hook.Add("Move", "ChudNeighborTrap", function(ply, mv)
    if not ply:GetNW2Bool("ChudTrapped", false) or not ply:Alive() or IsValid(ply.FakeRagdoll) then return end
    mv:SetForwardSpeed(0)
    mv:SetSideSpeed(0)
    mv:SetUpSpeed(0)
    mv:SetVelocity(Vector(0, 0, math.min(mv:GetVelocity().z, 0)))
    mv:SetButtons(bit.band(mv:GetButtons(), bit.bnot(IN_JUMP)))
end)

if SERVER then
    util.AddNetworkString("ChudNeighborTrap")

    --;; ---------- placing ----------
    local function Floor(ply)
        local eye = ply:EyePos()
        local ahead = util.TraceLine({start = eye, endpos = eye + ply:GetAimVector() * REACH, filter = ply, mask = MASK_SOLID})
        local from = ahead.HitPos + ahead.HitNormal * 4
        local down = util.TraceLine({start = from, endpos = from - Vector(0, 0, 110), filter = ply, mask = MASK_SOLID})
        if not down.Hit or down.StartSolid or down.HitNormal.z < 0.7 then return end
        -- The ground, or a part of the map that does not move about.
        local ent = down.Entity
        if not down.HitWorld and (not IsValid(ent) or ent:IsPlayer() or ent:IsNPC() or ent:GetMoveType() ~= MOVETYPE_NONE and ent:GetMoveType() ~= MOVETYPE_PUSH) then return end
        return down.HitPos, down.HitNormal
    end

    net.Receive("ChudNeighborTrap", function(_, ply)
        if not B.CanAct(ply) or CurTime() < ply:GetNW2Float("ChudTrapNext", 0) then return end
        local pos, normal = Floor(ply)
        if not pos then ply:ChatPrint("There is no room for a trap there. Look at the floor.") return end

        local trap = ents.Create("ent_chud_beartrap")
        if not IsValid(trap) then return end
        local ang = normal:Angle()
        ang:RotateAroundAxis(ang:Right(), -90)
        trap:SetPos(pos + normal * 0.5)
        trap:SetAngles(ang)
        trap.Placer = ply
        trap:Spawn()
        ply:SetNW2Float("ChudTrapNext", CurTime() + B.TrapCooldown)

        ply.ChudTraps = ply.ChudTraps or {}
        for i = #ply.ChudTraps, 1, -1 do
            if not IsValid(ply.ChudTraps[i]) then table.remove(ply.ChudTraps, i) end
        end
        table.insert(ply.ChudTraps, trap)
        if #ply.ChudTraps > B.TrapLimit then table.remove(ply.ChudTraps, 1):Remove() end
    end)

    --;; ---------- being caught ----------
    local function WeldToMap(rag, num)
        return constraint.Weld(rag, game.GetWorld(), num, 0, 0, false, false)
    end

    local function HoldBody(ply, rag)
        local trap = ply.ChudTrap
        if not IsValid(trap) or not IsValid(rag) then return end
        local bone = rag:LookupBone("ValveBiped.Bip01_R_Foot")
        local num = bone and rag:TranslateBoneToPhysBone(bone)
        local phys = num and num >= 0 and rag:GetPhysicsObjectNum(num)
        if not IsValid(phys) then return end
        phys:SetPos(trap.Floor + Vector(0, 0, 5))
        local weld = WeldToMap(rag, num)
        if IsValid(weld) then trap:DeleteOnRemove(weld) end
    end

    function B.Catch(ply, trap)
        if IsValid(ply.ChudTrap) then return false end
        ply.ChudTrap = trap
        ply.ChudTrapPresses = 0
        ply:SetNW2Int("ChudTrapPresses", 0)
        ply:SetNW2Bool("ChudTrapped", true)
        local org = ply.organism
        if org then
            org.painadd = (org.painadd or 0) + 25
            org.rleg = math.max(org.rleg or 0, math.min((org.rleg or 0) + 0.25, 0.9)) -- hurts, but does not break it
        end
        local placer = trap.Placer
        if IsValid(placer) then placer.Guilt = math.max(placer.Guilt or 0, 5) end -- hitting back costs no karma
        ply:ViewPunch(Angle(8, 0, math.Rand(-6, 6)))
        return true
    end

    function B.Free(ply)
        local trap = ply.ChudTrap
        ply.ChudTrap = nil
        ply:SetNW2Bool("ChudTrapped", false)
        ply.ChudTrapSafe = CurTime() + 2 -- time to step away from the next one
        if IsValid(trap) then
            trap:EmitSound("physics/metal/metal_box_break" .. math.random(1, 2) .. ".wav", 70, 110)
            trap:Remove() -- the weld goes with it
        end
    end

    --;; Lying in glue: hands, feet and body stick to the floor, and G gets you off it like out of a trap.
    local STICKY = {"ValveBiped.Bip01_Pelvis", "ValveBiped.Bip01_Spine2", "ValveBiped.Bip01_Head1", "ValveBiped.Bip01_R_Hand", "ValveBiped.Bip01_L_Hand", "ValveBiped.Bip01_R_Foot", "ValveBiped.Bip01_L_Foot"}

    -- keep: they died, the body stays where it is
    function B.Unglue(ply, keep)
        local stuck = ply.ChudStuck
        if not stuck then return end
        ply.ChudStuck = nil
        ply:SetNW2Bool("ChudStuck", false)
        ply.ChudStuckSafe = CurTime() + 4 -- time to get up and off it
        if keep then return end
        for _, weld in pairs(stuck.welds) do
            if IsValid(weld) then weld:Remove() end
        end
        if IsValid(stuck.rag) then stuck.rag:PhysWake() end
    end

    local function InGlue(pos)
        for _, glue in ipairs(B.Puddles) do
            if IsValid(glue) then
                local d, up = pos - glue:GetPos(), glue:GetUp()
                local height = d:Dot(up)
                if height > -10 and height < 14 and (d - up * height):LengthSqr() < B.GlueRadius * B.GlueRadius then return true end
            end
        end
        return false
    end

    function B.GlueBody(ply)
        local rag, stuck = ply.FakeRagdoll, ply.ChudStuck
        if stuck and (stuck.rag ~= rag or CurTime() - stuck.since > B.GlueHold) then
            B.Unglue(ply)
            return
        end
        if not IsValid(rag) or (ply.ChudStuckSafe or 0) > CurTime() then return end
        for _, name in ipairs(STICKY) do
            local bone = rag:LookupBone(name)
            local num = bone and rag:TranslateBoneToPhysBone(bone)
            local phys = num and num >= 0 and rag:GetPhysicsObjectNum(num)
            if IsValid(phys) and not (stuck and stuck.welds[num]) and InGlue(phys:GetPos()) then
                local weld = WeldToMap(rag, num)
                if IsValid(weld) then
                    if not stuck then
                        stuck = {rag = rag, since = CurTime(), welds = {}}
                        ply.ChudStuck = stuck
                        ply.ChudTrapPresses = 0
                        ply:SetNW2Int("ChudTrapPresses", 0)
                        ply:SetNW2Bool("ChudStuck", true)
                        rag:EmitSound("physics/flesh/flesh_squishy_impact_hard" .. math.random(1, 4) .. ".wav", 70, 75)
                    end
                    stuck.welds[num] = weld
                end
            end
        end
    end

    hook.Add("Should Fake Up", "ChudNeighborGlue", function(ply)
        if ply.ChudStuck then return false end
    end)
    hook.Add("Fake Up", "ChudNeighborGlue", function(ply) B.Unglue(ply) end)

    hook.Add("PlayerButtonDown", "ChudNeighborTrap", function(ply, button)
        if button ~= KEY_G or not (IsValid(ply.ChudTrap) or ply.ChudStuck) or not ply:Alive() then return end
        if ply.ChudTrapPressed and CurTime() - ply.ChudTrapPressed < 0.08 then return end
        if ply.organism and ply.organism.otrub then return end
        ply.ChudTrapPressed = CurTime()
        ply.ChudTrapPresses = ply.ChudTrapPresses + 1
        ply:SetNW2Int("ChudTrapPresses", ply.ChudTrapPresses)
        if ply.ChudStuck and IsValid(ply.ChudStuck.rag) then
            ply.ChudStuck.rag:EmitSound("physics/flesh/flesh_squishy_impact_hard" .. math.random(1, 4) .. ".wav", 60, math.random(90, 110))
        elseif IsValid(ply.ChudTrap) then
            ply.ChudTrap:EmitSound("physics/metal/metal_solid_strain" .. math.random(1, 5) .. ".wav", 60, math.random(110, 125))
        end
        ply:ViewPunch(Angle(math.Rand(-2, 2), math.Rand(-2, 2), 0))
        if ply.ChudTrapPresses < B.EscapePresses then return end
        B.Unglue(ply)
        if IsValid(ply.ChudTrap) then B.Free(ply) end
    end)

    hook.Add("Fake", "ChudNeighborTrap", function(ply, rag)
        timer.Simple(0, function()
            if IsValid(ply) then HoldBody(ply, rag) end
        end)
    end)

    local function Reset(ply)
        B.Unglue(ply, true)
        ply.ChudTrap, ply.ChudGlueUntil, ply.ChudStuckSafe = nil, nil, nil
        ply:SetNW2Bool("ChudTrapped", false)
        ply:SetNW2Bool("ChudGlued", false)
    end
    hook.Add("PlayerDeath", "ChudNeighbor", function(ply)
        local trap = ply.ChudTrap
        Reset(ply)
        if IsValid(trap) then trap:Remove() end
    end)
    hook.Add("PlayerSpawn", "ChudNeighbor", function(ply)
        if OverrideSpawn then return end -- getting up from a ragdoll
        Reset(ply)
    end)
    hook.Add("ZB_PreRoundStart", "ChudNeighbor", function()
        for _, ply in player.Iterator() do
            Reset(ply)
            ply.ChudTraps = nil
            ply:SetNW2Float("ChudTrapNext", 0)
        end
    end)

    --;; ---------- glue ----------
    B.Puddles = B.Puddles or {}

    function B.Splash(pos, owner)
        local tr = util.TraceLine({start = pos, endpos = pos - Vector(0, 0, 400), mask = MASK_SOLID_BRUSHONLY})
        if not tr.Hit or tr.HitSky or tr.StartSolid then return end
        local glue = ents.Create("ent_chud_glue")
        if not IsValid(glue) then return end
        local ang = tr.HitNormal:Angle()
        ang:RotateAroundAxis(ang:Right(), -90)
        glue:SetPos(tr.HitPos + tr.HitNormal * 0.6)
        glue:SetAngles(ang)
        glue:Spawn()
        for i = #B.Puddles, 1, -1 do
            if not IsValid(B.Puddles[i]) then table.remove(B.Puddles, i) end
        end
        table.insert(B.Puddles, glue)
        if #B.Puddles > B.GlueLimit then table.remove(B.Puddles, 1):Remove() end
        return glue
    end

    local any = false
    timer.Create("ChudNeighborGlue", 0.15, 0, function()
        if #B.Puddles == 0 and not any then return end
        any = false
        local now = CurTime()
        for _, ply in player.Iterator() do
            if ply.ChudStuck or (ply:Alive() and IsValid(ply.FakeRagdoll) and not B.IsNeighbor(ply)) then B.GlueBody(ply) end
            if ply:Alive() and not ply:InVehicle() and not IsValid(ply.FakeRagdoll) and ply:IsOnGround() and not B.IsNeighbor(ply) then
                local pos = ply:GetPos()
                for _, glue in ipairs(B.Puddles) do
                    if IsValid(glue) then
                        local d = pos - glue:GetPos()
                        if math.abs(d.z) < 24 and d.x * d.x + d.y * d.y < B.GlueRadius * B.GlueRadius then
                            if not ply.ChudGlueUntil then ply:EmitSound("physics/flesh/flesh_squishy_impact_hard" .. math.random(1, 4) .. ".wav", 60, 80) end
                            ply.ChudGlueUntil = now + 0.6 -- it sticks to the shoes for a moment
                            break
                        end
                    end
                end
            end
            if ply.ChudGlueUntil and ply.ChudGlueUntil <= now then ply.ChudGlueUntil = nil end
            local glued = ply.ChudGlueUntil ~= nil
            any = any or glued or ply.ChudStuck ~= nil
            if ply:GetNW2Bool("ChudGlued", false) ~= glued then ply:SetNW2Bool("ChudGlued", glued) end
        end
        for i = #B.Puddles, 1, -1 do
            if not IsValid(B.Puddles[i]) then table.remove(B.Puddles, i) end
        end
    end)
    return
end

hook.Add("radialOptions", "ChudNeighbor", function()
    local ply = LocalPlayer()
    if not B.CanAct(ply) then return end
    local left = math.ceil(ply:GetNW2Float("ChudTrapNext", 0) - CurTime())
    hg.radialOptions[#hg.radialOptions + 1] = {
        function()
            if CurTime() < LocalPlayer():GetNW2Float("ChudTrapNext", 0) then return end
            net.Start("ChudNeighborTrap") net.SendToServer()
        end,
        left > 0 and ("Bear trap (" .. left .. "s)") or "Place bear trap"
    }
end)

local shade = Color(0, 0, 0, 200)
hook.Add("HUDPaint", "ChudNeighborTrap", function()
    local ply = LocalPlayer()
    if not IsValid(ply) or not ply:Alive() or not (ply:GetNW2Bool("ChudTrapped", false) or ply:GetNW2Bool("ChudStuck", false)) then return end
    local x, y = ScrW() * 0.5, ScrH() * 0.62
    local done, w = ply:GetNW2Int("ChudTrapPresses", 0), 34
    draw.SimpleTextOutlined("SPAM G TO ESCAPE", "ZB_InterfaceMediumLarge", x, y, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, shade)
    for i = 1, B.EscapePresses do
        local left = x + (i - 1 - B.EscapePresses / 2) * w + 2
        surface.SetDrawColor(0, 0, 0, 200)
        surface.DrawRect(left, y + 24, w - 4, 10)
        if i <= done then
            surface.SetDrawColor(190, 30, 30, 255)
            surface.DrawRect(left + 1, y + 25, w - 6, 8)
        end
    end
end)
