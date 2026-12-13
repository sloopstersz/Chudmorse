-- Chudmorse: live placement editor for the SCP:SL TPIK items.
--
--   chud_scpsl_tpik_editor   opens the slider window for the item you're holding, with three tabs:
--     Item        where the whole item (rig) sits in front of the eyes, and its size
--     Right hand  extra offset for the right hand on top of the animation (view-space position, hand rotation)
--     Left hand   the same for the left hand
--   Where an item sits on the body while put away is edited with the body_pos command (chud_scpsl/sh_bodypos.lua).
--   Moving a slider changes it for you right away (preview).
--   "Save for everyone" (superadmin) stores it on the server in data/chud_scpsl_tpik.json and sends it to every
--   player now and to everyone who joins later, so no file edit or restart is needed.
--   "Reset" goes back to the values in the weapon file, "Copy Lua" copies lines to paste into the weapon file.
--   chud_scpsl_tpik_tune x y z [p y r] [scale]   item placement from the console, preview only.
CHUD_SCPSL = CHUD_SCPSL or {}
CHUD_SCPSL.Tune = CHUD_SCPSL.Tune or {}
CHUD_SCPSL.TuneClasses = {weapon_jailbird = true, weapon_scpsl_018 = true, weapon_scpslmicrohid = true}

local DATA_FILE = "chud_scpsl_tpik.json"

-- every tunable SWEP field, in network order
local FIELDS = {
	{"HoldPos", "vec"}, {"HoldAng", "ang"}, {"modelscale2", "num"},
	{"HandRPos", "vec"}, {"HandRAng", "ang"},
	{"HandLPos", "vec"}, {"HandLAng", "ang"},
	{"HandItemPos", "vec"}, {"HandItemAng", "ang"}, {"HandItemScale", "num"},
}

local function copy(kind, v)
	if kind == "vec" then return Vector(v or vector_origin) end
	if kind == "ang" then return Angle(v or angle_zero) end
	return v or 1
end

-- the weapon file's own values
local function defaults(stored)
	if not stored._tuneDefault then
		local d = {}
		for _, f in ipairs(FIELDS) do d[f[1]] = copy(f[2], stored[f[1]]) end
		stored._tuneDefault = d
	end
	return stored._tuneDefault
end

function CHUD_SCPSL.GetDefaultPlacement(class)
	local stored = weapons.GetStored(class)
	return stored and defaults(stored)
end

-- put a placement (table keyed by field; missing fields = weapon file value) on the weapon and everything holding it
function CHUD_SCPSL.SetPlacement(class, p)
	local stored = weapons.GetStored(class)
	if not stored then return end
	local def = defaults(stored)
	p = p or {}
	for _, f in ipairs(FIELDS) do
		local v = copy(f[2], p[f[1]] ~= nil and p[f[1]] or def[f[1]])
		stored[f[1]] = v
		for _, w in ipairs(ents.FindByClass(class)) do w[f[1]] = copy(f[2], v) end
	end
end

function CHUD_SCPSL.GetPlacement(w)
	local p = {}
	for _, f in ipairs(FIELDS) do p[f[1]] = copy(f[2], w[f[1]]) end
	return p
end

-- saved JSON <-> placement
local function fromSaved(t, class)
	if not istable(t) then return end
	-- saved before the weapon's placement meaning changed (SWEP.TuneVersion): ignore, use the file's values
	local stored = class and weapons.GetStored(class)
	if stored and (tonumber(t._v) or 1) < (stored.TuneVersion or 1) then return end
	local p = {}
	-- older saves: {pos, ang, scale}
	if t.pos then t.HoldPos = t.pos end
	if t.ang then t.HoldAng = t.ang end
	if t.scale then t.modelscale2 = t.scale end
	for _, f in ipairs(FIELDS) do
		local v = t[f[1]]
		if f[2] == "num" then
			if tonumber(v) then p[f[1]] = math.Clamp(tonumber(v), 0.1, 4) end
		elseif istable(v) then
			local a, b, c = tonumber(v[1]) or 0, tonumber(v[2]) or 0, tonumber(v[3]) or 0
			p[f[1]] = f[2] == "vec" and Vector(a, b, c) or Angle(a, b, c)
		end
	end
	return p
end

