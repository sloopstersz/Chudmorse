local CLASS = player.RegClass("Rebel")

local combines = {
    "npc_combine_s",
    "npc_metropolice",
    "npc_helicopter",
    "npc_combinegunship",
    "npc_combine",
    "npc_stalker",
    "npc_hunter",
    "npc_strider",
    "npc_turret_floor",
	"npc_combine_camera",
    "npc_manhack",
    "npc_cscanner",
    "npc_clawscanner"
}

local rebels = {
    "npc_barney",
    "npc_citizen",
    "npc_dog",
    "npc_eli",
    "npc_kleiner",
    "npc_magnusson",
    "npc_monk",
    "npc_mossman",
    "npc_odessa",
    "npc_rollermine_hacked",
    "npc_turret_floor_resistance",
    "npc_vortigaunt",
    "npc_alyx"
}

function CLASS.Off(self)
    if CLIENT then return end
    self.RebelClass = nil
    
    for k,v in ipairs(ents.FindByClass("npc_*")) do
        if table.HasValue(rebels,v:GetClass()) then
            v:AddEntityRelationship( self, D_HT, 99 )
        elseif table.HasValue(combines,v:GetClass()) then
            v:AddEntityRelationship( self, D_LI, 0 )
        end
    end
end

CLASS.CanUseDefaultPhrase = true

local rebel_models = {
    ["Male 01"]   = "models/player/group03/male_01.mdl",
    ["Male 02"]   = "models/player/group03/male_02.mdl",
    ["Male 03"]   = "models/player/group03/male_03.mdl",
    ["Male 04"]   = "models/player/group03/male_04.mdl",
    ["Male 05"]   = "models/player/group03/male_05.mdl",
    ["Male 06"]   = "models/player/group03/male_06.mdl",
    ["Male 07"]   = "models/player/group03/male_07.mdl",
    ["Male 08"]   = "models/player/group03/male_08.mdl",
    ["Male 09"]   = "models/player/group03/male_09.mdl",
    ["Female 01"] = "models/player/group03/female_01.mdl",
    ["Female 02"] = "models/player/group03/female_02.mdl",
    ["Female 03"] = "models/player/group03/female_03.mdl",
    ["Female 04"] = "models/player/group03/female_04.mdl",
    ["Female 05"] = "models/player/group03/female_05.mdl",
    ["Female 06"] = "models/player/group03/female_06.mdl"
}

local rebel_medic_models = {
    ["models/player/group03/male_01.mdl"]   = "models/player/group03m/male_01.mdl",
    ["models/player/group03/male_02.mdl"]   = "models/player/group03m/male_02.mdl",
    ["models/player/group03/male_03.mdl"]   = "models/player/group03m/male_03.mdl",
    ["models/player/group03/male_04.mdl"]   = "models/player/group03m/male_04.mdl",
    ["models/player/group03/male_05.mdl"]   = "models/player/group03m/male_05.mdl",
    ["models/player/group03/male_06.mdl"]   = "models/player/group03m/male_06.mdl",
    ["models/player/group03/male_07.mdl"]   = "models/player/group03m/male_07.mdl",
    ["models/player/group03/male_08.mdl"]   = "models/player/group03m/male_08.mdl",
    ["models/player/group03/male_09.mdl"]   = "models/player/group03m/male_09.mdl",
    ["models/player/group03/female_01.mdl"] = "models/player/group03m/female_01.mdl",
    ["models/player/group03/female_02.mdl"] = "models/player/group03m/female_02.mdl",
    ["models/player/group03/female_03.mdl"] = "models/player/group03m/female_03.mdl",
    ["models/player/group03/female_04.mdl"] = "models/player/group03m/female_04.mdl",
    ["models/player/group03/female_05.mdl"] = "models/player/group03m/female_05.mdl",
    ["models/player/group03/female_06.mdl"] = "models/player/group03m/female_06.mdl"
}


local primary_weapons = {
    "weapon_akm",
    "weapon_asval",
    "weapon_mp7",
    "weapon_spas12",
    "weapon_xm1014",
    "weapon_svd",
    "weapon_osipr"
}

local primary_attachments = {
    ["weapon_svd"] = function(ply, wep)
        if IsValid(wep) then
            hg.AddAttachmentForce(ply,wep,"optic11")
        end
    end,
}

