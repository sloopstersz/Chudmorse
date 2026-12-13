-- Chudmorse: !physcolor. Lives in ulx/modules/sh so ULX itself loads it (the gamemode can load before ULX).
if not ulx then return end

-- Physgun beam color: "!physcolor r g b" (0-255), or just "!physcolor" for a color picker. Kept across respawns
-- and reconnects.
if SERVER then
    util.AddNetworkString("ulx_physcolor_pick")
    util.AddNetworkString("ulx_physcolor_set")

    local function ApplyPhysColor(ply)
        local saved = ply:GetPData("chud_physcolor")
        if not saved then return end
        local r, g, b = string.match(saved, "(%d+) (%d+) (%d+)")
        if r then ply:SetWeaponColor(Vector(r / 255, g / 255, b / 255)) end
    end

    local function SetPhysColor(ply, r, g, b)
        r, g, b = math.Clamp(math.Round(r), 0, 255), math.Clamp(math.Round(g), 0, 255), math.Clamp(math.Round(b), 0, 255)
        ply:SetPData("chud_physcolor", r .. " " .. g .. " " .. b)
        ApplyPhysColor(ply)
        return r, g, b
    end

    hook.Add("PlayerSpawn", "ulx_physcolor", function(ply) timer.Simple(0, function() if IsValid(ply) then ApplyPhysColor(ply) end end) end)
    hook.Add("PlayerInitialSpawn", "ulx_physcolor", function(ply) timer.Simple(1, function() if IsValid(ply) then ApplyPhysColor(ply) end end) end)

    net.Receive("ulx_physcolor_set", function(_, ply)
        if (ply.NextPhysColor or 0) > CurTime() then return end
        ply.NextPhysColor = CurTime() + 0.5
        local r, g, b = net.ReadUInt(8), net.ReadUInt(8), net.ReadUInt(8)
        SetPhysColor(ply, r, g, b)
    end)

    function ulx.physcolor(calling_ply, r, g, b)
        if not IsValid(calling_ply) then return end
        if r < 0 or g < 0 or b < 0 then
            net.Start("ulx_physcolor_pick")
            net.Send(calling_ply)
            return
        end
        r, g, b = SetPhysColor(calling_ply, r, g, b)
        ULib.tsay(calling_ply, "Physgun color set to " .. r .. " " .. g .. " " .. b .. ".", true)
    end
else
    net.Receive("ulx_physcolor_pick", function()
        if IsValid(ULX_PHYSCOLOR_FRAME) then ULX_PHYSCOLOR_FRAME:Remove() end
        local frame = vgui.Create("DFrame")
        ULX_PHYSCOLOR_FRAME = frame
        frame:SetTitle("Physgun color")
        frame:SetSize(300, 290)
        frame:Center()
        frame:MakePopup()

        local mixer = vgui.Create("DColorMixer", frame)
        mixer:Dock(FILL)
        mixer:SetAlphaBar(false)
        mixer:SetPalette(true)
        local cur = LocalPlayer():GetWeaponColor()
        mixer:SetColor(Color(cur.x * 255, cur.y * 255, cur.z * 255))

        local apply = vgui.Create("DButton", frame)
        apply:Dock(BOTTOM)
        apply:SetTall(28)
        apply:SetText("Apply")
        apply.DoClick = function()
            local c = mixer:GetColor()
            net.Start("ulx_physcolor_set")
                net.WriteUInt(c.r, 8)
                net.WriteUInt(c.g, 8)
                net.WriteUInt(c.b, 8)
            net.SendToServer()
            frame:Close()
        end
    end)

    function ulx.physcolor() end
end

local physcolor = ulx.command("Fun", "ulx physcolor", ulx.physcolor, "!physcolor")
physcolor:addParam{type = ULib.cmds.NumArg, min = -1, max = 255, default = -1, hint = "red (none = picker)", ULib.cmds.optional, ULib.cmds.round}
physcolor:addParam{type = ULib.cmds.NumArg, min = -1, max = 255, default = -1, hint = "green", ULib.cmds.optional, ULib.cmds.round}
physcolor:addParam{type = ULib.cmds.NumArg, min = -1, max = 255, default = -1, hint = "blue", ULib.cmds.optional, ULib.cmds.round}
physcolor:defaultAccess(ULib.ACCESS_ADMIN)
physcolor:help("Sets your physgun color. !physcolor r g b, or just !physcolor for a color picker.")

-- Admins only. An earlier version handed it to the "user" group; take that back.
if SERVER then
    local function Revoke()
        local ucl = ULib.ucl
        local group = ucl and ucl.groups and ucl.groups[ULib.ACCESS_ALL or "user"]
        if not group or not ucl.groupDeny then return end
        local allow = group.allow or {}
        if table.HasValue(allow, "ulx physcolor") or allow["ulx physcolor"] then
            ucl.groupDeny(ULib.ACCESS_ALL or "user", "ulx physcolor")
        end
    end
    timer.Simple(5, Revoke)
end
