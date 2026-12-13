-- Chudmorse: where weapons sit on your body while they're put away, for ANY weapon.
--
--   body_pos   opens the editor: pick one of your weapons, turn "Show on body" on/off, pick the bone it hangs on
--              (back, shoulders, hips, thighs...) and move/turn/resize it with sliders. While the window is open a
--              copy of your character stands in front of you, back turned, so you can see it.
--              "Save for everyone" (superadmin) stores it on the server (data/chud_body_pos.json) and sends it to
--              every player now and later. "Reset" goes back to the weapon's own setting.
--
-- Z-City guns (homigrad_base) already draw themselves on the body: this only changes their holsteredBone /
-- holsteredPos / holsteredAng / shouldntDrawHolstered. Everything else (melee, items, the SCP:SL items) is drawn here
-- with its world model when SWEP.DrawOnBack is on, at BackBone / BackPos / BackAng / BackScale.
CHUD_BODY = CHUD_BODY or {}
CHUD_BODY.Saved = CHUD_BODY.Saved or {}

local DATA_FILE = "chud_body_pos.json"

CHUD_BODY.Bones = {
	{"Upper back", "ValveBiped.Bip01_Spine2"},
	{"Shoulders", "ValveBiped.Bip01_Spine4"},
	{"Lower back", "ValveBiped.Bip01_Spine1"},
	{"Hips", "ValveBiped.Bip01_Pelvis"},
	{"Right thigh", "ValveBiped.Bip01_R_Thigh"},
	{"Left thigh", "ValveBiped.Bip01_L_Thigh"},
	{"Right shin", "ValveBiped.Bip01_R_Calf"},
	{"Left shin", "ValveBiped.Bip01_L_Calf"},
	{"Right shoulder", "ValveBiped.Bip01_R_Clavicle"},
	{"Left shoulder", "ValveBiped.Bip01_L_Clavicle"},
	{"Right upper arm", "ValveBiped.Bip01_R_UpperArm"},
	{"Left upper arm", "ValveBiped.Bip01_L_UpperArm"},
	{"Head", "ValveBiped.Bip01_Head1"},
}

local function isGun(t) return t and t.ishgweapon end

-- the weapon's own setting, as a plain table {show, bone, pos, ang, scale}
local function ownSetting(stored)
	if stored._bodyDefault then return stored._bodyDefault end
	local d
	if isGun(stored) then
		d = {show = not stored.shouldntDrawHolstered, bone = stored.holsteredBone or "ValveBiped.Bip01_Spine2",
			pos = Vector(stored.holsteredPos or vector_origin), ang = Angle(stored.holsteredAng or angle_zero), scale = 1}
	else
		d = {show = stored.DrawOnBack and true or false, bone = stored.BackBone or "ValveBiped.Bip01_Spine2",
			pos = Vector(stored.BackPos or Vector(0, 0, 9)), ang = Angle(stored.BackAng or angle_zero), scale = stored.BackScale or 1}
	end
	stored._bodyDefault = d
	return d
end

function CHUD_BODY.GetSetting(class)
	local stored = weapons.GetStored(class)
	if not stored then return end
	local saved = CHUD_BODY.Saved[class]
	local d = ownSetting(stored)
	if not istable(saved) then return table.Copy(d) end
	local p, a = saved.pos or {}, saved.ang or {}
	return {
		show = saved.show ~= false,
		bone = isstring(saved.bone) and saved.bone or d.bone,
		pos = Vector(tonumber(p[1]) or 0, tonumber(p[2]) or 0, tonumber(p[3]) or 0),
		ang = Angle(tonumber(a[1]) or 0, tonumber(a[2]) or 0, tonumber(a[3]) or 0),
		scale = math.Clamp(tonumber(saved.scale) or 1, 0.1, 4),
	}
end

