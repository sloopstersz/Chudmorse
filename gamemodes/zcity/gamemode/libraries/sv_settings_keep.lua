--;; ===================================
--;; Settings changed with ULX commands stay changed (server)
--;; The engine only writes its own list when the server shuts down properly, some settings were not on it at all, and
--;; server.cfg runs again on every map. So they are kept in data/chud_settings.json the moment they change, and put back
--;; after every map change and restart.
--;; Delete a line in that file (or the file) to go back to what the server has by itself.
--;; ===================================
zb = zb or {}
zb.KeptSettings = zb.KeptSettings or {}
local FILE = "chud_settings.json"
local LISTEN_AFTER = 20 -- seconds. Before that it is server.cfg and the other add-ons talking, not an admin

local watched = {}
local kept = util.JSONToTable(file.Read(FILE, "DATA") or "") or {}
zb.KeptSettings = kept

local listening = false

function zb.KeepSetting(name)
    local cvar = GetConVar(name)
    if not cvar then return end
    local value = cvar:GetString()
    if kept[name] == value then return end
    kept[name] = value
    file.Write(FILE, util.TableToJSON(kept, true))
end

-- Also notices changes made in the server console or in XGUI.
function zb.WatchSetting(name)
    if watched[name] or not GetConVar(name) then return end
    watched[name] = true
    cvars.AddChangeCallback(name, function()
        if listening then timer.Simple(0, function() zb.KeepSetting(name) end) end
    end, "zb_KeepSetting")
end

local function Restore()
    for name, value in pairs(kept) do
        local cvar = isstring(name) and GetConVar(name)
        value = tostring(value)
        if cvar and cvar:GetString() ~= value then
            local ok = pcall(cvar.SetString, cvar, value)
            if not ok then RunConsoleCommand(name, value) end
        end
    end
end

local function Start()
    Restore()
    timer.Simple(1, Restore)
    timer.Simple(6, Restore)
    timer.Simple(LISTEN_AFTER, function()
        Restore()
        -- ULX's own settings ("ulx votemapMinvotes" and so on) go back to its config file on every map as well.
        for command in pairs(ulx and ulx.cvars or {}) do zb.WatchSetting("ulx_" .. string.gsub(tostring(command), " ", "_")) end
        listening = true
    end)
end

hook.Add("InitPostEntity", "zb_KeepSettings", Start)
