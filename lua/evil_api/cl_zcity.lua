-- Chudmorse / Z-City glue for Syhgma's evil entities (client).
-- Z-City draws the world itself from its own camera code, so ordinary CalcView hooks never get a say.
-- Route the evil cameras (inside the snake, the fungus dream, the crawler struggle...) through the
-- two places Z-City does ask: HG_OverrideView while alive, zb.CalcSpectatorView while dead.

hook.Add("HG_OverrideView", "EvilViews", function(ply, origin, angles, fov)
	if Evil.ActiveView then return Evil.ActiveView(ply, origin, angles, fov) end
end)

local function Wrap()
	if not (zb and isfunction(zb.CalcSpectatorView)) then return false end
	if zb.EvilWrappedSpectator then return true end
	local old = zb.CalcSpectatorView
	zb.EvilWrappedSpectator = true
	zb.CalcSpectatorView = function(ply, origin, angles, fov, znear, zfar)
		if Evil.ActiveView then
			local view = Evil.ActiveView(ply, origin, angles, fov, znear, zfar)
			if view then return view end
		end
		return old(ply, origin, angles, fov, znear, zfar)
	end
	return true
end

hook.Add("Think", "EvilZCityWrapSpectator", function()
	if Wrap() then hook.Remove("Think", "EvilZCityWrapSpectator") end
end)