-- put a setting on the weapon class and every copy of it
function CHUD_BODY.SetSetting(class, s)
	local stored = weapons.GetStored(class)
	if not stored or not s then return end
	ownSetting(stored)
	local function put(t)
		if isGun(stored) then
			t.shouldntDrawHolstered = not s.show
			t.holsteredBone = s.bone
			t.holsteredPos = Vector(s.pos)
			t.holsteredAng = Angle(s.ang)
		else
			t.DrawOnBack = s.show
			t.BackBone = s.bone
			t.BackPos = Vector(s.pos)
			t.BackAng = Angle(s.ang)
			t.BackScale = s.scale
		end
	end
	put(stored)
	for _, w in ipairs(ents.FindByClass(class)) do put(w) end
end

function CHUD_BODY.ApplyAll()
	for class in pairs(CHUD_BODY.Saved) do
		CHUD_BODY.SetSetting(class, CHUD_BODY.GetSetting(class))
	end
end

-- also once everything is registered (and after the SCP:SL items re-register)
hook.Add("InitPostEntity", "ChudBodyPosApply", function() CHUD_BODY.ApplyAll() end)

if SERVER then
	util.AddNetworkString("chud_body_pos")      -- server -> client: the whole table
	util.AddNetworkString("chud_body_pos_req")  -- client -> server: send it to me
	util.AddNetworkString("chud_body_pos_set")  -- client -> server: save / reset one class (superadmin)

	local raw = file.Read(DATA_FILE, "DATA")
	CHUD_BODY.Saved = (raw and util.JSONToTable(raw)) or {}
	hook.Add("Initialize", "ChudBodyPosApply", function() CHUD_BODY.ApplyAll() end)

	local function send(target)
		net.Start("chud_body_pos")
		net.WriteString(util.TableToJSON(CHUD_BODY.Saved))
		if target then net.Send(target) else net.Broadcast() end
	end

	net.Receive("chud_body_pos_req", function(_, ply)
		if (ply.ChudBodyPosReq or 0) > CurTime() then return end
		ply.ChudBodyPosReq = CurTime() + 2
		send(ply)
	end)

	net.Receive("chud_body_pos_set", function(_, ply)
		if not IsValid(ply) or not ply:IsSuperAdmin() then return end
		local class = net.ReadString()
		local stored = weapons.GetStored(class)
		if not stored then return end
		if net.ReadBool() then
			local own = ownSetting(stored)
			CHUD_BODY.Saved[class] = nil
			CHUD_BODY.SetSetting(class, table.Copy(own))
		else
			local show = net.ReadBool()
			local bone = string.sub(net.ReadString(), 1, 64)
			local v = {}
			for i = 1, 7 do v[i] = net.ReadFloat() end
			for i = 1, 7 do if v[i] ~= v[i] or math.abs(v[i]) > 1000 then return end end
			CHUD_BODY.Saved[class] = {show = show, bone = bone, pos = {v[1], v[2], v[3]}, ang = {v[4], v[5], v[6]},
				scale = math.Clamp(v[7], 0.1, 4)}
			CHUD_BODY.SetSetting(class, CHUD_BODY.GetSetting(class))
		end
		file.Write(DATA_FILE, util.TableToJSON(CHUD_BODY.Saved, true))
		send()
		ply:ChatPrint("[body_pos] Saved " .. class .. " for everyone.")
	end)
	return
end

net.Receive("chud_body_pos", function()
	local new = util.JSONToTable(net.ReadString()) or {}
	-- classes that lost their override go back to their own setting
	for class in pairs(CHUD_BODY.Saved) do
		if not new[class] then
			local stored = weapons.GetStored(class)
			if stored then CHUD_BODY.SetSetting(class, table.Copy(ownSetting(stored))) end
		end
	end
	CHUD_BODY.Saved = new
	CHUD_BODY.ApplyAll()
end)
hook.Add("InitPostEntity", "ChudBodyPosRequest", function()
	net.Start("chud_body_pos_req") net.SendToServer()
end)

