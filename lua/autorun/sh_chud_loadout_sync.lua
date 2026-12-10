-- Loadouts chosen in the main menu reach the server through here.
-- They used to travel only as userinfo convars (ply:GetInfo), which the engine cuts off at about 255 characters:
-- a bigger traitor or hero loadout arrived as broken JSON and the player spawned with the default kit instead.
-- Now the client sends the full text over the network (compressed) and the server keeps it for the session.
-- ply:GetInfo stays as the fallback. Used by modes/homicide, modes/zchaos and sh_chud_rebel_loadout.lua (CO-OP).
if SERVER then AddCSLuaFile() end
hg = hg or {}
hg.LoadoutSync = hg.LoadoutSync or {}
local L = hg.LoadoutSync

L.Names = {
    hmcd_traitor_loadout = true,
    hmcd_hero_loadout = true,
    zb_rebel_loadout = true,
    zb_rebel_loadout2 = true,
}
local MAX = 8192

if SERVER then
    util.AddNetworkString("ChudLoadoutSync")

    net.Receive("ChudLoadoutSync", function(len, ply)
        if len > (MAX + 64) * 8 then return end
        local name = net.ReadString()
        if not L.Names[name] then return end
        local size = net.ReadUInt(16)
        if size > MAX then return end
        local text = size > 0 and util.Decompress(net.ReadData(size)) or ""
        if not isstring(text) or #text > MAX then return end
        ply.ChudLoadouts = ply.ChudLoadouts or {}
        ply.ChudLoadouts[name] = text
    end)

    -- The loadout text: what the client sent, or the convar if nothing came (old client, bot).
    function L.Get(ply, name)
        if not IsValid(ply) or not ply:IsPlayer() then return "" end
        local sent = ply.ChudLoadouts and ply.ChudLoadouts[name]
        if sent ~= nil then return sent end
        return ply:GetInfo(name) or ""
    end
    return
end

L.Pending = L.Pending or {}
local ready = IsValid(LocalPlayer()) -- true after a lua refresh

local function Push(name, text)
    local data = text ~= "" and util.Compress(text) or ""
    if #data > MAX then return end
    net.Start("ChudLoadoutSync")
    net.WriteString(name)
    net.WriteUInt(#data, 16)
    if #data > 0 then net.WriteData(data, #data) end
    net.SendToServer()
end

function L.Send(name, text)
    if not L.Names[name] then return end
    text = isstring(text) and text or ""
    if ready then Push(name, text) else L.Pending[name] = text end
end

local function Flush()
    ready = true
    for name in pairs(L.Names) do
        local text = L.Pending[name]
        if text == nil then
            local cv = GetConVar(name)
            text = cv and cv:GetString() or nil
        end
        if text then Push(name, text) end
    end
    L.Pending = {}
end

hook.Add("InitPostEntity", "ChudLoadoutSync", function() timer.Simple(1, Flush) end)
if ready then timer.Simple(1, Flush) end
