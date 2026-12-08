--;; ===================================
--;; CO-OP: the laser eyes of a story character who has had enough (client)
--;; sv_coop_story.lua decides everything; this only draws it.
--;; ===================================
local beam, glow = Material("sprites/physbeama"), Material("sprites/light_glow02_add")
local RED, WHITE = Color(255, 30, 20), Color(255, 225, 215)
local Lasers = {}

net.Receive("coop_story_laser", function()
    local npc, ply, charge, fire = net.ReadEntity(), net.ReadEntity(), net.ReadFloat(), net.ReadFloat()
    if not IsValid(npc) or not IsValid(ply) then return end
    local now = CurTime()
    Lasers[npc] = {ply = ply, start = now, fire = now + charge, stop = now + charge + fire}
end)

local function Eyes(npc)
    local id = npc:LookupAttachment("eyes")
    local att = id and id > 0 and npc:GetAttachment(id)
    if att then return att.Pos, att.Ang end
    return npc:EyePos(), npc:GetAngles()
end

hook.Add("PostDrawTranslucentRenderables", "Coop_StoryLaser", function(depth, skybox)
    if depth or skybox or not next(Lasers) then return end
    local now = CurTime()
    for npc, l in pairs(Lasers) do
        if not IsValid(npc) or now > l.stop then Lasers[npc] = nil continue end

        -- Follow the target until it fires; after that there is nothing left to follow.
        if now < l.fire or not l.goal then
            if IsValid(l.ply) then
                local rag = l.ply:GetNWEntity("FakeRagdoll")
                l.goal = (IsValid(rag) and rag or l.ply):WorldSpaceCenter()
            elseif not l.goal then
                Lasers[npc] = nil
                continue
            end
        end

        local pos, ang = Eyes(npc)
        local firing = now >= l.fire
        local size = firing and 14 * math.Rand(0.8, 1.2) * math.Clamp((l.stop - now) / 0.15, 0, 1) or 1
        local grow = firing and 30 or 4 + 18 * math.Clamp((now - l.start) / math.max(l.fire - l.start, 0.01), 0, 1)
        for side = -1, 1, 2 do
            local from = pos + ang:Right() * side * 1.3 + ang:Forward()
            local scroll = now * 6
            render.SetMaterial(beam)
            render.DrawBeam(from, l.goal, size, scroll, scroll + 4, RED)
            if firing then render.DrawBeam(from, l.goal, size * 0.4, scroll, scroll + 4, WHITE) end
            render.SetMaterial(glow)
            render.DrawSprite(from, grow, grow, RED)
        end
        if firing then
            render.SetMaterial(glow)
            render.DrawSprite(l.goal, 90, 90, RED)
        end
    end
end)