local secondary_weapons = {
    "weapon_m9beretta",
    "weapon_browninghp",
    "weapon_revolver357",
    "weapon_revolver2",
    "weapon_hk_usp",
    "weapon_glock17"
}

local helmet_list = {
    "helmet1",
    "helmet7"
    --"helmet5",
}

local face_list = {
    "mask1",
	"mask3",
    "nightvision1",
    "",
    "",
    "",
    "",
    ""
}

local vest_list = {
    "vest5",
    "vest4",
    "vest1"
}

local function giveMedicBag(ply)
    ply:Give("weapon_bandage_sh")
    local bbag = ply:Give("weapon_bloodbag")
    if IsValid(bbag) then
        bbag.bloodtype = "o-"
        bbag.modeValues[1] = 1
    end
    ply:Give("weapon_medkit_sh")
    ply:Give("weapon_mannitol")
    ply:Give("weapon_morphine")
    ply:Give("weapon_naloxone")
    ply:Give("weapon_painkillers")
    ply:Give("weapon_tourniquet")
    ply:Give("weapon_needle")
    ply:Give("weapon_betablock")
    ply:Give("weapon_adrenaline")
end

local rebel_subclasses = {
    default = {
        give_fn = function(ply)
            local wep1 = ply:Give(primary_weapons[math.random(#primary_weapons)])
            ply:GiveAmmo(wep1:GetMaxClip1() * 3, wep1:GetPrimaryAmmoType(), true)

            if isfunction(primary_attachments[wep1:GetClass()]) then
                primary_attachments[wep1:GetClass()](ply, wep1)
            end

            local wep2 = ply:Give(secondary_weapons[math.random(#secondary_weapons)])
            ply:GiveAmmo(wep2:GetMaxClip1() * 3, wep2:GetPrimaryAmmoType(), true)

            local wep_g = ply:Give("weapon_hg_hl2nade_tpik")
            if wep_g then wep_g.count = 1 end
        end
    },

    medic = {
        give_fn = function(ply)
            giveMedicBag(ply)

            local wep1 = ply:Give(primary_weapons[math.random(#primary_weapons)])
            ply:GiveAmmo(wep1:GetMaxClip1() * 3, wep1:GetPrimaryAmmoType(), true)
            //hg.AddAttachmentForce(ply, wep1, "ent_att_laser2")

            local wep2 = ply:Give(secondary_weapons[math.random(#secondary_weapons)])
            ply:GiveAmmo(wep2:GetMaxClip1() * 3, wep2:GetPrimaryAmmoType(), true)
        end
    },

    sniper = {
        give_fn = function(ply)
            local wep1 = ply:Give("weapon_hg_crossbow")
            ply:GiveAmmo(wep1:GetMaxClip1() * 10, wep1:GetPrimaryAmmoType(), true)

            local wep2 = ply:Give("weapon_revolver357")
            ply:GiveAmmo(wep2:GetMaxClip1() * 3, wep2:GetPrimaryAmmoType(), true)
        end
    },

    grenadier = {
        give_fn = function(ply)
            ply:Give(math.random(0,1) == 1 and "weapon_hg_rebelrpg" or "weapon_hg_rpg")
            ply:Give("weapon_claymore")
            ply:Give("weapon_traitor_ied")
            ply:Give("weapon_hg_slam")
            ply:Give("weapon_hg_pipebomb_tpik")

            local wep = ply:Give("weapon_revolver357")
            ply:GiveAmmo(wep:GetMaxClip1() * 3, wep:GetPrimaryAmmoType(), true)
        end
    }
}

local function GiveGun(ply, class, mags)
    local wep = ply:Give(class)
    if not IsValid(wep) then return end
    ply:GiveAmmo(math.max(wep:GetMaxClip1(), 1) * (mags or 3), wep:GetPrimaryAmmoType(), true)
    if isfunction(primary_attachments[class]) then primary_attachments[class](ply, wep) end
    return wep
end

local function GiveGrenades(ply, class, count)
    local wep = ply:Give(class)
    if IsValid(wep) then wep.count = count end
end

-- The revive syringe (lua/weapons/weapon_chud_revive.lua): CO-OP medics only, 3 uses. No other class starts with one.
local function GiveReviveSyringe(ply, subClass)
    if subClass ~= "medic" then return end
    if not (CurrentRound and CurrentRound() and CurrentRound().name == "coop") then return end
    local syringe = ply:GetWeapon("weapon_chud_revive")
    if not IsValid(syringe) then syringe = ply:Give("weapon_chud_revive") end
    if IsValid(syringe) and syringe.SetUses then syringe:SetUses(3) end
end

-- One more of a grenade-type item: stacks onto one the player already has (the rifleman's Combine grenades).
local function AddExplosive(ply, class)
    local wep = ply:GetWeapon(class)
    if IsValid(wep) then
        if wep.count then wep.count = wep.count + 1 end
        return
    end
    wep = ply:Give(class)
    if IsValid(wep) and wep.count then wep.count = 1 end
end

-- The player's own loadout (main menu: Loadout > Rebel), lua/autorun/sh_chud_rebel_loadout.lua.
-- The class never takes their guns away: it adds a few things that fit it. The class itself was picked by sv_coop.lua.
local CLASS_BUFFS = {
    rifleman = function(ply)
        GiveGrenades(ply, "weapon_hg_hl2nade_tpik", 2)
    end,
    medic = function(ply)
        giveMedicBag(ply)
    end,
    sniper = function(ply) end,
    grenadier = function(ply)
        GiveGrenades(ply, "weapon_hg_hl2nade_tpik", 2)
        ply:Give("weapon_hg_pipebomb_tpik")
        ply:Give("weapon_hg_slam")
    end,
}
local EXTRA_MAGS = {rifleman = {5, 3}, sniper = {6, 5}} -- primary, sidearm; everyone else 3 and 3

local function giveChosenLoadout(ply, subClass, lo)
    if not subClass or subClass == "default" then subClass = "rifleman" end
    ply.RebelClass = subClass -- the damage buffs below

    local mags = EXTRA_MAGS[subClass] or {3, 3}
    GiveGun(ply, lo.primary, mags[1])
    GiveGun(ply, lo.secondary, mags[2])
    if CLASS_BUFFS[subClass] then CLASS_BUFFS[subClass](ply) end

    -- the medic already has the whole bag, the grenadier his explosives
    local RL = hg.RebelLoadout
    if not RL.Skips(subClass, "medical") then
        for _, class in ipairs(lo.medical) do ply:Give(class) end
    end
    if not RL.Skips(subClass, "explosives") then
        for _, class in ipairs(lo.explosives or {}) do AddExplosive(ply, class) end
    end
    GiveReviveSyringe(ply, subClass)

    ply.armors = ply.armors or {}
    for _, piece in ipairs({lo.vest, lo.helmet, lo.face}) do
        if piece ~= "" and not hg.RebelLoadout.Forbidden(piece) then hg.AddArmor(ply, piece) end
    end
    ply:SyncArmor()

    ply:Give("weapon_combatknife")
    ply:Give("weapon_walkie_talkie")
end

if SERVER then
    -- Grenadiers take 30% less from explosions, snipers 25% less from falls. Hits on their ragdoll count too.
    hook.Add("EntityTakeDamage", "ChudRebelClassBuffs", function(ent, dmg)
        local ply = ent:IsPlayer() and ent or (ent.organism and ent.organism.owner)
        if not IsValid(ply) or not ply:IsPlayer() or not ply.RebelClass or ply.PlayerClassName ~= "Rebel" then return end
        if ply.RebelClass == "grenadier" and dmg:IsDamageType(DMG_BLAST) then
            dmg:ScaleDamage(0.7)
        elseif ply.RebelClass == "sniper" and dmg:IsDamageType(DMG_FALL) then
            dmg:ScaleDamage(0.75)
        end
    end, -1)
    hook.Add("PlayerDeath", "ChudRebelClassBuffs", function(ply) ply.RebelClass = nil end)
end

local function giveSubClassLoadout(ply, subClass)
    ply.RebelClass = nil
    local lo = hg.RebelLoadout and hg.RebelLoadout.Get(ply)
    ply.RebelLoadoutSlot = nil
    if lo then return giveChosenLoadout(ply, subClass, lo) end

    local cfg = rebel_subclasses[subClass] or rebel_subclasses["default"]
    
    cfg.give_fn(ply)
    GiveReviveSyringe(ply, subClass)

    --;; Система случайного говна
    ply.armors = ply.armors or {}
    local randVest = vest_list[math.random(#vest_list)]
    local randFace = face_list[math.random(#face_list)]
    local randHelmet = helmet_list[math.random(#helmet_list)]

    if randVest ~= "" then hg.AddArmor(ply, randVest) end
    if randHelmet ~= "" then hg.AddArmor(ply, randHelmet) end
    if randFace ~= "" then hg.AddArmor(ply, randFace) end

    ply:SyncArmor()

    ply:Give("weapon_combatknife")
    ply:Give("weapon_walkie_talkie")
end


function CLASS.On(self, data)
    if CLIENT then return end

    ApplyAppearance(self,nil,nil,nil,true)
    local appearance = self.CurAppearance or hg.Appearance.GetRandomAppearance()
    appearance.AAttachments = ""
    appearance.AColthes = ""

    local mdl_key = appearance.AModel
    if not rebel_models[mdl_key] then
        self:ChatPrint("zcity/appearance.json have invalid variables.. Setting random Appearance")
        appearance = hg.Appearance.GetRandomAppearance()
        mdl_key = appearance.AModel
    end

    self:SetPlayerColor(Color(13,101,5):ToVector())
    self:SetModel(rebel_models[mdl_key])
    self:SetSubMaterial()
    self:SetNetVar("Accessories", "")

    if not data.bNoEquipment then
        self:PlayerClassEvent("GiveEquipment", self.subClass)
    end


    if self.subClass == "medic" then
        local new_mdl = rebel_medic_models[self:GetModel()]
        if new_mdl then
            self:SetModel(new_mdl)
        end
    end


    self.subClass = nil

    if zb and zb.GiveRole then
        zb.GiveRole(self, "Rebel", Color(0, 173, 43))
    end

    self:SetBodygroup(10, 1)                  
    self:SetBodygroup(8, math.random(0,15))   
    self:SetBodygroup(9, math.random(0,9))    
    self:SetSkin(math.random(0,3))            


    self.CurAppearance = appearance
    
    for k,v in ipairs(ents.FindByClass("npc_*")) do
        if table.HasValue(rebels,v:GetClass()) then
            v:AddEntityRelationship( self, D_LI, 0 )
            v:ClearEnemyMemory()
        elseif table.HasValue(combines,v:GetClass()) then
            v:AddEntityRelationship( self, D_HT, 99 )
            v:ClearEnemyMemory()
        end
    end
    
    local index = self:EntIndex()
    hook.Add( "OnEntityCreated", "rebel_relation_ship"..index, function( ent )
        if not IsValid(self) then hook.Remove("OnEntityCreated","rebel_relation_ship"..index) return end
        if ( ent:IsNPC() ) then
            if table.HasValue(rebels,ent:GetClass()) then
                ent:AddEntityRelationship( self, D_LI, 0 )
            end

            if table.HasValue(combines,ent:GetClass()) then
                ent:AddEntityRelationship( self, D_HT, 99 )
            end
        end
    end )
end


function CLASS.GiveEquipment(self, subClass)
    local ply = self
    local flashlight = self:Give("hg_flashlight")
    flashlight:Use(self)

    giveSubClassLoadout(ply, subClass or "default")
end

--;; Серверная часть: звуки боли, перезарядки и т.п.
if SERVER then
    local paintable = {
        [HITGROUP_STOMACH] = function(ply,ent)
            local base_folder = "vo/npc/"..(ThatPlyIsFemale(ply) and "female" or "male").."01/"
            local snd = (ply.painCD and CurTime() < ply.painCD + 10 ) and base_folder.."pain0"..math.random(1,9)..".wav"
                         or base_folder.."mygut02.wav"
            ent:EmitSound(snd,80,ply.VoicePitch)
            ply.painCD = CurTime() + SoundDuration(snd)
            ply.lastPhr = snd
        end,
        [HITGROUP_CHEST] = function(ply,ent)
            local base_folder = "vo/npc/"..(ThatPlyIsFemale(ply) and "female" or "male").."01/"
            local snd = base_folder.."pain0"..math.random(1,9)..".wav"
            ent:EmitSound(snd,80,ply.VoicePitch)
            ply.painCD = CurTime() + SoundDuration(snd)
            ply.lastPhr = snd
        end,
        [HITGROUP_LEFTARM] = function(ply,ent)
            local base_folder = "vo/npc/"..(ThatPlyIsFemale(ply) and "female" or "male").."01/"
            local snd = (ply.painCD and CurTime() < ply.painCD + 10 ) and base_folder.."pain0"..math.random(1,9)..".wav"
                         or base_folder.."myarm0"..math.random(1,2)..".wav"
            ent:EmitSound(snd,80,ply.VoicePitch)
            ply.painCD = CurTime() + SoundDuration(snd)
            ply.lastPhr = snd
        end,
        [HITGROUP_RIGHTARM] = function(ply,ent)
            local base_folder = "vo/npc/"..(ThatPlyIsFemale(ply) and "female" or "male").."01/"
            local snd = (ply.painCD and CurTime() < ply.painCD + 10 ) and base_folder.."pain0"..math.random(1,9)..".wav"
                         or base_folder.."myarm0"..math.random(1,2)..".wav"
            ent:EmitSound(snd,80,ply.VoicePitch)
            ply.painCD = CurTime() + SoundDuration(snd)
            ply.lastPhr = snd
        end,
        [HITGROUP_RIGHTLEG] = function(ply,ent)
            local base_folder = "vo/npc/"..(ThatPlyIsFemale(ply) and "female" or "male").."01/"
            local snd = (ply.painCD and CurTime() < ply.painCD + 10 ) and base_folder.."pain0"..math.random(1,9)..".wav"
                         or base_folder.."myleg0"..math.random(1,2)..".wav"
            ent:EmitSound(snd,80,ply.VoicePitch)
            ply.painCD = CurTime() + SoundDuration(snd)
            ply.lastPhr = snd
        end,
        [HITGROUP_LEFTLEG] = function(ply,ent)
            local base_folder = "vo/npc/"..(ThatPlyIsFemale(ply) and "female" or "male").."01/"
            local snd = (ply.painCD and CurTime() < ply.painCD + 10 ) and base_folder.."pain0"..math.random(1,9)..".wav"
                         or base_folder.."myleg0"..math.random(1,2)..".wav"
            ent:EmitSound(snd,80,ply.VoicePitch)
            ply.painCD = CurTime() + SoundDuration(snd)
            ply.lastPhr = snd
        end
    }

    local rebel_classes = {
        ["Rebel"] = true,
        ["Refugee"] = true,
        ["Rebel_Medic"] = true
    }

    hook.Add("HomigradDamage", "Rebels_painsounds", function(ply, dmgInfo, hitgroup, ent)
        if rebel_classes[ply.PlayerClassName] then
            ply.painCD = ply.painCD or 0
            if paintable[hitgroup] and (ply.painCD < CurTime()) and ply.organism and not ply.organism.otrub and ply:Alive() and not ply.organism.holdingbreath then 
                --paintable[hitgroup](ply,ent)
            end
        end
    end)

    hook.Add("HGReloading", "Rebels_reloadalert", function(wep)
        if CLIENT then return end
        local ply = wep:GetOwner()
        if not IsValid(ply) then return end
        ply.ReloadSND_CD = ply.ReloadSND_CD or 0
        if ply.ReloadSND_CD > CurTime() then return end

        local nearby = ents.FindInSphere(ply:GetPos(), 300)
        for _, mate in ipairs(nearby) do
            if mate:IsPlayer() and mate ~= ply and mate:Alive() and rebel_classes[mate.PlayerClassName] then
                if ply:Alive() and not ply.organism.otrub and rebel_classes[ply.PlayerClassName] and wep.ShellEject ~= "ShotgunShellEject" then
                    local base_folder = "vo/npc/"..(ThatPlyIsFemale(ply) and "female" or "male").."01/"
                    local phrase = (math.random(1,2) == 2) and (base_folder.."coverwhilereload01.wav") or (base_folder.."coverwhilereload02.wav")
                    ply:EmitSound(phrase, 75, ply.VoicePitch)
                    ply.phrCld = CurTime() + (SoundDuration(phrase) or 0)
                    ply.lastPhr = phrase
                    ply.ReloadSND_CD = CurTime() + SoundDuration(phrase)*3
                    return
                end
            end
        end
    end)
end


return CLASS
