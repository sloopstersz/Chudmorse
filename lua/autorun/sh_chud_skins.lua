-- Chudmorse COIN gun skins: item list, and how a skin is drawn on a gun model.
-- A skin lives on the weapon entity (NW string "ChudSkin"), so every player sees
-- it and it stays on the gun when it is dropped, looted from a body or picked up.
if SERVER then AddCSLuaFile() end

ChudSkins = ChudSkins or {}

-- Chud Shop Token + its fakeouts. chance = default "1 in X" per container.
-- Change them in game with the ulx commands (ulx chudchance / ulx chudchance_special); they are saved.
-- alias: the short name the ulx commands take.
ChudSkins.TokenClass = "ent_chud_coin_jackpot"
ChudSkins.TokenDefaultChance = 65000
ChudSkins.CrateFakeouts = {
    chud_fakeout_didi_camel = {name = "Didi Camel", alias = "didicamel", chance = 45000, icon = "chud/didicamel.png"},
    chud_fakeout_pirate_token = {name = "Pirate Shop Token", alias = "piratetoken", chance = 35000, icon = "chud/fort.png", highlight = "gold"},
    chud_fakeout_chuddy = {name = "Chuddy", alias = "chuddy", chance = 25000, icon = "chud/chuddy.png"},
    chud_fakeout_poop = {name = "Poop", alias = "poop", chance = 500, highlight = "brown"},
    chud_fakeout_jerry = {name = "Jerry", alias = "jerry", chance = 100, icon = "chud/jerry.png"},
    chud_fakeout_skelle = {name = "Skelle", alias = "skelle", chance = 300, icon = "chud/skelle.png"},
    chud_fakeout_car = {name = "Car", alias = "car", chance = 400, icon = "chud/car.png"},
}

local P22_BODY = "models/zcity/skins/walther_p22/classic/walther2"
local P22_PARTS = "models/zcity/skins/walther_p22/classic/walther1"

-- Materials the stock model already uses, so a shop preview looks like the real gun.
ChudSkins.Weapons = {
    weapon_p22 = {name = "WALTHER P22", base = {[0] = P22_BODY, [1] = P22_PARTS}},
    weapon_deagle = {name = "DESERT EAGLE", base = {}},
    weapon_m1911 = {name = "COLT M1911", base = {}},
    weapon_hk_usp = {name = "HK USP", base = {}},
    weapon_combatknife = {name = "M7 BAYONET", base = {}},
    weapon_sogknife = {name = "SOG SEAL 2000", base = {}},
    -- model: what the shop preview shows (the held model is a knife rig the cube rides on).
    weapon_tungsten = {name = "TUNGSTEN CUBE", base = {}, model = "models/linnaeus/tungsten_cube.mdl"},
}

