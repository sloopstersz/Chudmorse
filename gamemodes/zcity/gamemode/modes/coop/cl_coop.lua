MODE.name = "coop"

local MODE = MODE

net.Receive("coop_start",function()
    surface.PlaySound("hl2mode1.wav")
	zb.RemoveFade()
	hg.DynaMusic:Start("hl_coop")
end)

local teams = {
	[0] = {
		objective = "Go to the end of the map!",
		name = "rebel",
		color1 = Color(155,55,0),
		color2 = Color(129,129,129)
	}
}

function MODE:RenderScreenspaceEffects()
    if zb.ROUND_START + 7.5 < CurTime() then return end
    local fade = math.Clamp(zb.ROUND_START + 7.5 - CurTime(),0,1)

    surface.SetDrawColor(0,0,0,255 * fade)
    surface.DrawRect(-1,-1,ScrW() + 1,ScrH() + 1)
end

function MODE:HUDPaint()

	local startTimer = GetGlobalVar("coop_first_round_timer", 0)

	if startTimer > CurTime() then
		surface.SetFont("ZB_HomicideMediumLarge")

		local w, h = surface.GetTextSize("Awaiting players: ")
		local w2, h2 = surface.GetTextSize("00:00")

		surface.SetTextPos(sw * 0.5 - (w + w2) * 0.5, sh * 0.1 - h * 0.5)
		surface.SetTextColor(Color(0,162,255, 255))
		surface.DrawText("Awaiting players: ")
		
		surface.SetTextPos(sw * 0.5 + (w - w2) * 0.5, sh * 0.1 - h * 0.5)
		surface.DrawText(string.FormattedTime(startTimer - CurTime(), "%02i:%02i"))
	end

    if zb.ROUND_START + 8.5 < CurTime() then return end

	if not lply:Alive() then return end
	zb.RemoveFade()
    local fade = math.Clamp(zb.ROUND_START + 8 - CurTime(),0,1)
	local team_ = lply:Team()
    draw.SimpleText("Homicide | CO-OP", "ZB_HomicideMediumLarge", sw * 0.5, sh * 0.1, Color(0,162,255, 255 * fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    local Rolename = (lply.role and lply.role.name) or "Unknown"
    local ColorRole = teams[0].color1
    ColorRole.a = 255 * fade
    draw.SimpleText("You are "..Rolename , "ZB_HomicideMediumLarge", sw * 0.5, sh * 0.5, ColorRole, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

    local Objective = lply.PlayerClassName == "Gordon" and "Lead the resistance to victory!" or "Get to the end of the map together!"
    local ColorObj = teams[0].color2
    ColorObj.a = 255 * fade
    draw.SimpleText( Objective, "ZB_HomicideMedium", sw * 0.5, sh * 0.9, ColorObj, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

BlurBackground = BlurBackground or hg.DrawBlur

function MODE:RoundStart()
    if IsValid(hmcdEndMenu) then
        hmcdEndMenu:Remove()
        hmcdEndMenu = nil
    end
end

-- Countdown to the next level (server: libraries/sv_coop_campaign.lua)
local colBack, colBar, colText, colSub = Color(12, 12, 14, 220), Color(255, 140, 20), Color(255, 255, 255), Color(190, 190, 190)
local lastAt, lastSecond, length = 0, 0, 1

hook.Add("HUDPaint", "Coop_ExitCountdown", function()
    local at = GetGlobalFloat("coop_exit_at", 0)
    local left = at - CurTime()
    if left <= 0 then return end
    if math.abs(at - lastAt) > 0.5 then lastAt, length = at, math.max(left, 1) end

    local second = math.ceil(left)
    if second ~= lastSecond then
        lastSecond = second
        if second <= 5 then surface.PlaySound("buttons/blip1.wav") end
    end

    local scrw, scrh = ScrW(), ScrH()
    local w, h = math.max(scrw * 0.2, 300), math.max(scrh * 0.09, 84)
    local x, y = scrw * 0.5 - w * 0.5, scrh * 0.04
    surface.SetDrawColor(colBack)
    surface.DrawRect(x, y, w, h)
    surface.SetDrawColor(colBar)
    surface.DrawRect(x, y + h - 4, w * math.Clamp(left / length, 0, 1), 4)

    draw.SimpleText("NEXT LEVEL IN " .. string.FormattedTime(second, "%02i:%02i"), "ZB_InterfaceMediumLarge", scrw * 0.5, y + h * 0.36, colText, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    local through, total = GetGlobalInt("coop_exit_through", 0), GetGlobalInt("coop_exit_total", 0)
    local sub = through < total and (through .. " / " .. total .. " players at the exit") or "Everyone is through"
    draw.SimpleText(sub, "ZB_InterfaceMedium", scrw * 0.5, y + h * 0.7, colSub, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end)

-- Story point: how many are there and when it goes on (server: sv_coop_story.lua)
hook.Add("HUDPaint", "Coop_StoryPoint", function()
    local need = GetGlobalInt("coop_story_need", 0)
    if need <= 0 or GetGlobalFloat("coop_exit_at", 0) > CurTime() then return end
    local ply = LocalPlayer()
    if not IsValid(ply) or not ply:Alive() then return end

    local at = GetGlobalFloat("coop_story_at", 0)
    local left = math.max(math.ceil(at - CurTime()), 0)
    local text
    if GetGlobalBool("coop_story_leaving", false) then
        text = "The team moves on in " .. left
    else
        text = "Story point  " .. GetGlobalInt("coop_story_here", 0) .. " / " .. need .. (at > 0 and ("   goes on in " .. left) or "")
    end
    draw.SimpleTextOutlined(text, "ZB_InterfaceMedium", ScrW() * 0.5, ScrH() * 0.04, colSub, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, colBack)
end)

-- Story point reached: a banner at the top of the screen for a few seconds (server: sv_coop_story.lua)
local reached = {at = 0, who = ""}
local REACHED_TIME = 4
net.Receive("coop_story_reached", function()
    reached.at = CurTime()
    reached.who = net.ReadString()
    surface.PlaySound("buttons/button17.wav")
end)

hook.Add("HUDPaint", "Coop_StoryReached", function()
    local t = CurTime() - reached.at
    if reached.at <= 0 or t > REACHED_TIME then return end
    -- fade in over 0.25 s, out over the last second
    local alpha = math.Clamp(math.min(t / 0.25, (REACHED_TIME - t) / 1), 0, 1)

    local scrw, scrh = ScrW(), ScrH()
    local w, h = math.max(scrw * 0.24, 340), math.max(scrh * 0.075, 70)
    -- below the exit countdown box when that is up
    local y = (GetGlobalFloat("coop_exit_at", 0) > CurTime() and scrh * 0.15 or scrh * 0.06) - (1 - math.min(t / 0.25, 1)) * 12
    local x = scrw * 0.5 - w * 0.5

    surface.SetDrawColor(colBack.r, colBack.g, colBack.b, colBack.a * alpha)
    surface.DrawRect(x, y, w, h)
    surface.SetDrawColor(colBar.r, colBar.g, colBar.b, 255 * alpha)
    surface.DrawRect(x, y, w, 3)

    local sub = reached.who ~= "" and (reached.who .. " reached it, the story moves on") or "The story moves on"
    draw.SimpleText("STORY POINT REACHED", "ZB_InterfaceMediumLarge", scrw * 0.5, y + h * 0.4, Color(colText.r, colText.g, colText.b, 255 * alpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    draw.SimpleText(sub, "ZB_InterfaceMedium", scrw * 0.5, y + h * 0.75, Color(colSub.r, colSub.g, colSub.b, 255 * alpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end)

-- First map: rebels wait on the platform (server: sv_coop_wait.lua)
hook.Add("HUDPaint", "Coop_WaitForGordon", function()
    local ply = LocalPlayer()
    if not IsValid(ply) or not ply:Alive() or not ply:GetNWBool("CoopWaiting", false) then return end
    local x, y = ScrW() * 0.5, ScrH() * 0.07
    draw.SimpleTextOutlined("Waiting for Gordon's train", "ZB_InterfaceMediumLarge", x, y, colText, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, colBack)
    draw.SimpleTextOutlined("You can move on once he gets off.", "ZB_InterfaceMedium", x, y + 32, colSub, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, colBack)
end)