local function flatten(p)
	local out = {}
	for _, f in ipairs(FIELDS) do
		local v = p[f[1]]
		if f[2] == "num" then out[#out + 1] = v
		elseif f[2] == "vec" then out[#out + 1] = v.x out[#out + 1] = v.y out[#out + 1] = v.z
		else out[#out + 1] = v.p out[#out + 1] = v.y out[#out + 1] = v.r end
	end
	return out
end
local FLOATS = 26

local function unflatten(vals)
	local p, i = {}, 1
	for _, f in ipairs(FIELDS) do
		if f[2] == "num" then p[f[1]] = vals[i] i = i + 1
		else p[f[1]] = {vals[i], vals[i + 1], vals[i + 2]} i = i + 3 end
	end
	return p
end

-- apply every saved placement (after the weapons are (re)registered and whenever the table changes)
function CHUD_SCPSL.ApplyTune()
	for class in pairs(CHUD_SCPSL.TuneClasses) do
		CHUD_SCPSL.SetPlacement(class, fromSaved(CHUD_SCPSL.Tune[class], class))
	end
end

if SERVER then
	util.AddNetworkString("chud_scpsl_tune")      -- server -> client: the whole table
	util.AddNetworkString("chud_scpsl_tune_req")  -- client -> server: send me the table
	util.AddNetworkString("chud_scpsl_tune_set")  -- client -> server: save / reset one class (superadmin)

	local raw = file.Read(DATA_FILE, "DATA")
	CHUD_SCPSL.Tune = (raw and util.JSONToTable(raw)) or {}

	local function send(target)
		net.Start("chud_scpsl_tune")
		net.WriteString(util.TableToJSON(CHUD_SCPSL.Tune))
		if target then net.Send(target) else net.Broadcast() end
	end

	net.Receive("chud_scpsl_tune_req", function(_, ply)
		if (ply.ChudSCPSLTuneReq or 0) > CurTime() then return end
		ply.ChudSCPSLTuneReq = CurTime() + 2
		send(ply)
	end)

	net.Receive("chud_scpsl_tune_set", function(_, ply)
		if not IsValid(ply) or not ply:IsSuperAdmin() then return end
		local class = net.ReadString()
		if not CHUD_SCPSL.TuneClasses[class] then return end
		if net.ReadBool() then
			CHUD_SCPSL.Tune[class] = nil
		else
			local v = {}
			for i = 1, FLOATS do v[i] = net.ReadFloat() end
			for i = 1, FLOATS do if v[i] ~= v[i] or math.abs(v[i]) > 1000 then return end end -- no NaN / junk
			CHUD_SCPSL.Tune[class] = unflatten(v)
			local stored = weapons.GetStored(class)
			CHUD_SCPSL.Tune[class]._v = stored and stored.TuneVersion or 1
		end
		file.Write(DATA_FILE, util.TableToJSON(CHUD_SCPSL.Tune, true))
		CHUD_SCPSL.ApplyTune()
		send()
		ply:ChatPrint("[SCP:SL] Saved " .. class .. " placement for everyone.")
	end)
else
	net.Receive("chud_scpsl_tune", function()
		CHUD_SCPSL.Tune = util.JSONToTable(net.ReadString()) or {}
		CHUD_SCPSL.ApplyTune()
	end)
	hook.Add("InitPostEntity", "ChudSCPSLTuneRequest", function()
		net.Start("chud_scpsl_tune_req") net.SendToServer()
	end)

	local function activeClass()
		local w = LocalPlayer():GetActiveWeapon()
		if IsValid(w) and CHUD_SCPSL.TuneClasses[w:GetClass()] then return w:GetClass(), w end
	end

	local function luaLines(class, p)
		local lines = {"-- " .. class}
		for _, f in ipairs(FIELDS) do
			local v = p[f[1]]
			if f[2] == "num" then lines[#lines + 1] = string.format("SWEP.%s = %.3f", f[1], v)
			elseif f[2] == "vec" then lines[#lines + 1] = string.format("SWEP.%s = Vector(%.2f, %.2f, %.2f)", f[1], v.x, v.y, v.z)
			else lines[#lines + 1] = string.format("SWEP.%s = Angle(%.2f, %.2f, %.2f)", f[1], v.p, v.y, v.r) end
		end
		return table.concat(lines, "\n")
	end

	concommand.Add("chud_scpsl_tpik_tune", function(_, _, args)
		local class, w = activeClass()
		if not class then print("Hold a SCP:SL item first.") return end
		local p = CHUD_SCPSL.GetPlacement(w)
		if #args > 0 then
			local n = function(i, d) return tonumber(args[i] or "") or d end
			p.HoldPos = Vector(n(1, p.HoldPos.x), n(2, p.HoldPos.y), n(3, p.HoldPos.z))
			p.HoldAng = Angle(n(4, p.HoldAng.p), n(5, p.HoldAng.y), n(6, p.HoldAng.r))
			p.modelscale2 = n(7, p.modelscale2)
			CHUD_SCPSL.SetPlacement(class, p)
		end
		print(luaLines(class, p))
	end)

	local editor
	concommand.Add("chud_scpsl_tpik_editor", function()
		local class, w = activeClass()
		if not class then chat.AddText(Color(200, 60, 60), "[SCP:SL] ", color_white, "Hold the jailbird, SCP-018 or Micro-H.I.D. first.") return end
		if IsValid(editor) then editor:Remove() end

		local p = CHUD_SCPSL.GetPlacement(w)
		local sliders = {}
		local function push() CHUD_SCPSL.SetPlacement(class, p) end

		local frame = vgui.Create("DFrame")
		editor = frame
		frame:SetTitle("SCP:SL placement - " .. (w.PrintName or class))
		frame:SetSize(400, 380)
		frame:SetPos(ScrW() - 420, ScrH() / 2 - 190)
		frame:MakePopup()
		frame:SetKeyboardInputEnabled(false)

		local sheet = vgui.Create("DPropertySheet", frame)
		sheet:Dock(FILL)

		local function tab(name, icon)
			local panel = vgui.Create("DPanel", sheet)
			panel.Paint = nil
			sheet:AddSheet(name, panel, icon)
			return panel
		end
		local function add(parent, label, min, max, get, set)
			local s = vgui.Create("DNumSlider", parent)
			s:Dock(TOP)
			s:DockMargin(4, 2, 4, 2)
			s:SetText(label)
			s:SetMinMax(min, max)
			s:SetDecimals(2)
			s:SetDark(true)
			s:SetValue(get())
			s.OnValueChanged = function(_, v) set(v) push() end
			s.Refresh = function() s:SetValue(get()) end
			sliders[#sliders + 1] = s
		end
		local function vecSliders(parent, key, range)
			add(parent, "Forward", -range, range, function() return p[key].x end, function(v) p[key].x = v end)
			add(parent, "Right", -range, range, function() return p[key].y end, function(v) p[key].y = v end)
			add(parent, "Up", -range, range, function() return p[key].z end, function(v) p[key].z = v end)
		end
		local function angSliders(parent, key, range)
			add(parent, "Pitch", -range, range, function() return p[key].p end, function(v) p[key].p = v end)
			add(parent, "Yaw", -range, range, function() return p[key].y end, function(v) p[key].y = v end)
			add(parent, "Roll", -range, range, function() return p[key].r end, function(v) p[key].r = v end)
		end

		local item = tab("Item", "icon16/wrench.png")
		add(item, "Forward", -20, 40, function() return p.HoldPos.x end, function(v) p.HoldPos.x = v end)
		add(item, "Right", -25, 25, function() return p.HoldPos.y end, function(v) p.HoldPos.y = v end)
		add(item, "Up", -40, 25, function() return p.HoldPos.z end, function(v) p.HoldPos.z = v end)
		angSliders(item, "HoldAng", 60)
		add(item, "Size", 0.3, 2, function() return p.modelscale2 end, function(v) p.modelscale2 = v end)

		local rh = tab("Right hand", "icon16/arrow_right.png")
		vecSliders(rh, "HandRPos", 12)
		angSliders(rh, "HandRAng", 90)

		local lh = tab("Left hand", "icon16/arrow_left.png")
		vecSliders(lh, "HandLPos", 12)
		angSliders(lh, "HandLAng", 90)

		if w.HandItemModel then
			-- the item held in the right hand (SCP-018's ball): nudge from where SCP:SL's animation holds it (0 = exact)
			local held = tab("Held item", "icon16/sport_soccer.png")
			add(held, "Towards fingertips (+) / wrist (-)", -6, 6, function() return p.HandItemPos.x end, function(v) p.HandItemPos.x = v end)
			add(held, "Into the hand (+) / off the palm (-)", -6, 6, function() return p.HandItemPos.y end, function(v) p.HandItemPos.y = v end)
			add(held, "Pinky side (+) / thumb side (-)", -6, 6, function() return p.HandItemPos.z end, function(v) p.HandItemPos.z = v end)
			angSliders(held, "HandItemAng", 180)
			add(held, "Size (1 = fits the fingers)", 0.3, 2, function() return p.HandItemScale end, function(v) p.HandItemScale = v end)
		end


		local row = vgui.Create("DPanel", frame)
		row:Dock(BOTTOM)
		row:SetTall(28)
		row:DockMargin(0, 6, 0, 0)
		row.Paint = nil

		local superadmin = LocalPlayer():IsSuperAdmin()
		local save = vgui.Create("DButton", row)
		save:Dock(LEFT) save:SetWide(130) save:SetText("Save for everyone")
		save:SetEnabled(superadmin)
		if not superadmin then save:SetTooltip("Superadmins only. Your changes are a preview just for you.") end
		save.DoClick = function()
			net.Start("chud_scpsl_tune_set")
			net.WriteString(class)
			net.WriteBool(false)
			for _, v in ipairs(flatten(p)) do net.WriteFloat(v) end
			net.SendToServer()
		end

		local reset = vgui.Create("DButton", row)
		reset:Dock(LEFT) reset:DockMargin(6, 0, 0, 0) reset:SetWide(100) reset:SetText("Reset")
		reset:SetTooltip("Back to the weapon file's values (for everyone too, if you're a superadmin).")
		reset.DoClick = function()
			local def = CHUD_SCPSL.GetDefaultPlacement(class)
			if not def then return end
			for _, f in ipairs(FIELDS) do p[f[1]] = copy(f[2], def[f[1]]) end
			for _, s in ipairs(sliders) do s:Refresh() end
			push()
			if superadmin then
				net.Start("chud_scpsl_tune_set") net.WriteString(class) net.WriteBool(true) net.SendToServer()
			end
		end

		local copyBtn = vgui.Create("DButton", row)
		copyBtn:Dock(FILL) copyBtn:DockMargin(6, 0, 0, 0) copyBtn:SetText("Copy Lua")
		copyBtn.DoClick = function()
			SetClipboardText(luaLines(class, p))
			chat.AddText(Color(200, 60, 60), "[SCP:SL] ", color_white, "Copied. Paste it into lua/chud_scpsl for " .. class .. ".")
		end
	end)
end
