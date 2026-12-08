--;; End-of-chapter vote: continue the story, or go back to normal Z-City through the map vote.
local state, frame

local C = {
    bg = Color(8, 8, 10, 246), card = Color(26, 26, 28, 240), hover = Color(42, 42, 46, 250), badge = Color(6, 6, 7, 240),
    orange = Color(255, 150, 30), red = Color(200, 30, 36), text = Color(236, 236, 236), silver = Color(215, 215, 220),
    dim = Color(150, 150, 154), edge = Color(255, 255, 255, 40),
}

local function U(n) return math.floor(n * ScrH() / 1080 + 0.5) end

local function Fonts()
    local f = "Verily Serif Mono"
    surface.CreateFont("ChudCoop_Label", {font = f, size = U(14), weight = 800})
    surface.CreateFont("ChudCoop_Text",  {font = f, size = U(14), weight = 400})
    surface.CreateFont("ChudCoop_Head",  {font = f, size = U(22), weight = 500})
    surface.CreateFont("ChudCoop_Title", {font = f, size = U(30), weight = 800})
    surface.CreateFont("ChudCoop_Small", {font = f, size = U(23), weight = 800})
    surface.CreateFont("ChudCoop_Pct",   {font = f, size = U(25), weight = 800})
end
Fonts()

local function Close()
    if IsValid(frame) then frame:Remove() end
    frame = nil
end

local function Cast(choice)
    if not state or state.result ~= nil or state.mine == choice then return end
    state.mine = choice
    net.Start("coop_chapter_cast")
        net.WriteUInt(choice, 2)
    net.SendToServer()
    surface.PlaySound("garrysmod/ui_click.wav")
end

