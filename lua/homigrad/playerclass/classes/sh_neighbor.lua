-- The Neighbor. His bear traps and glue are in lua/autorun/sh_chud_neighbor.lua
-- Works in every mode: context menu, "Set player class", or !playerclass <name> neighbor
local CLASS = player.RegClass("neighbor")

-- "Hello Neighbor [PM/NPC/Ragdoll]" from the Workshop. The server needs it in its collection, players get it while joining.
local MODEL, WORKSHOP = "models/player/neighborplayer.mdl", "904226911"
if SERVER then resource.AddWorkshop(WORKSHOP) end

CLASS.CanUseDefaultPhrase = true
CLASS.CanEmitRNDSound = true
CLASS.CanUseGestures = true

function CLASS.On(self)
    if CLIENT or not self:Alive() then return end
    ApplyAppearance(self, nil, nil, nil, true) -- only takes off hats and so on, see new_appearance/sv_init.lua
    if util.IsValidModel(MODEL) or file.Exists(MODEL, "GAME") then
        self:SetModel(MODEL)
        self:SetSkin(0)
        self:SetSubMaterial()
        self:SetBodyGroups("00000000000")
    else
        self:ChatPrint("The server does not have the Hello Neighbor model. Add Workshop item " .. WORKSHOP .. " to its collection.")
    end
    self:SetNWString("PlayerName", "The Neighbor")
    if zb.GiveRole then zb.GiveRole(self, "The Neighbor", Color(200, 150, 60)) end
    self:SetNW2Float("ChudTrapNext", 0)
    self:Give("weapon_chud_gluebottle")
    self.NeighborRunSpeed = self:GetRunSpeed()
    self:ChatPrint("You are the Neighbor. Place bear traps from the radial menu (one a minute) and throw your glue bottles.")
end

function CLASS.Off(self)
    if CLIENT then return end
    self:StripWeapon("weapon_chud_gluebottle")
    local org = self.organism
    if org then org.berserk, org.berserkActive, org.berserkActive2 = 0, false, false end
    if self.NeighborRunSpeed then self:SetRunSpeed(self.NeighborRunSpeed) end
    self.NeighborRunSpeed = nil
    -- Back to their own look, unless the next class dresses them.
    timer.Simple(0, function()
        if IsValid(self) and self:Alive() and not self:GetPlayerClass() then ApplyAppearance(self, nil, nil, nil, true) end
    end)
end

-- Always on Fury-13. The red screen, the music and the texts are left out for him in cl_berserk.lua and sh_notification.lua
function CLASS.Think(self)
    if CLIENT or not self:Alive() then return end
    local org = self.organism
    if not org or not org.berserk then return end
    if org.berserk < ChudNeighbor.Fury then org.berserk = ChudNeighbor.Fury end
    org.berserkActive, org.berserkActive2 = true, true
end

-- Hurting people is his job: no karma loss.
function CLASS.Guilt(self, victim)
    return victim.PlayerClassName == "neighbor" and 1 or 0
end
