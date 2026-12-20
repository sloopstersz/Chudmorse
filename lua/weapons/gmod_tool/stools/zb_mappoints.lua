-- Chudmorse: Map Points tool. Place and remove zbattle map points (spawns, extraction, zombie
-- spawns, ...) with the toolgun instead of standing on the spot and typing !pointnew.
--   Left click  - add a point of the selected group where you aim (facing the way you look)
--   Right click - remove the selected group's point nearest to where you aim
--   Reload      - remove the nearest point of ANY group where you aim
-- All points show up while you hold the tool; the selected group is drawn bigger.
-- Admins only. Get it with !pointtool (or zb_pointtool in console).
TOOL.Category = "ZBattle"
TOOL.Name = "Map Points"
TOOL.Command = nil
TOOL.ConfigName = ""

TOOL.ClientConVar["group"] = "zzombiesspawn"

local REMOVE_RADIUS = 96

-- Friendly names for the groups people set up most. Anything else shows its raw name.
local LABELS = {
	RandomSpawns = "Random spawns (homicide, everything)",
	Spawnpoint = "Spawnpoint",
	HMCD_TDM_T = "Team spawns: team 1 (T)",
	HMCD_TDM_CT = "Team spawns: team 2 (CT)",
	zzombiesspawn = "Zombie Survival: zombie spawns",
	zzombiesextraction = "Zombie Survival: helicopter extraction",
	zzombiesgroundextraction = "Zombie Survival: ground extraction",
	zzombiesguard = "Zombie Survival: National Guard arrival",
}

local PRESETS = {
	{"zzombiesspawn", "Zombie spawn"},
	{"zzombiesextraction", "Helicopter extraction"},
	{"zzombiesgroundextraction", "Ground extraction"},
	{"zzombiesguard", "National Guard arrival"},
	{"RandomSpawns", "Random spawn"},
}