local function Wrap(text, font, maxw)
    surface.SetFont(font)
    local lines, line = {}, ""
    for word in string.gmatch(text, "%S+") do
        local try = line == "" and word or (line .. " " .. word)
        if line == "" or surface.GetTextSize(try) <= maxw then
            line = try
        else
            lines[#lines + 1] = line
            line = word
        end
    end
    if line ~= "" then lines[#lines + 1] = line end
    return lines
end

local function Ring(cx, cy, r, thick, frac, col)
    if frac <= 0 then return end
    draw.NoTexture()
    surface.SetDrawColor(col)
    local seg, ri = 60, r - thick
    local steps = seg * frac
    for i = 0, math.ceil(steps) - 1 do
        local a1 = math.rad(-90 + i / seg * 360)
        local a2 = math.rad(-90 + math.min(i + 1, steps) / seg * 360)
        surface.DrawPoly({
            {x = cx + math.cos(a1) * r,  y = cy + math.sin(a1) * r},
            {x = cx + math.cos(a2) * r,  y = cy + math.sin(a2) * r},
            {x = cx + math.cos(a2) * ri, y = cy + math.sin(a2) * ri},
            {x = cx + math.cos(a1) * ri, y = cy + math.sin(a1) * ri},
        })
    end
end

local function Card(parent, choice, x, y, w, h, tag, tagCol, title, desc)
    -- Long chapter names get the smaller font and a second line instead of being cut off.
    local inner = w - U(32)
    surface.SetFont("ChudCoop_Title")
    local titleFont, step = "ChudCoop_Title", U(34)
    if surface.GetTextSize(title) > inner then titleFont, step = "ChudCoop_Small", U(27) end
    local titleLines = Wrap(title, titleFont, inner)
    local descLines = Wrap(desc, "ChudCoop_Text", inner)

    local b = vgui.Create("DButton", parent)
    b:SetText("")
    b:SetPos(x, y)
    b:SetSize(w, h)
    b.s, b.v, b.hf, b.bar = 1, 0, 0, 0
    b.OnCursorEntered = function(s) s.v = s.v + 0.7 surface.PlaySound("garrysmod/ui_hover.wav") end
    b.DoClick = function(s) s.v = s.v - 1.6 s.flash = CurTime() Cast(choice) end
    b.Paint = function(s, pw, ph)
        if not state then return true end
        local dt = math.min(FrameTime(), 1 / 30)
        local open = state.result == nil
        local hov = s:IsHovered() and open
        s.hf = Lerp(dt * 12, s.hf, hov and 1 or 0)
        s.v = (s.v + ((hov and 1.02 or 1) - s.s) * 300 * dt) * math.max(0, 1 - 14 * dt)
        s.s = s.s + s.v * dt

        local old = DisableClipping(true)
        local gw, gh = pw * s.s, ph * s.s
        local gx, gy = (pw - gw) / 2, (ph - gh) / 2
        surface.SetDrawColor(Lerp(s.hf, C.card.r, C.hover.r), Lerp(s.hf, C.card.g, C.hover.g), Lerp(s.hf, C.card.b, C.hover.b), 245)
        surface.DrawRect(gx, gy, gw, gh)

        local count = choice == 1 and state.a or state.b
        local voted = state.a + state.b
        s.bar = Lerp(dt * 8, s.bar, voted > 0 and count / voted or 0)
        surface.SetDrawColor(255, 255, 255, 16)
        surface.DrawRect(gx, gy, gw * s.bar, gh)

        local mine, won = state.mine == choice, state.result == choice
        surface.SetDrawColor(mine and C.red or hov and tagCol or Color(255, 255, 255, 60))
        surface.DrawRect(gx, gy, U(3), gh)
        if hov or won then
            surface.SetDrawColor(tagCol.r, tagCol.g, tagCol.b, won and 220 or 110 * s.hf)
            surface.DrawOutlinedRect(gx, gy, gw, gh, won and 2 or 1)
        end
        if s.flash then
            local t = (CurTime() - s.flash) / 0.4
            if t < 1 then
                surface.SetDrawColor(255, 255, 255, 50 * (1 - t))
                surface.DrawRect(gx, gy, gw, gh)
            else
                s.flash = nil
            end
        end

        local bs = U(22)
        surface.SetDrawColor(C.badge)
        surface.DrawRect(gx + U(14), gy + U(14), bs, bs)
        draw.SimpleText(tostring(choice), "ChudCoop_Label", gx + U(14) + bs / 2, gy + U(14) + bs / 2, C.text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText(mine and (tag .. "  -  YOUR VOTE") or tag, "ChudCoop_Label", gx + U(46), gy + U(14) + bs / 2, tagCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

        local ty = gy + U(54)
        for _, line in ipairs(titleLines) do
            draw.SimpleText(line, titleFont, gx + U(16), ty, C.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
            ty = ty + step
        end
        ty = ty + U(8)
        for _, line in ipairs(descLines) do
            draw.SimpleText(line, "ChudCoop_Text", gx + U(16), ty, C.dim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
            ty = ty + U(18)
        end

        draw.SimpleText(count == 1 and "1 vote" or (count .. " votes"), "ChudCoop_Text", gx + U(16), gy + gh - U(22), C.dim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText((voted > 0 and math.Round(count / voted * 100) or 0) .. "%", "ChudCoop_Pct", gx + gw - U(16), gy + gh - U(22), C.text, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

        if not open and not won then
            surface.SetDrawColor(6, 6, 7, 190)
            surface.DrawRect(gx, gy, gw, gh)
        end
        DisableClipping(old)
        return true
    end
    return b
end

local function Build()
    Close()
    if not state then return end
    local w, h = math.min(U(820), ScrW() - U(40)), U(380)
    local f = vgui.Create("EditablePanel")
    f:SetSize(w, h)
    f:Center()
    f:MakePopup()
    f:SetKeyboardInputEnabled(false)
    f:SetAlpha(0)
    f:AlphaTo(255, 0.25)
    local pad, gap = U(22), U(14)
    f.Paint = function(s, pw, ph)
        if not state then return end
        if hg and hg.DrawBlur then hg.DrawBlur(s, 4) end
        surface.SetDrawColor(C.bg)
        surface.DrawRect(0, 0, pw, ph)
        surface.SetDrawColor(C.edge)
        surface.DrawOutlinedRect(0, 0, pw, ph, 1)
        surface.SetDrawColor(C.orange)
        surface.DrawRect(0, 0, pw, U(3))

        draw.SimpleText("CHAPTER COMPLETE", "ChudCoop_Label", pad, U(30), C.dim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText(state.done, "ChudCoop_Head", pad, U(56), C.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        local sub
        if state.result == nil then
            sub = (state.a + state.b) .. "/" .. state.total .. " voted  ·  click or press 1 / 2  ·  a tie keeps going"
        else
            sub = state.result == 1 and "Loading the next chapter..." or "Opening the map vote..."
        end
        draw.SimpleText(sub, "ChudCoop_Text", pad, U(82), C.dim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

        local left = state.result == nil and math.max(0, state.endTime - CurTime()) or 0
        local urgent = left > 0 and left <= 5
        local r = U(30)
        local cx, cy = pw - pad - r, U(54)
        Ring(cx, cy, r, U(4), 1, Color(255, 255, 255, 60))
        Ring(cx, cy, r, U(4), math.Clamp(left / state.duration, 0, 1), urgent and C.red or C.silver)
        draw.SimpleText(math.ceil(left), "ChudCoop_Pct", cx, cy, urgent and C.red or C.text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    local bw, top = math.floor((w - pad * 2 - gap) / 2), U(112)
    Card(f, 1, pad, top, bw, h - top - pad, "CONTINUE", C.orange, state.upcoming, state.contText)
    Card(f, 2, pad + bw + gap, top, bw, h - top - pad, "SAVE & QUIT", C.silver, "Back to Z-City", state.quitText)
    frame = f
end

hook.Add("OnScreenSizeChanged", "ChudCoop_Fonts", function()
    Fonts()
    if IsValid(frame) then Build() end
end)

net.Receive("coop_chapter_vote", function()
    state = {
        done = net.ReadString(), upcoming = net.ReadString(),
        contText = net.ReadString(), quitText = net.ReadString(),
        endTime = net.ReadFloat(), duration = 20, a = 0, b = 0, total = 1,
    }
    local mine = net.ReadUInt(2)
    state.mine = mine > 0 and mine or nil
    timer.Remove("ChudCoop_Close")
    if IsValid(hmcdEndMenu) then hmcdEndMenu:Remove() hmcdEndMenu = nil end
    if zb.RemoveFade then zb.RemoveFade() end
    Build()
    surface.PlaySound("buttons/blip1.wav")
    system.FlashWindow()
end)

net.Receive("coop_chapter_tally", function()
    local a, b, total = net.ReadUInt(8), net.ReadUInt(8), net.ReadUInt(8)
    if state then state.a, state.b, state.total = a, b, total end
end)

net.Receive("coop_chapter_result", function()
    local stay = net.ReadBool()
    if not state then return end
    state.result = stay and 1 or 2
    surface.PlaySound("buttons/button9.wav")
    chat.AddText(color_white, stay and "[CO-OP] Continuing to " or "[CO-OP] Campaign saved. Heading back to normal Z-City.", C.dim, stay and state.upcoming or "")
    timer.Create("ChudCoop_Close", 2.8, 1, function() Close() state = nil end)
end)

local was = {}
hook.Add("Think", "ChudCoop_VoteKeys", function()
    if not state or not IsValid(frame) then return end
    for i, key in ipairs({KEY_1, KEY_2}) do
        local down = input.IsKeyDown(key)
        if down and not was[i] and not gui.IsGameUIVisible() and not IsValid(vgui.GetKeyboardFocus()) then Cast(i) end
        was[i] = down
    end
end)
