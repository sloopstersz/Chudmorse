local function IncluderFunc(fileName)
    -- Windows duplicate/backup names must never execute or be sent to clients.
    local basename = fileName:match("([^/]+)$") or ""
    if not basename:match("^[%w_%-]+%.lua$") then return end
	if (fileName:find("sv_")) then
		include(fileName)
	elseif (fileName:find("shared.lua") or fileName:find("sh_")) then
		if (SERVER) then
			AddCSLuaFile(fileName)
		end

		include(fileName)
	elseif (fileName:find("cl_")) then
		if (SERVER) then
			AddCSLuaFile(fileName)
		else
			include(fileName)
		end
	end
end

--прошу обратить внимание что файлы внутри папок загружаются первыми
local function LoadFromDir(directory)
	local files, folders = file.Find(directory .. "/*", "LUA")

	for _, v in ipairs(folders) do
		LoadFromDir(directory .. "/" .. v)
	end

	for _, v in ipairs(files) do
		IncluderFunc(directory .. "/" .. v)
	end
end

LoadFromDir("zcity/gamemode/libraries")

zb.modesHooks = {}
zb.modes = zb.modes or {}

local function addModeHook( MODE, hookName, func )
	zb.modesHooks[MODE.name] = zb.modesHooks[MODE.name] or {}
	zb.modesHooks[MODE.name][hookName] = func

	hook.Add( hookName, "zb_modehook_" .. hookName, function( ... )
		local Current = zb.CROUND_MAIN or zb.CROUND or "tdm"

		local modeHooks = zb.modesHooks[Current]
		if modeHooks and modeHooks[hookName] then
			local ModeTable = zb.modes[Current]
			local a, b, c, d, e, f = modeHooks[hookName]( ModeTable, ... )

			if a ~= nil then
				return a, b, c, d, e, f
			end
		end
	end )
end

-- Chudmorse: modes shelved for a rework. Their folders are skipped even if old copies are
-- still on the server, so they never load, never get picked and never show up in F6 / votes.
-- Remove a name here to bring the mode back.
zb.DisabledModes = {
	framed = true,   -- Framed!
	zzombies = true, -- Z-Zombies
	cstrike = true,     -- Counter-Strike (dropped)
	tdm_cstrike = true, -- its folder, so it doesn't load at all
}

local function InitMode()
	if table.IsEmpty(MODE) then return end
	if zb.DisabledModes[MODE.name] then return end

	local name = MODE.name
	local saved = zb.modes[name] and zb.modes[name].saved or {} -- saved table is used for saving data between hotloads

	if MODE.base then
		table.Inherit(MODE, zb.modes[MODE.base])

		for i, tbl in pairs(MODE) do
			if istable(MODE[i]) and istable(zb.modes[MODE.base][i]) then
				tbl2 = {}

				table.CopyFromTo(MODE[i], tbl2)

				MODE[i] = tbl2
			end
		end

		if MODE.AfterBaseInheritance then
			MODE:AfterBaseInheritance()
		end
	end

	zb.modes[name] = MODE
	zb.modes[name].saved = saved

	if SERVER then
		if MODE.SetupChances then
			MODE:SetupChances()
		else
			zb.ModesChances[name] = zb.ModesChances[name] or MODE.Chance
		end
	end

	for k, v2 in pairs(MODE) do
		if isfunction(v2) then
			addModeHook(MODE, k, v2)
		end
	end
end

local chancesfile = "zbattle/modeschances.json"

if SERVER then
	hook.Add("ShutDown", "savechances", function()
		file.Write(chancesfile, util.TableToJSON(zb.ModesChances or {}, true))
	end)

	concommand.Add("zb_getmodeschances", function(ply, cmd, args)
		local tbl = util.TableToJSON(zb.ModesChances or {}, true)

		if IsValid(ply) then
			if not ply:IsSuperAdmin() then return end
			ply:zChatPrint(tbl)
		else
			print(tbl)
		end
	end)

	concommand.Add("zb_setmodechance", function(ply, cmd, args)
		if not IsValid(ply) or not ply:IsSuperAdmin() then return end
		local mode = args[1]
		local chance = tonumber(args[2])

		if not isstring(mode) or !zb.ModesChances[mode] or !chance or chance ~= chance or math.abs(chance) == math.huge then return end

		zb.ModesChances[mode] = math.Clamp(math.floor(chance), 0, 1000)
	end)

	concommand.Add("zb_savemodeschances", function(ply, cmd, args)
		if not IsValid(ply) or not ply:IsSuperAdmin() then return end
		file.Write(chancesfile, util.TableToJSON(zb.ModesChances or {}, true))
	end)
end

local function LoadModes()
	local directory = "zcity/gamemode/modes"
	local files, folders = file.Find(directory .. "/*", "LUA")

	if SERVER then
		zb.ModesChances = util.JSONToTable(file.Read(chancesfile,  "DATA") or "") or {}
	end

	for _, v in ipairs(files) do
		MODE = {}
		IncluderFunc(directory .. "/" .. v)
		InitMode()
		MODE = nil
	end

	for _, v in ipairs(folders) do
		if zb.DisabledModes[string.lower(v)] then continue end
		MODE = {}
		LoadFromDir(directory .. "/" .. v)
		InitMode()
		MODE = nil
	end

	if SERVER then
		for name in pairs(zb.DisabledModes) do
			zb.modes[name] = nil
			zb.ModesChances[name] = nil
		end
	end

	if SERVER and !file.Exists(chancesfile,  "DATA") then
		file.Write(chancesfile, util.TableToJSON(zb.ModesChances, true))
	end
end

LoadModes()

print("Z-City modes loaded!")