---------------------------------------------------------------------------------------------------------------
-- drawing non-gun weapons on the body
local models = {}
local function getModel(key, mdl)
	local m = models[key]
	if not IsValid(m) or m:GetModel() ~= mdl then
		if IsValid(m) then m:Remove() end
		m = ClientsideModel(mdl, RENDERGROUP_OPAQUE)
		if not IsValid(m) then return end
		m:SetNoDraw(true)
		models[key] = m
	end
	return m
end

local function boneMatrix(ent, bone)
	local bi = ent:LookupBone(bone or "ValveBiped.Bip01_Spine2")
	return bi and ent:GetBoneMatrix(bi)
end

-- s: setting table; draws wep's model on ent (non-guns with their world model, guns the way homigrad_base does)
local function drawOn(key, ent, wep, s)
	local bm = boneMatrix(ent, s.bone)
	if not bm then return end
	local mdl = wep.WorldModel
	if not mdl or mdl == "" then return end
	local m = getModel(key, mdl)
	if not IsValid(m) then return end
	local pos, ang = LocalToWorld(s.pos, s.ang, bm:GetTranslation(), bm:GetAngles())
	local scale = s.scale or 1
	if isGun(wep) then
		pos, ang = LocalToWorld(wep.WorldPos or vector_origin, wep.WorldAng or angle_zero, pos, ang)
		scale = wep.modelscale or 1
	end
	m:SetModelScale(scale)
	m:SetRenderOrigin(pos)
	m:SetRenderAngles(ang)
	m:SetupBones()
	m:DrawModel()
end

local function drawPlayer(ply, lply)
	if not ply:Alive() or ply.NotSeen or ply.shouldTransmit == false then return end
	if ply == lply and not ply:ShouldDrawLocalPlayer() and not IsValid(ply.FakeRagdoll) then return end
	local active = ply:GetActiveWeapon()
	local ent = IsValid(ply.FakeRagdoll) and ply.FakeRagdoll or ply
	for i, w in ipairs(ply:GetWeapons()) do
		if w ~= active and w.DrawOnBack and not isGun(w) then
			drawOn(ply:EntIndex() .. ":" .. i, ent, w, {bone = w.BackBone, pos = w.BackPos or vector_origin,
				ang = w.BackAng or angle_zero, scale = w.BackScale})
		end
	end
end

-- editor preview: a copy of your character in front of you, back turned, wearing the weapon being edited
local dummy
local function drawPreview(lply)
	local pv = CHUD_BODY.Preview
	if not pv or not IsValid(pv.wep) then
		if IsValid(dummy) then dummy:Remove() dummy = nil end
		return
	end
	if not IsValid(dummy) or dummy:GetModel() ~= lply:GetModel() then
		if IsValid(dummy) then dummy:Remove() end
		dummy = ClientsideModel(lply:GetModel(), RENDERGROUP_OPAQUE)
		if not IsValid(dummy) then return end
		dummy:SetNoDraw(true)
		local seq = dummy:LookupSequence("idle_all_01")
		if seq and seq >= 0 then dummy:ResetSequence(seq) end
	end
	local ang = lply:EyeAngles()
	ang.p, ang.r = 0, 0
	local fwd = ang:Forward()
	if pv.turn then ang.y = ang.y + 180 end
	dummy:SetSkin(lply:GetSkin())
	for i = 0, lply:GetNumBodyGroups() - 1 do dummy:SetBodygroup(i, lply:GetBodygroup(i)) end
	dummy:SetPos(lply:GetPos() + fwd * 70)
	dummy:SetAngles(ang)
	dummy:SetupBones()
	dummy:DrawModel()
	if pv.setting.show then drawOn("preview", dummy, pv.wep, pv.setting) end
end

hook.Add("PostDrawOpaqueRenderables", "ChudBodyPos", function(depth, sky)
	if depth or sky then return end
	local lply = LocalPlayer()
	if not IsValid(lply) then return end
	for _, ply in player.Iterator() do drawPlayer(ply, lply) end
	drawPreview(lply)
	-- forget models of players that left
	if (CHUD_BODY._nextClean or 0) < CurTime() then
		CHUD_BODY._nextClean = CurTime() + 10
		for key, m in pairs(models) do
			local idx = tonumber(string.match(tostring(key), "^(%d+):"))
			if idx and not IsValid(Entity(idx)) then if IsValid(m) then m:Remove() end models[key] = nil end
		end
	end
end)