-- order: position in the shop list. sub: material slot -> texture swapped into
-- that slot's stock material. tint: $color2 applied to every gun material.
-- credit: who made the skin, shown under the gun name in the shop.
-- accent: the item's colour in the shop (card bar, showcase glow, buy button).
-- weapon: the gun the skin is equipped on (one skin equipped per weapon).
-- weapons: optional extra gun classes the same skin also goes on (e.g. 1911 variants).
-- replace: stock material path -> skin material, swapped wherever the model uses it.
ChudSkins.Items = {
    p22_red_dragon = {
        order = 1, name = "RED DRAGON", accent = Color(225, 45, 40), weapon = "weapon_p22", price = 500, category = "GUN SKINS", credit = "LOGAN",
        sub = {[0] = {from = P22_BODY, texture = "chudmorse/skins/p22_red_dragon"}},
    },
    p22_gold_finish = {
        order = 2, name = "GOLD FINISH", accent = Color(230, 185, 70), weapon = "weapon_p22", price = 1000, category = "GUN SKINS", credit = "LOGAN",
        sub = {[0] = {from = P22_BODY, texture = "chudmorse/skins/p22_gold_finish"}},
    },
    deagle_red_finish = {
        order = 3, name = "RED FINISH", accent = Color(200, 35, 35), weapon = "weapon_deagle", price = 250, category = "GUN SKINS", credit = "LOGAN",
        skin = 0, tint = Vector(1.7, 0.12, 0.12),
    },

    -- Gofitc5's skins
    p22_blackout_dragon = {
        order = 4, name = "BLACKOUT DRAGON", accent = Color(190, 30, 30), weapon = "weapon_p22", price = 750, category = "GUN SKINS", credit = "GOFITC5",
        sub = {[0] = {from = P22_BODY, texture = "chudmorse/skins/p22_red_dragon"},
               [1] = {from = P22_PARTS, texture = "chudmorse/skins/gofit/p22/walther1_black"}},
    },
    m1911_gofit = {
        order = 5, name = "PHOTO GRIP", accent = Color(200, 60, 70), weapon = "weapon_m1911", price = 500, category = "GUN SKINS", credit = "GOFITC5",
        weapons = {"weapon_m1911compact", "weapon_m1911custom", "weapon_m45"},
        replace = {
            ["models/weapons/1911/weapon_m1911_dm"] = "chudmorse/skins/gofit/m1911/weapon_m1911_dm",
            ["models/weapons/1911/weapon_w_m45_dm"] = "chudmorse/skins/gofit/m1911/weapon_w_m45_dm",
        },
    },
    usp_stardust = {
        order = 6, name = "STARDUST", accent = Color(235, 110, 170), weapon = "weapon_hk_usp", price = 500, category = "GUN SKINS", credit = "GOFITC5",
        replace = {
            ["models/weapons/tfa_ins2/usp_match/usp_weapon"] = "chudmorse/skins/gofit/usp/usp_weapon",
            ["models/weapons/tfa_ins2/usp_match/usp_match"] = "chudmorse/skins/gofit/usp/usp_match",
            ["models/weapons/tfa_ins2/usp_match/usp_suppressor"] = "chudmorse/skins/gofit/usp/usp_suppressor",
        },
    },
    m7_cyan_edge = {
        order = 7, name = "CYAN EDGE", accent = Color(40, 210, 230), weapon = "weapon_combatknife", price = 400, category = "MELEE SKINS", credit = "GOFITC5",
        replace = {["zaihny/cs2/weapons/m7bay/m7_bay"] = "chudmorse/skins/gofit/m7/m7_bay"},
    },

    -- Held and dropped SOG models use different textures, so both are replaced.
    -- (The held model is shared with the Buck knife, but only SOG knives can carry this skin.)
    sog_didi_camel = {
        order = 8, name = "DIDI CAMEL KNIFE", accent = Color(215, 215, 205), weapon = "weapon_sogknife", price = 5000, category = "MELEE SKINS",
        replace = {
            ["models/weapons/v_models/sw0rd/sw0rd"] = "chudmorse/skins/didi/sog_held_didi",
            ["models/weapons/sogknife/sog"] = "chudmorse/skins/didi/sog_dropped_didi",
        },
    },
    -- Held, dropped and thrown cubes all use the same model and material.
    tungsten_didi_camel = {
        order = 9, name = "DIDI CAMEL CUBE", accent = Color(215, 215, 205), weapon = "weapon_tungsten", price = 5000, category = "MELEE SKINS",
        replace = {["models/linnaeus/tungsten/tungstencube"] = "chudmorse/skins/didi/tungsten_didi"},
    },
}
-- class -> equip slot (the item's main weapon), for every class a skin can go on.
ChudSkins.ClassSlot = {}
for id, item in pairs(ChudSkins.Items) do
    item.id = id
    ChudSkins.ClassSlot[item.weapon] = item.weapon
    for _, class in ipairs(item.weapons or {}) do ChudSkins.ClassSlot[class] = item.weapon end
end

function ChudSkins.Covers(item, class)
    if not item then return false end
    if item.weapon == class then return true end
    for _, other in ipairs(item.weapons or {}) do if other == class then return true end end
    return false
end

function ChudSkins.Get(id)
    return isstring(id) and ChudSkins.Items[id] or nil
end

function ChudSkins.ItemsInCategory(category)
    local list = {}
    for _, item in pairs(ChudSkins.Items) do
        if item.category == category then list[#list + 1] = item end
    end
    table.SortByMember(list, "order", true)
    return list
end

function ChudSkins.WeaponName(class)
    local info = ChudSkins.Weapons[class]
    if info then return info.name end
    local stored = weapons.GetStored(class)
    return stored and string.upper(stored.PrintName or class) or class
end

if SERVER then return end

-- Player-owned items arrive from the server: {owned = {id = true}, equipped = {class = id}}.
ChudSkins.Mine = ChudSkins.Mine or {owned = {}, equipped = {}}

function ChudSkins.Owns(id) return ChudSkins.Mine.owned[id] == true end
function ChudSkins.IsEquipped(id)
    local item = ChudSkins.Get(id)
    return item ~= nil and ChudSkins.Mine.equipped[item.weapon] == id
end

net.Receive("ChudSkins.Sync", function()
    local mine = {owned = {}, equipped = {}}
    for _ = 1, net.ReadUInt(8) do mine.owned[net.ReadString()] = true end
    for _ = 1, net.ReadUInt(8) do
        local class = net.ReadString()
        mine.equipped[class] = net.ReadString()
    end
    ChudSkins.Mine = mine
    local message = net.ReadString()
    if message ~= "" then chat.AddText(Color(220, 220, 220), "[SHOP] ", color_white, message) end
    hook.Run("ChudSkinsUpdated", mine)
end)

local jackpotNotice
local jackpotFontCache = {}
local jackpotGlowMaterial = Material("sprites/light_glow02_add")
local jackpotTimer
local jackpotHuntTimers = {}
local jackpotTimerFontsCreated = false
net.Receive("ChudSkins.JackpotNotice", function()
    local name = net.ReadString()
    local steamID = net.ReadString()
    jackpotNotice = {name = name, steamID = steamID, startTime = CurTime()}
    surface.PlaySound("rem_chudtoken.mp3")
end)

local function createJackpotTimerFont()
    if jackpotTimerFontsCreated then return end

    local scale = math.Clamp(ScrH() / 1080, 0.55, 1.2)
    surface.CreateFont("ChudSkinsJackpotTimer", {font = "Verily Serif Mono", size = math.floor(30 * scale), weight = 900})
    jackpotTimerFontsCreated = true
end

local function getJackpotFont(name, size, weight)
    if jackpotFontCache[name] then return end
    surface.CreateFont(name, {font = "Verily Serif Mono", size = size, weight = weight})
    jackpotFontCache[name] = true
end

net.Receive("ChudSkins.JackpotHuntTimer", function()
    local running = net.ReadBool()
    local steamID = net.ReadString()
    if not running then
        jackpotHuntTimers[steamID] = nil
        return
    end

    jackpotHuntTimers[steamID] = {
        name = net.ReadString(),
        endTime = CurTime() + math.max(net.ReadFloat(), 0)
    }
    createJackpotTimerFont()
end)

net.Receive("ChudSkins.JackpotTimer", function()
    if not net.ReadBool() then
        jackpotTimer = nil
        return
    end

    local duration = math.max(net.ReadFloat(), 0)
    jackpotTimer = {endTime = CurTime() + duration}
    createJackpotTimerFont()
end)

hook.Add("PreDrawHalos", "ChudSkins.JackpotOutline", function()
    local targets, seen = {}, {}
    for steamID, huntTimer in pairs(jackpotHuntTimers) do
        if huntTimer.endTime <= CurTime() then
            jackpotHuntTimers[steamID] = nil
            continue
        end

        for _, ply in ipairs(player.GetAll()) do
            if not IsValid(ply) or not ply:Alive() or ply:SteamID64() ~= steamID then continue end

            local character = ply:GetNWEntity("FakeRagdoll")
            if not IsValid(character) and IsValid(ply.FakeRagdoll) then character = ply.FakeRagdoll end
            if not IsValid(character) then character = ply end
            if character:GetNoDraw() and character ~= ply and not ply:GetNoDraw() then character = ply end
            if character:GetNoDraw() or seen[character] then break end

            seen[character] = true
            targets[#targets + 1] = character
            break
        end
    end

    if #targets > 0 then
        halo.Add(targets, Color(255, 215, 65), 3, 3, 2, true, false)
    end
end)

hook.Add("HUDPaint", "ChudSkins.JackpotTimer", function()
    local width, height = ScrW(), ScrH()
    local scale = math.Clamp(height / 1080, 0.55, 1.2)
    if jackpotTimer then
        local remaining = math.max(jackpotTimer.endTime - CurTime(), 0)
        if remaining <= 0 then
            jackpotTimer = nil
        else
            draw.SimpleText("survive: " .. math.ceil(remaining) .. " seconds", "ChudSkinsJackpotTimer",
                width * 0.5, height - 24 * scale, Color(255, 210, 115), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
    end

    local localPlayer = LocalPlayer()
    local localSteamID = IsValid(localPlayer) and localPlayer:SteamID64() or nil
    local line = jackpotTimer and 1 or 0
    for steamID, huntTimer in pairs(jackpotHuntTimers) do
        if steamID == localSteamID then continue end

        local remaining = math.max(huntTimer.endTime - CurTime(), 0)
        if remaining <= 0 then
            jackpotHuntTimers[steamID] = nil
        else
            line = line + 1
            draw.SimpleText("kill " .. huntTimer.name .. ": " .. math.ceil(remaining) .. " seconds",
                "ChudSkinsJackpotTimer", width * 0.5, height - (24 + (line - 1) * 32) * scale,
                Color(255, 210, 115), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
    end
end)

hook.Add("HUDPaint", "ChudSkins.JackpotNotice", function()
    if not jackpotNotice then return end

    local elapsed = CurTime() - jackpotNotice.startTime
    local duration = 5
    if elapsed >= duration then
        jackpotNotice = nil
        return
    end

    local alpha
    if elapsed < 0.4 then
        alpha = elapsed / 0.4 * 255
    elseif elapsed > duration - 0.5 then
        alpha = (duration - elapsed) / 0.5 * 255
    else
        alpha = 255
    end

    alpha = math.Clamp(alpha, 0, 255)

    local ox, oy = 0, 0
    if elapsed < 0.6 then
        local intensity = Lerp(elapsed / 0.6, 14, 0)
        ox = math.random(-intensity, intensity)
        oy = math.random(-intensity, intensity)
    end

    local sw, sh = ScrW(), ScrH()
    local scale = math.min(sw / 1920, sh / 1080)
    local bigSize = math.Clamp(math.floor(60 * scale), 28, 96)
    local smallSize = math.Clamp(math.floor(34 * scale), 18, 58)
    local bigFont = "ChudTokenNoticeBig_" .. bigSize
    local smallFont = "ChudTokenNoticeSmall_" .. smallSize

    getJackpotFont(bigFont, bigSize, 900)
    getJackpotFont(smallFont, smallSize, 700)

    local blink = (math.sin(elapsed * 4) + 1) / 2
    local goldR = math.floor(Lerp(blink, 220, 255))
    local goldG = math.floor(Lerp(blink, 155, 220))
    local goldB = math.floor(Lerp(blink, 45, 95))
    local fadeAlpha = alpha
    if elapsed > duration - 1.5 then
        fadeAlpha = alpha * ((duration - elapsed) / 1.5)
    end
    fadeAlpha = math.Clamp(fadeAlpha, 0, 255)

    local topY = sh * 0.07
    local line1 = jackpotNotice.name .. " found the Chud Shop Token"
    local localPlayer = LocalPlayer()
    local isTokenHolder = IsValid(localPlayer) and localPlayer:SteamID64() == jackpotNotice.steamID
    local line2 = isTokenHolder and "Survive 30 seconds before Death to Keep every skin"
        or "Find and kill " .. jackpotNotice.name
    local line3 = isTokenHolder and "and you will keep all the skins in the shop."
        or "Before they survive 30 seconds and keep the shop skins."
    local line1Y = topY
    local line2Y = topY + bigSize + sh * 0.012
    local line3Y = topY + bigSize + smallSize + sh * 0.02

    surface.SetFont(bigFont)
    local line1Width = surface.GetTextSize(line1)
    surface.SetFont(smallFont)
    local line2Width = surface.GetTextSize(line2)
    local line3Width = surface.GetTextSize(line3)
    local padding = 18 * scale
    local panelWidth = math.min(sw - 24, math.max(line1Width, line2Width, line3Width) + padding * 2)
    local panelHeight = line3Y - topY + smallSize + padding * 2
    local panelX = (sw - panelWidth) * 0.5 + ox
    local panelY = topY - padding + oy

    surface.SetMaterial(jackpotGlowMaterial)
    render.SetBlend(fadeAlpha / 255)
    surface.SetDrawColor(255, 185, 45, 82)
    local glowWidth = panelWidth * 3
    local glowHeight = panelHeight * 4
    surface.DrawTexturedRect(
        (sw - glowWidth) * 0.5 + ox,
        panelY + panelHeight * 0.5 - glowHeight * 0.5,
        glowWidth,
        glowHeight
    )
    render.SetBlend(1)

    local function drawCentered(text, font, y, r, g, b)
        surface.SetFont(font)
        local textWidth = surface.GetTextSize(text)
        local x = sw / 2 - textWidth / 2
        draw.SimpleText(text, font, x + ox + 2, y + oy + 2, Color(65, 40, 5, fadeAlpha * 0.85), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
        draw.SimpleText(text, font, x + ox, y + oy, Color(r, g, b, fadeAlpha), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
    end

    drawCentered(line1, bigFont, line1Y, goldR, goldG, goldB)
    drawCentered(line2, smallFont, line2Y, goldR, math.max(goldG - 18, 0), goldB)
    drawCentered(line3, smallFont, line3Y, 245, 205, 105)
end)

-- action: "sync", "buy", "equip" or "unequip"
local actions = {sync = 0, buy = 1, equip = 2, unequip = 3}
function ChudSkins.Request(action, id)
    net.Start("ChudSkins.Action")
    net.WriteUInt(actions[action] or 0, 2)
    net.WriteString(id or "")
    net.SendToServer()
end

hook.Add("InitPostEntity", "ChudSkins.Sync", function() ChudSkins.Request("sync") end)

-- Material building. Copying the stock material keeps its normal map and shine;
-- only the texture (or colour) changes. Falls back to the shipped .vmt.
local flagKeys = {
    [0x40] = "$selfillum", [0x80] = "$additive", [0x100] = "$alphatest", [0x800] = "$model",
    [0x2000] = "$nocull", [0x100000] = "$basealphaenvmapmask", [0x200000] = "$translucent",
    [0x400000] = "$normalmapalphaenvmapmask", [0x8000000] = "$halflambert",
}
local skipKeys = {["$flags"] = true, ["$flags2"] = true, ["$flags_defined"] = true, ["$flags_defined2"] = true}
local built = {}

local function ShaderName(mat)
    local shader = string.lower(mat:GetShader() or "")
    if string.find(shader, "vertexlitgeneric", 1, true) then return "VertexLitGeneric" end
    if string.find(shader, "unlitgeneric", 1, true) then return "UnlitGeneric" end
    return mat:GetShader()
end

local function CopyMaterial(name, from, overrides)
    if built[name] ~= nil then return built[name] end
    local source = Material(from)
    if source:IsError() then built[name] = false return false end
    local values = {}
    for key, value in pairs(source:GetKeyValues()) do
        if skipKeys[string.lower(key)] then
        elseif isstring(value) then values[key] = value
        elseif isnumber(value) then values[key] = tostring(value)
        elseif isvector(value) then values[key] = string.format("[%g %g %g]", value.x, value.y, value.z)
        elseif type(value) == "ITexture" and not value:IsError() then values[key] = value:GetName() end
    end
    local flags = source:GetInt("$flags") or 0
    for bit_, key in pairs(flagKeys) do
        if bit.band(flags, bit_) ~= 0 then values[key] = "1" end
    end
    for key, value in pairs(overrides) do values[key] = value end
    local ok = pcall(CreateMaterial, name, ShaderName(source), values)
    built[name] = ok and ("!" .. name) or false
    return built[name]
end

local function IsGunMaterial(path)
    path = string.lower(path)
    return not (string.find(path, "hand", 1, true) or string.find(path, "arm", 1, true)
        or string.find(path, "glove", 1, true) or string.find(path, "sleeve", 1, true))
end

local function Normalize(path)
    return (string.lower(string.gsub(path or "", "\\", "/")))
end

-- Draw skin `id` on a gun model. Pass the weapon when the model belongs to one,
-- so its own look (bodygroups, stock materials) is restored first.
function ChudSkins.ApplyToModel(model, id, wep)
    if not IsValid(model) then return end
    id = id or ""
    local item = ChudSkins.Get(id)
    model:SetSubMaterial()
    if IsValid(wep) then
        if wep.ModelCreated then pcall(wep.ModelCreated, wep, model) end
    else
        local info = item and ChudSkins.Weapons[item.weapon]
        for slot, path in pairs(info and info.base or {}) do model:SetSubMaterial(slot, path) end
    end
    model.ChudSkin = id
    model.ChudSkinSlots = {}
    model.ChudSkinModel = model:GetModel()
    if not item then return end
    if item.skin then model:SetSkin(item.skin) end
    for slot, def in pairs(item.sub or {}) do
        local mat = CopyMaterial("chudskin_" .. id .. "_" .. slot, def.from, {["$basetexture"] = def.texture})
        model:SetSubMaterial(slot, mat or def.texture)
        model.ChudSkinSlots[slot] = mat or def.texture
    end
    if item.replace then
        for i, path in ipairs(model:GetMaterials()) do
            local swap = item.replace[Normalize(path)]
            if not swap then
                -- The model's material may have another name but use the same texture.
                local tex = Material(path):GetTexture("$basetexture")
                if tex and not tex:IsError() then swap = item.replace[Normalize(tex:GetName())] end
            end
            if swap then model:SetSubMaterial(i - 1, swap) model.ChudSkinSlots[i - 1] = swap end
        end
    end
    if item.tint then
        local color = string.format("[%g %g %g]", item.tint.x, item.tint.y, item.tint.z)
        for i, path in ipairs(model:GetMaterials()) do
            if IsGunMaterial(path) then
                local mat = CopyMaterial("chudskin_" .. id .. "_" .. util.CRC(path), path, {["$color2"] = color})
                if mat then model:SetSubMaterial(i - 1, mat) model.ChudSkinSlots[i - 1] = mat end
            end
        end
    end
end

-- Weapon world models are client-side models made on demand, so keep them in
-- step with each gun's networked skin. This also covers guns on the ground,
-- holstered, held by other players and in ragdolls.
-- A skinned slot is fine if it still shows the skin, or a blood-decal copy of it
-- (the blood system names its copies "<material><entindex>228").
local function SlotIntact(current, skin)
    if current == "" then return false end
    local base = string.lower((string.gsub(skin, "^!", "")))
    return string.find(string.lower(current), base, 1, true) ~= nil
end
local function SkinIntact(model)
    for slot, skin in pairs(model.ChudSkinSlots or {}) do
        if not SlotIntact(model:GetSubMaterial(slot), skin) then return false end
    end
    return true
end

-- Melee weapons swap models (held vs dropped), so check each model they draw.
-- Anything that resets or rebuilds a slot (blood decals, water cleaning) gets the skin put back.
local function Sync(model, id, wep)
    if not IsValid(model) then return end
    if (model.ChudSkin or "") ~= id or (id ~= "" and (model.ChudSkinModel ~= model:GetModel() or not SkinIntact(model))) then
        ChudSkins.ApplyToModel(model, id, wep)
    end
end

-- Blood decals copy the slot's material but keep only its base texture. On a skinned
-- model, give the bloody copy the skin's full look (normal map, shine) so blood sits on top.
local function CopyLook(target, source)
    for key, value in pairs(source:GetKeyValues()) do
        local lower = string.lower(key)
        if lower ~= "$basetexture" and lower ~= "$detail" and not string.find(lower, "^%$detail") and not string.find(lower, "^%$flags") then
            if type(value) == "ITexture" then
                if not value:IsError() then target:SetTexture(key, value) end
            elseif isvector(value) then target:SetVector(key, value)
            elseif isnumber(value) then target:SetFloat(key, value)
            end
        end
    end
    target:Recompute()
end
local function WrapBloodDecals()
    if not isfunction(AddDecalToEnt) or ChudSkins.DecalWrapped == AddDecalToEnt then return end
    local original = AddDecalToEnt
    local wrapped = function(ent, id, ...)
        local before = IsValid(ent) and ent:GetSubMaterial(id - 1) or ""
        original(ent, id, ...)
        if not IsValid(ent) or (ent.ChudSkin or "") == "" or not (ent.ChudSkinSlots or {})[id - 1] then return end
        local skin = ent.ChudSkinSlots[id - 1]
        if not SlotIntact(before, skin) then return end
        local after = ent:GetSubMaterial(id - 1)
        if after == "" or after == before then return end
        local bloody, source = Material((string.gsub(after, "^!", ""))), Material((string.gsub(skin, "^!", "")))
        if not bloody:IsError() and not source:IsError() then CopyLook(bloody, source) end
    end
    AddDecalToEnt = wrapped
    ChudSkins.DecalWrapped = wrapped
end
hook.Add("InitPostEntity", "ChudSkins.BloodDecals", WrapBloodDecals)
timer.Simple(0, WrapBloodDecals)

timer.Create("ChudSkins.Apply", 0.2, 0, function()
    for class in pairs(ChudSkins.ClassSlot) do
        for _, wep in ipairs(ents.FindByClass(class)) do
            local id = wep:GetNWString("ChudSkin", "")
            Sync(wep.worldModel, id, wep)
            Sync(wep.worldModel2, id, wep)
        end
    end
    -- Thrown weapons (e.g. the tungsten cube) carry the skin while in the air.
    for _, ent in ipairs(ents.FindByClass("ent_throwable")) do
        local id = ent:GetNWString("ChudSkin", "")
        if id ~= "" or (ent.ChudSkin or "") ~= "" then Sync(ent, id) end
    end
end)
