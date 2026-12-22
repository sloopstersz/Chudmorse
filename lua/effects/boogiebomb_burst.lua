-- Effet d'explosion léger : flash coloré + une trentaine de confettis.

local COLORS = {
    Color(255, 60, 200), Color(80, 200, 255), Color(255, 230, 60),
    Color(120, 255, 120), Color(180, 100, 255),
}

function EFFECT:Init(data)
    local pos = data:GetOrigin()

    local light = DynamicLight(0)
    if light then
        light.pos = pos
        light.r, light.g, light.b = 255, 80, 220
        light.brightness = 3
        light.size = 300
        light.decay = 900
        light.dietime = CurTime() + 0.35
    end

    local em = ParticleEmitter(pos)
    if not em then return end

    local flash = em:Add("sprites/light_glow02_add", pos)
    if flash then
        flash:SetDieTime(0.25)
        flash:SetStartAlpha(255)
        flash:SetEndAlpha(0)
        flash:SetStartSize(90)
        flash:SetEndSize(140)
        flash:SetColor(255, 120, 230)
    end

    for i = 1, 30 do
        local p = em:Add("effects/spark", pos)
        if p then
            local col = COLORS[math.random(#COLORS)]
            p:SetVelocity(VectorRand():GetNormalized() * math.Rand(150, 350) + Vector(0, 0, 120))
            p:SetDieTime(math.Rand(0.6, 1.1))
            p:SetStartAlpha(255)
            p:SetEndAlpha(0)
            p:SetStartSize(4)
            p:SetEndSize(0)
            p:SetStartLength(12)
            p:SetEndLength(2)
            p:SetGravity(Vector(0, 0, -400))
            p:SetAirResistance(80)
            p:SetColor(col.r, col.g, col.b)
        end
    end

    em:Finish()
end

function EFFECT:Think() return false end
function EFFECT:Render() end