---------------------------------------------------------------------------------------------------------------
-- the editor
local frame
local function openEditor()
	local lply = LocalPlayer()
	local weps = lply:GetWeapons()
	if #weps == 0 then chat.AddText(Color(200, 60, 60), "[body_pos] ", color_white, "You have no weapons.") return end
	if IsValid(frame) then frame:Remove() end

	frame = vgui.Create("DFrame")
	frame:SetTitle("body_pos - where weapons sit on your body")
	frame:SetSize(420, 470)
	frame:SetPos(ScrW() - 440, ScrH() / 2 - 235)
	frame:MakePopup()
	frame:SetKeyboardInputEnabled(false)
	frame.OnRemove = function() CHUD_BODY.Preview = nil end

	local wepBox = vgui.Create("DComboBox", frame)
	wepBox:Dock(TOP) wepBox:DockMargin(4, 2, 4, 4)

	local showBox = vgui.Create("DCheckBoxLabel", frame)
	showBox:Dock(TOP) showBox:DockMargin(6, 2, 4, 4)
	showBox:SetText("Show on body when put away")
	showBox:SetTextColor(color_white)

	local boneBox = vgui.Create("DComboBox", frame)
	boneBox:Dock(TOP) boneBox:DockMargin(4, 2, 4, 4)
	for _, b in ipairs(CHUD_BODY.Bones) do boneBox:AddChoice(b[1], b[2]) end

	local turnBox = vgui.Create("DCheckBoxLabel", frame)
	turnBox:Dock(TOP) turnBox:DockMargin(6, 2, 4, 4)
	turnBox:SetText("Preview: turn the copy around (see the front)")
	turnBox:SetTextColor(color_white)

	local class, wep, s
	local sliders = {}
	local loading = false
	local function push()
		if loading or not class then return end
		CHUD_BODY.SetSetting(class, s)
		CHUD_BODY.Preview = {wep = wep, setting = s, turn = turnBox:GetChecked()}
	end
	local function add(label, min, max, get, set)
		local sl = vgui.Create("DNumSlider", frame)
		sl:Dock(TOP) sl:DockMargin(6, 0, 4, 0)
		sl:SetText(label) sl:SetMinMax(min, max) sl:SetDecimals(2)
		sl.OnValueChanged = function(_, v) if s and not loading then set(v) push() end end
		sl.Refresh = function() if s then sl:SetValue(get()) end end
		sliders[#sliders + 1] = sl
		return sl
	end
	add("Forward / up the bone (x)", -40, 40, function() return s.pos.x end, function(v) s.pos.x = v end)
	add("Side (y)", -40, 40, function() return s.pos.y end, function(v) s.pos.y = v end)
	add("Out (z, + = back on the spine)", -40, 40, function() return s.pos.z end, function(v) s.pos.z = v end)
	add("Pitch", -180, 180, function() return s.ang.p end, function(v) s.ang.p = v end)
	add("Yaw", -180, 180, function() return s.ang.y end, function(v) s.ang.y = v end)
	add("Roll", -180, 180, function() return s.ang.r end, function(v) s.ang.r = v end)
	local sizeSlider = add("Size", 0.3, 2, function() return s.scale end, function(v) s.scale = v end)

	local function load(w)
		wep, class = w, w:GetClass()
		s = CHUD_BODY.GetSetting(class)
		if not s then return end
		loading = true
		showBox:SetChecked(s.show)
		local found
		for i, b in ipairs(CHUD_BODY.Bones) do if b[2] == s.bone then boneBox:ChooseOptionID(i) found = true end end
		if not found then boneBox:SetValue(s.bone) end
		for _, sl in ipairs(sliders) do sl:Refresh() end
		sizeSlider:SetEnabled(not isGun(w))
		loading = false
		push()
	end

	for _, w in ipairs(weps) do
		wepBox:AddChoice((language.GetPhrase(w.PrintName or w:GetClass())) .. "  (" .. w:GetClass() .. ")", w)
	end
	wepBox.OnSelect = function(_, _, _, w) if IsValid(w) then load(w) end end
	showBox.OnChange = function(_, v) if s and not loading then s.show = v push() end end
	boneBox.OnSelect = function(_, _, _, bone) if s and not loading then s.bone = bone push() end end
	turnBox.OnChange = function() push() end

	local row = vgui.Create("DPanel", frame)
	row:Dock(BOTTOM) row:SetTall(28) row:DockMargin(4, 6, 4, 2)
	row.Paint = nil

	local superadmin = lply:IsSuperAdmin()
	local save = vgui.Create("DButton", row)
	save:Dock(LEFT) save:SetWide(140) save:SetText("Save for everyone")
	save:SetEnabled(superadmin)
	if not superadmin then save:SetTooltip("Superadmins only. Your changes are a preview just for you.") end
	save.DoClick = function()
		if not s then return end
		net.Start("chud_body_pos_set")
		net.WriteString(class)
		net.WriteBool(false)
		net.WriteBool(s.show)
		net.WriteString(s.bone)
		for _, v in ipairs({s.pos.x, s.pos.y, s.pos.z, s.ang.p, s.ang.y, s.ang.r, s.scale or 1}) do net.WriteFloat(v) end
		net.SendToServer()
	end

	local reset = vgui.Create("DButton", row)
	reset:Dock(LEFT) reset:DockMargin(6, 0, 0, 0) reset:SetWide(110) reset:SetText("Reset")
	reset:SetTooltip("Back to the weapon's own setting (for everyone too, if you're a superadmin).")
	reset.DoClick = function()
		if not class then return end
		local stored = weapons.GetStored(class)
		if not stored then return end
		CHUD_BODY.SetSetting(class, table.Copy(ownSetting(stored)))
		if superadmin then
			net.Start("chud_body_pos_set") net.WriteString(class) net.WriteBool(true) net.SendToServer()
		end
		CHUD_BODY.Saved[class] = nil
		load(wep)
	end

	local copy = vgui.Create("DButton", row)
	copy:Dock(FILL) copy:DockMargin(6, 0, 0, 0) copy:SetText("Copy Lua")
	copy.DoClick = function()
		if not s then return end
		local lines
		if isGun(wep) then
			lines = string.format("SWEP.holsteredBone = %q\nSWEP.holsteredPos = Vector(%.2f, %.2f, %.2f)\nSWEP.holsteredAng = Angle(%.2f, %.2f, %.2f)\nSWEP.shouldntDrawHolstered = %s",
				s.bone, s.pos.x, s.pos.y, s.pos.z, s.ang.p, s.ang.y, s.ang.r, tostring(not s.show))
		else
			lines = string.format("SWEP.DrawOnBack = %s\nSWEP.BackBone = %q\nSWEP.BackPos = Vector(%.2f, %.2f, %.2f)\nSWEP.BackAng = Angle(%.2f, %.2f, %.2f)\nSWEP.BackScale = %.3f",
				tostring(s.show), s.bone, s.pos.x, s.pos.y, s.pos.z, s.ang.p, s.ang.y, s.ang.r, s.scale or 1)
		end
		SetClipboardText("-- " .. class .. "\n" .. lines)
		chat.AddText(Color(200, 60, 60), "[body_pos] ", color_white, "Copied.")
	end

	-- start on the weapon you're holding
	local active = lply:GetActiveWeapon()
	for i, w in ipairs(weps) do
		if w == active or (not IsValid(active) and i == 1) then wepBox:ChooseOptionID(i) end
	end
	if not wep then wepBox:ChooseOptionID(1) end
end

concommand.Add("body_pos", openEditor)
concommand.Add("chud_body_pos", openEditor)
