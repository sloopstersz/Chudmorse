-- Chudmorse: VIP-only player models (Appearance editor > VIP button)
--
-- HOW TO USE
--   Custom playermodels go in VIP_CUSTOM_MODELS (they're registered and made VIP-only).
--   To make an existing appearance model VIP-only, put its name in VIP_MODELS below. Use the names exactly as they show in the Model menu,
--   e.g. "Male JohnWick", "Female Zoey". Those models then:
--     - disappear from the normal Model list for everyone,
--     - show up under the VIP button (bottom of the editor, under the presets) for VIP and above,
--     - are refused by the server for anyone below VIP (they get a normal model instead),
--     - are never handed out as a random appearance.
--
--   "VIP and above" = anyone in a group listed in VIP_GROUPS, anyone whose ULX group inherits
--   from one of them, and every admin / superadmin (owner, co-owner, ...).
--
-- Shared file: the server enforces it, the client only uses it to build the menu.

hg = hg or {}
hg.Appearance = hg.Appearance or {}

-------------------------------------------------------------------------------
-- CONFIG
-------------------------------------------------------------------------------
local VIP_MODELS = {
	-- "Male JohnWick",
	-- "Male Travis",
	-- "Female Zoey",
}

-- Custom playermodels that are VIP-only. { "Name in the menu", "model path", female? }
-- They're added as appearance models (saved with your look, re-applied every spawn/round)
-- and automatically put on the VIP list.
-- Nothing else to set up: they always show in the VIP list. The server finds which Workshop addon
-- each one comes from (in its collection) and sends it to players, and anyone still missing it
-- gets it downloaded in the background. If the SERVER itself doesn't have a model, wearing it
-- gives you a normal model for that round instead (a missing model breaks ragdolls/hitboxes).
-- These aren't Z-City bodies: clothes, facemaps and clothing styles don't change them.
local VIP_CUSTOM_MODELS = {
	{ "Rizzler (Costco)",       "models/dannio/pm/rizzler_costco.mdl" },
	{ "Big Justice (Costco)",   "models/dannio/pm/bigjustice_costco.mdl" },
	{ "AJ (Costco)",            "models/dannio/pm/aj_costco.mdl" },
	{ "Big Boss",               "models/player/big_boss.mdl" },
	{ "Old Snake",              "models/player/old_snake.mdl" },
	{ "Snake (MGS2)",           "models/ats/mgs2snake/mgs2snake.mdl" },
	{ "Chimp",                  "models/player/chimpanzee/chimp.mdl" },
	{ "Clown",                  "models/electric/clown/clown_pm.mdl" },
	{ "Dr. House",              "models/bunny/doctor_house/doctor_house.mdl" },
	{ "Freddy",                 "models/i6nis/freddy_player.mdl" },
	{ "Bonnie",                 "models/i6nis/bonnie_player.mdl" },
	{ "Chica",                  "models/i6nis/chica_player.mdl", true },
	{ "Foxy",                   "models/i6nis/foxy_player.mdl" },
	{ "Jesse",                  "models/player/jessev2.mdl" },
	{ "Walter",                 "models/player/walterv2.mdl" },
	{ "Gus Fring",              "models/gustavo_fring/gustavo_los_pollos.mdl" },
	{ "Master Chief",           "models/player/h3_masterchief_player.mdl" },
	{ "Tony Soprano",           "models/player/efeber/tonysop.mdl" },
	{ "Tung Tung Tung Sahur",   "models/gacommissions/tungtungtungsahur.mdl" },
	{ "Wheelchair Man",         "models/player/group02/wheelchair_man.mdl" },
	{ "Felix Kranken",          "models/player/ntwffelixkranken.mdl" },
	{ "Rosemary",               "models/player/ntwfrosemary.mdl", true },
	{ "Rick",                   "models/player/rickality/rick2.mdl" },
	{ "Morty",                  "models/player/rickality/morty.mdl" },
	{ "Kiryu",                  "models/kiryu/kiryu_kazuma.mdl" },
	{ "Tank (L4D)",             "models/player/pizzaroll/l4dtank.mdl" },
	{ "MatPat",                 "models/humans/panman/matpat_09.mdl" },
	{ "Skeleton",               "models/player/skeleton.mdl" },
}

-- PERSONAL models: only the listed Steam64 IDs can use them (not other VIPs, not admins).
-- They show under the VIP button for those players only, and the server refuses them for anyone else.
--   Custom model:   { "Name in the menu", "model path", female?, { "7656119...", "7656119..." } }
--   Existing model: { "Male JohnWick", nil, nil, { "7656119..." } }   (use its Model-menu name)
-- Find a Steam64 ID with ulx/status in console or steamid.io.
local PERSONAL_MODELS = {
	-- { "My Custom Guy", "models/player/my_guy.mdl", false, { "76561198000000000" } },
}

-- ULX group names that count as VIP (lowercase). Groups inheriting from these count too.
local VIP_GROUPS = { "vip" } -- add more, e.g. { "vip", "donator" }

-- Staff ranks that always count as VIP+, plus anything inheriting from them (ULX).
-- Custom ranks like owner / co-owner usually inherit superadmin, but list them too in case they don't.
local STAFF_GROUPS = { "superadmin", "admin", "owner", "co-owner", "coowner", "co_owner" }
-------------------------------------------------------------------------------

hg.Appearance.VIPModels = {}
for _, name in ipairs(VIP_MODELS) do
	hg.Appearance.VIPModels[name] = true
end

-- personal models: name -> set of allowed Steam64 IDs
hg.Appearance.ModelOwners = {}
for _, entry in ipairs(PERSONAL_MODELS) do
	local owners = {}
	for _, id in ipairs(entry[4] or {}) do owners[string.Trim(tostring(id))] = true end
	hg.Appearance.ModelOwners[entry[1]] = owners
	hg.Appearance.VIPModels[entry[1]] = true -- keeps it out of the normal list and random looks
	if entry[2] then
		VIP_CUSTOM_MODELS[#VIP_CUSTOM_MODELS + 1] = { entry[1], entry[2], entry[3] }
	end
end
for _, entry in ipairs(VIP_CUSTOM_MODELS) do
	hg.Appearance.VIPModels[entry[1]] = true
end

-- register the custom models as appearance models (same table the validator and sv_init use)
local function AddCustomVIPModels()
	local models = hg.Appearance.PlayerModels
	if not istable(models) then return end
	models[1] = models[1] or {}
	models[2] = models[2] or {}

	for _, entry in ipairs(VIP_CUSTOM_MODELS) do
		local name, mdl, bFemale = entry[1], string.lower(entry[2]), entry[3] == true
		models[bFemale and 2 or 1][name] = {
			mdl = mdl,
			submatSlots = {}, -- no Z-City clothing slots
			sex = bFemale,
			vipCustom = true -- kept out of FuckYouModels (no Z-City bandage hands etc.)
		}
		if hg.Appearance.FuckYouModels then
			if hg.Appearance.FuckYouModels[1] then hg.Appearance.FuckYouModels[1][mdl] = nil end
			if hg.Appearance.FuckYouModels[2] then hg.Appearance.FuckYouModels[2][mdl] = nil end
		end
	end
end

AddCustomVIPModels()
hook.Add("Initialize", "Chud_VIPModels_AddCustom", AddCustomVIPModels)
hg.Appearance.VIPGroups = VIP_GROUPS
hg.Appearance.VIPCustomModels = VIP_CUSTOM_MODELS

-------------------------------------------------------------------------------
-- Which custom models actually exist on the server
--   hg.Appearance.VIPAvailable[name] = workshop id (string) or "" (installed, not from the Workshop)
--   Server: worked out from its own mounted content. Client: sent by the server.
--   Used to auto-send the Workshop content; the menu lists every model regardless.
-------------------------------------------------------------------------------
hg.Appearance.VIPAvailable = hg.Appearance.VIPAvailable or {}
hg.Appearance.VIPWorkshopState = hg.Appearance.VIPWorkshopState or {} -- wsid -> "downloading" | "mounted" | "failed"

function hg.Appearance.IsCustomVIPAvailable(name)
	return hg.Appearance.VIPAvailable[name] != nil
end

if SERVER then
	util.AddNetworkString("Chud_VIPAvailable")

	-- the Workshop addon (mounted on this server) that contains a file
	local function FindWorkshopAddon(path)
		for _, a in ipairs(engine.GetAddons and engine.GetAddons() or {}) do
			if a.mounted and a.wsid and tostring(a.wsid) != "0" and a.title and file.Exists(path, a.title) then
				return tostring(a.wsid)
			end
		end
	end

	local added = {}
	local function ScanVIPContent()
		local avail = {}
		for _, entry in ipairs(VIP_CUSTOM_MODELS) do
			local mdl = string.lower(entry[2])
			if util.IsValidModel(mdl) or file.Exists(mdl, "GAME") then
				local wsid = FindWorkshopAddon(mdl)
				avail[entry[1]] = wsid or ""
				if wsid and not added[wsid] then
					added[wsid] = true
					resource.AddWorkshop(wsid) -- players download it while joining
				end
			end
		end
		hg.Appearance.VIPAvailable = avail
		return avail
	end
	hg.Appearance.ScanVIPContent = ScanVIPContent
	ScanVIPContent()

	local function SendAvailable(ply)
		net.Start("Chud_VIPAvailable")
		net.WriteUInt(table.Count(hg.Appearance.VIPAvailable), 12)
		for name, wsid in pairs(hg.Appearance.VIPAvailable) do
			net.WriteString(name)
			net.WriteString(wsid)
		end
		if IsValid(ply) then net.Send(ply) else net.Broadcast() end
	end

	hook.Add("InitPostEntity", "Chud_VIPModels_Scan", function()
		ScanVIPContent()
		SendAvailable()
	end)
	-- client asks once it's loaded in (also covers a lua refresh)
	net.Receive("Chud_VIPAvailable", function(_, ply)
		if ply.ChudVIPAskedAt and ply.ChudVIPAskedAt > CurTime() - 5 then return end
		ply.ChudVIPAskedAt = CurTime()
		SendAvailable(ply)
	end)
else
	-- a model the server has but this player doesn't: pull its addon from the Workshop and mount it
	local function MountWorkshop(id)
		local state = hg.Appearance.VIPWorkshopState
		if state[id] then return end
		if not (steamworks and steamworks.DownloadUGC and game.MountGMA) then return end
		state[id] = "downloading"
		steamworks.DownloadUGC(id, function(path)
			local ok, files
			if path then ok, files = game.MountGMA(path) end
			state[id] = ok and "mounted" or "failed"
			if ok then
				for _, f in ipairs(files or {}) do
					if string.EndsWith(string.lower(f), ".mdl") then util.PrecacheModel(f) end
				end
			end
		end)
	end

	net.Receive("Chud_VIPAvailable", function()
		local avail = {}
		for _ = 1, net.ReadUInt(12) do
			local name, wsid = net.ReadString(), net.ReadString()
			avail[name] = wsid
		end
		hg.Appearance.VIPAvailable = avail

		local models = hg.Appearance.PlayerModels or {}
		for name, wsid in pairs(avail) do
			local md = (models[1] or {})[name] or (models[2] or {})[name]
			if wsid != "" and md and not util.IsValidModel(md.mdl) then MountWorkshop(wsid) end
		end
	end)

	hook.Add("InitPostEntity", "Chud_VIPModels_Ask", function()
		timer.Simple(2, function()
			net.Start("Chud_VIPAvailable")
			net.SendToServer()
		end)
	end)
	if IsValid(LocalPlayer()) then -- lua refresh
		timer.Simple(1, function()
			net.Start("Chud_VIPAvailable")
			net.SendToServer()
		end)
	end
end

function hg.Appearance.IsVIPModel(name)
	return isstring(name) and hg.Appearance.VIPModels[name] == true
end

function hg.Appearance.IsVIP(ply)
	if not IsValid(ply) or not ply:IsPlayer() then return false end
	if ply:IsAdmin() or ply:IsSuperAdmin() then return true end

	local group = string.lower(ply:GetUserGroup() or "")
	for _, list in ipairs({VIP_GROUPS, STAFF_GROUPS}) do
		for _, g in ipairs(list) do
			if group == g then return true end
			if ply.CheckGroup and ply:CheckGroup(g) then return true end
		end
	end

	return false
end

local CustomNames = {}
for _, entry in ipairs(VIP_CUSTOM_MODELS) do CustomNames[entry[1]] = true end

function hg.Appearance.CanUseModel(ply, name)
	if not hg.Appearance.IsVIPModel(name) then return true end
	if SERVER and CustomNames[name] and not hg.Appearance.IsCustomVIPAvailable(name) then return false end -- server doesn't have the content
	local owners = hg.Appearance.ModelOwners[name]
	if owners then
		return IsValid(ply) and ply:IsPlayer() and owners[ply:SteamID64() or ""] == true
	end
	return hg.Appearance.IsVIP(ply)
end

-- VIP button shows for VIPs and for anyone who owns a personal model
function hg.Appearance.CanSeeVIPMenu(ply)
	if hg.Appearance.IsVIP(ply) then return true end
	if not IsValid(ply) then return false end
	local id = ply:SteamID64() or ""
	for _, owners in pairs(hg.Appearance.ModelOwners) do
		if owners[id] then return true end
	end
	return false
end

-- a random model of the given sex that isn't VIP-only
function hg.Appearance.GetRandomNonVIPModel(bFemale)
	local models = hg.Appearance.PlayerModels or {}
	local pool = {}
	for name in pairs(models[bFemale and 2 or 1] or {}) do
		if not hg.Appearance.IsVIPModel(name) then pool[#pool + 1] = name end
	end
	if #pool == 0 then
		for sexID = 1, 2 do
			for name in pairs(models[sexID] or {}) do
				if not hg.Appearance.IsVIPModel(name) then pool[#pool + 1] = name end
			end
		end
	end
	return pool[math.random(#pool)] or "Male 07"
end

-- random appearances (bots, players without a saved look, failed loads) never use VIP models
local function PatchRandomAppearance()
	local original = hg.Appearance.GetRandomAppearance
	if not isfunction(original) or hg.Appearance.__ChudVIPRandomPatched then return end
	hg.Appearance.__ChudVIPRandomPatched = true

	hg.Appearance.GetRandomAppearance = function(...)
		local tbl = original(...)
		if istable(tbl) and hg.Appearance.IsVIPModel(tbl.AModel) then
			local models = hg.Appearance.PlayerModels or {}
			local md = (models[1] or {})[tbl.AModel] or (models[2] or {})[tbl.AModel]
			tbl.AModel = hg.Appearance.GetRandomNonVIPModel(md and md.sex)
		end
		return tbl
	end
end

PatchRandomAppearance()
hook.Add("Initialize", "Chud_VIPModels_PatchRandom", PatchRandomAppearance)

if SERVER then
	-- tell the console which VIP models this server doesn't have (they're hidden from the menu)
	local function ReportMissing(target)
		local missing = {}
		for _, entry in ipairs(VIP_CUSTOM_MODELS) do
			if not hg.Appearance.IsCustomVIPAvailable(entry[1]) then missing[#missing + 1] = entry[1] .. "  (" .. entry[2] .. ")" end
		end
		local msg = #missing == 0 and "[VIP models] all " .. #VIP_CUSTOM_MODELS .. " models are installed on the server."
			or "[VIP models] " .. #missing .. " of " .. #VIP_CUSTOM_MODELS .. " models aren't installed on the server (they still show in the menu, but wearing them gives a normal model):\n  " .. table.concat(missing, "\n  ")
		if IsValid(target) then target:PrintMessage(HUD_PRINTCONSOLE, msg) else print(msg) end
	end
	hook.Add("InitPostEntity", "Chud_VIPModels_Report", function() timer.Simple(5, function() ReportMissing() end) end)
	concommand.Add("chud_vip_check", function(ply)
		if IsValid(ply) and not ply:IsAdmin() then return end
		hg.Appearance.ScanVIPContent()
		ReportMissing(ply)
	end)

	-- called from sv_init WearAppearance before anything is applied
	function hg.Appearance.EnforceVIPModel(ply, tbl)
		if not istable(tbl) or hg.Appearance.CanUseModel(ply, tbl.AModel) then return tbl end

		local models = hg.Appearance.PlayerModels or {}
		local md = (models[1] or {})[tbl.AModel] or (models[2] or {})[tbl.AModel]
		local wanted = tbl.AModel
		tbl.AModel = hg.Appearance.GetRandomNonVIPModel(md and md.sex)

		if IsValid(ply) and ply.ChatPrint and not (ply.IsBot and ply:IsBot()) then
			if CustomNames[wanted] and not hg.Appearance.IsCustomVIPAvailable(wanted) and hg.Appearance.IsVIP(ply) then
				ply:ChatPrint(wanted .. " isn't installed on the server yet, you got " .. tbl.AModel .. " instead.")
			else
				local why = hg.Appearance.ModelOwners[wanted] and "a personal model" or "a VIP model"
				ply:ChatPrint(wanted .. " is " .. why .. ", you got " .. tbl.AModel .. " instead.")
			end
		end

		return tbl
	end
end