if SERVER then
	local function Allowed(ply)
		return IsValid(ply) and ply:IsAdmin()
	end

	local function NearestPoint(group, pos)
		local points = zb.GetMapPoints(group) or {}
		local best, bestDist = nil, REMOVE_RADIUS * REMOVE_RADIUS
		for i, point in ipairs(points) do
			local p = istable(point) and point.pos or point
			if isvector(p) then
				local d = p:DistToSqr(pos)
				if d <= bestDist then best, bestDist = i, d end
			end
		end
		return best, bestDist
	end

	local function Sync(group)
		for _, admin in player.Iterator() do
			if admin:IsAdmin() then zb.SendSpecificPointsToPly(admin, group) end
		end
	end

	function TOOL:LeftClick(trace)
		local ply = self:GetOwner()
		if not Allowed(ply) then return false end

		local group = self:GetClientInfo("group")
		if not zb.Points[group] then ply:ChatPrint("Map Points: unknown group \"" .. group .. "\"") return false end

		local ang = ply:EyeAngles()
		ang.x, ang.z = 0, 0
		-- On the floor where you aim; a bit off walls/ceilings so things don't spawn inside them.
		local pos = trace.HitPos + trace.HitNormal * 2
		if trace.HitNormal.z < 0.7 then
			local down = util.TraceLine({start = pos + trace.HitNormal * 16, endpos = pos - Vector(0, 0, 512), mask = MASK_SOLID_BRUSHONLY})
			if down.Hit then pos = down.HitPos + Vector(0, 0, 2) end
		end

		zb.CreateMapPoint(group, {pos = pos, ang = ang})
		Sync(group)
		ply:ChatPrint("Map Points: added " .. group .. " #" .. #(zb.GetMapPoints(group) or {}))
		return true
	end

	function TOOL:RightClick(trace)
		local ply = self:GetOwner()
		if not Allowed(ply) then return false end

		local group = self:GetClientInfo("group")
		if not zb.Points[group] then return false end

		local index = NearestPoint(group, trace.HitPos)
		if not index then ply:ChatPrint("Map Points: no " .. group .. " point near there") return false end

		zb.RemoveMapPoint(group, index, true)
		Sync(group)
		ply:ChatPrint("Map Points: removed " .. group .. " #" .. index)
		return true
	end

	function TOOL:Reload(trace)
		local ply = self:GetOwner()
		if not Allowed(ply) then return false end

		local bestGroup, bestIndex, bestDist
		for group in pairs(zb.Points) do
			local index, dist = NearestPoint(group, trace.HitPos)
			if index and (not bestDist or dist < bestDist) then bestGroup, bestIndex, bestDist = group, index, dist end
		end
		if not bestGroup then ply:ChatPrint("Map Points: no point near there") return false end

		zb.RemoveMapPoint(bestGroup, bestIndex, true)
		Sync(bestGroup)
		ply:ChatPrint("Map Points: removed " .. bestGroup .. " #" .. bestIndex)
		return true
	end

	function TOOL:Deploy()
		local ply = self:GetOwner()
		if Allowed(ply) then zb.SendPointsToPly(ply) end
	end
end

if CLIENT then
	language.Add("tool.zb_mappoints.name", "Map Points")
	language.Add("tool.zb_mappoints.desc", "Place spawn, extraction and other zbattle map points")
	language.Add("tool.zb_mappoints.left", "Add a point of the selected group")
	language.Add("tool.zb_mappoints.right", "Remove the nearest point of the selected group")
	language.Add("tool.zb_mappoints.reload", "Remove the nearest point of any group")

	TOOL.Information = {
		{name = "left"},
		{name = "right"},
		{name = "reload"},
	}

	local function GroupColor(group)
		local data = zb.Points and zb.Points[group]
		return (data and data.Color) or Color(255, 255, 255)
	end

	local function HoldingTool()
		local ply = LocalPlayer()
		if not IsValid(ply) then return false end
		local wep = ply:GetActiveWeapon()
		return IsValid(wep) and wep:GetClass() == "gmod_tool" and ply:GetInfo("gmod_toolmode") == "zb_mappoints"
	end

	hook.Add("PostDrawTranslucentRenderables", "zb_mappoints_draw", function(depth, sky)
		if depth or sky or not HoldingTool() or not zb.ClPoints then return end
		local selected = GetConVarString("zb_mappoints_group")
		render.SetColorMaterial()
		for group, points in pairs(zb.ClPoints) do
			if not istable(points) then continue end
			local col = GroupColor(group)
			local sel = group == selected
			for _, point in ipairs(points) do
				local pos = istable(point) and point.pos or point
				if not isvector(pos) then continue end
				local ang = istable(point) and isangle(point.ang) and point.ang or angle_zero
				cam.IgnoreZ(true)
					render.DrawWireframeSphere(pos + Vector(0, 0, 8), sel and 12 or 5, 8, 8, col)
					render.DrawLine(pos, pos + ang:Forward() * (sel and 32 or 16), col)
					if sel then render.DrawWireframeBox(pos, Angle(0, ang.y, 0), Vector(-16, -16, 0), Vector(16, 16, 72), col) end
				cam.IgnoreZ(false)
			end
		end
	end)

	hook.Add("HUDPaint", "zb_mappoints_labels", function()
		if not HoldingTool() or not zb.ClPoints then return end
		local selected = GetConVarString("zb_mappoints_group")
		local eye = LocalPlayer():EyePos()
		for group, points in pairs(zb.ClPoints) do
			if not istable(points) then continue end
			local sel = group == selected
			for i, point in ipairs(points) do
				local pos = istable(point) and point.pos or point
				if not isvector(pos) or (not sel and pos:DistToSqr(eye) > 1500 * 1500) then continue end
				local s = (pos + Vector(0, 0, sel and 80 or 20)):ToScreen()
				if s.visible then
					draw.SimpleTextOutlined(group .. " #" .. i, sel and "DermaDefaultBold" or "DermaDefault", s.x, s.y, GroupColor(group), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
				end
			end
		end

		local count = istable(zb.ClPoints[selected]) and #zb.ClPoints[selected] or 0
		draw.SimpleTextOutlined("Placing: " .. (LABELS[selected] or selected) .. "  (" .. count .. " on this map)", "DermaLarge", ScrW() * 0.5, ScrH() * 0.8, GroupColor(selected), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
	end)

	function TOOL.BuildCPanel(panel)
		panel:Help("Left click adds a point where you aim, right click removes the nearest one of the selected group, reload removes the nearest point of any group. All points show while you hold this tool.")

		panel:Help("Quick pick:")
		for _, preset in ipairs(PRESETS) do
			local btn = panel:Button(preset[2])
			btn.DoClick = function() RunConsoleCommand("zb_mappoints_group", preset[1]) end
		end

		local list = vgui.Create("DListView")
		list:SetTall(260)
		list:SetMultiSelect(false)
		list:AddColumn("Point group")
		list:AddColumn("Points"):SetFixedWidth(50)
		panel:AddItem(list)

		local function Fill()
			list:Clear()
			local groups = {}
			for group in pairs(zb.ClPoints or {}) do groups[group] = true end
			for group in pairs(zb.Points or {}) do groups[group] = true end
			for group in SortedPairs(groups) do
				if group == "Example" then continue end
				local points = zb.ClPoints and zb.ClPoints[group]
				local line = list:AddLine(LABELS[group] or group, istable(points) and #points or 0)
				line.group = group
				if group == GetConVarString("zb_mappoints_group") then line:SetSelected(true) end
			end
		end

		list.OnRowSelected = function(_, _, line)
			if line.group then RunConsoleCommand("zb_mappoints_group", line.group) end
		end

		local refresh = panel:Button("Refresh from server")
		refresh.DoClick = function()
			if zb.GetAllPoints then zb.GetAllPoints() end
			timer.Simple(0.5, function() if IsValid(list) then Fill() end end)
		end

		if zb.GetAllPoints then zb.GetAllPoints() end
		timer.Simple(0.5, function() if IsValid(list) then Fill() end end)
	end
end
