-- Newspaper, ported to Chudmorse / Z-City TPIK (needs weapon_melee from the gamemode)
if SERVER then AddCSLuaFile() end
SWEP.Base = "weapon_melee"
SWEP.PrintName = "Newspaper"
SWEP.Author = "SI-3065"
SWEP.Instructions = "A rolled-up Wall Street Journal. Mostly hurts feelings.\n\nLMB to swat.\nRMB to block.\nRMB + LMB to throw."
SWEP.Category = "Weapons - Melee"
SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.WorldModel = "models/weapons/paper_weapons/w_wsj_newspaper.mdl"
SWEP.WorldModelReal = "models/weapons/tfa_nmrih/v_me_pipe_lead.mdl" -- same hand rig as the lead pipe
SWEP.WorldModelExchange = "models/weapons/paper_weapons/w_wsj_newspaper.mdl"
SWEP.ViewModel = ""

SWEP.HoldType = "melee"
SWEP.weight = 0.1

if CLIENT then
	SWEP.WepSelectIcon = Material("hud/su_weapons/wepselect_icons/wep_wsj_newspaper_icon")
	SWEP.IconOverride = "entities/weapon_pw_newspaper.png"
	SWEP.BounceWeaponIcon = false
	killicon.Add("weapon_pw_newspaper", "hud/su_weapons/killicons/wsj_newspaper_killicon", Color(255, 255, 255, 255))
end

-- held like the lead pipe; the paper model's long axis is X, like the pipe
SWEP.HoldPos = Vector(-16.4, 0, 0)
SWEP.HoldAng = Angle(0, 0, 0)
SWEP.basebone = 94
SWEP.weaponPos = Vector(0, 1, 8)
SWEP.weaponAng = Angle(-90, -90, 0)
SWEP.modelscale = 0.6
-- The pipe rig's prop bone isn't where the fist is, so instead of a fixed offset the
-- paper is snapped every frame so this point on it sits in the right hand.
SWEP.GripPoint = 4.5                 -- spot on the paper (model units along its length) that goes in the fist
SWEP.GripHandOffset = Vector(0, 0, 0) -- extra nudge from the fist centre, in hand-bone space (normally leave at 0)
SWEP.GripAngAdd = Angle(0, 180, 0)      -- extra turn of the paper around the grip point
SWEP.attack_ang = Angle(0, 0, 0)
SWEP.sprint_ang = Angle(15, 0, 0)

SWEP.AnimList = {
	["idle"] = "Idle",
	["deploy"] = "Draw",
	["attack"] = "Attack_Quick",
	["attack2"] = "Shove",
}

SWEP.setlh = false
SWEP.setrh = true
SWEP.TwoHanded = false

-- sounds from the original addon
SWEP.DeploySnd = "weapons/pw_newspaper/sound-newspaper_draw.wav"
SWEP.AttackSwing = "weapons/pw_newspaper/sound-newspaper_swing.wav"
SWEP.AttackHit = "weapons/pw_newspaper/sound-newspaper_hit1.wav"
SWEP.Attack2Hit = "weapons/pw_newspaper/sound-newspaper_hit2.wav"
SWEP.AttackHitFlesh = "weapons/pw_newspaper/sound-newspaper_hit3.wav"
SWEP.Attack2HitFlesh = "weapons/pw_newspaper/sound-newspaper_hit2.wav"
SWEP.swingsoundextra = {
	{"weapons/pw_newspaper/sound-newspaper_swing.wav", 60, {95, 110}},
}
SWEP.hitsoundextra = {
	{"weapons/pw_newspaper/sound-newspaper_hit1.wav", 65, {95, 105}},
	{"weapons/pw_newspaper/sound-newspaper_hit2.wav", 65, {95, 105}},
	{"weapons/pw_newspaper/sound-newspaper_hit3.wav", 65, {95, 105}},
}

SWEP.DamageType = DMG_CLUB
SWEP.DamagePrimary = 6
SWEP.DamageSecondary = 3

SWEP.PenetrationPrimary = 1
SWEP.PenetrationSecondary = 1
SWEP.MaxPenLen = 1
SWEP.PenetrationSizePrimary = 1
SWEP.PenetrationSizeSecondary = 1

SWEP.StaminaPrimary = 6
SWEP.StaminaSecondary = 10

SWEP.AttackTime = 0.25
SWEP.AnimTime1 = 0.9
SWEP.WaitTime1 = 0.6
SWEP.AttackLen1 = 50
SWEP.ViewPunch1 = Angle(1, 1, 0)

SWEP.Attack2Time = 0.25
SWEP.AnimTime2 = 0.8
SWEP.WaitTime2 = 0.6
SWEP.AttackLen2 = 30
SWEP.ViewPunch2 = Angle(0, 0, -1)

SWEP.CantClash = true
SWEP.noreverse = true
SWEP.BlockTier = 0.5
SWEP.BlockMaterial = "none"
SWEP.BlockSound = {"weapons/pw_newspaper/sound-newspaper_hit2.wav", 65, {95, 105}}

SWEP.AttackTimeLength = 0.18
SWEP.Attack2TimeLength = 0.1
SWEP.AttackRads = 85
SWEP.AttackRads2 = 0
SWEP.SwingAng = 180
SWEP.SwingAng2 = 0

function SWEP:Holster(wep)
	if SERVER and IsValid(self:GetOwner()) then
		self:GetOwner():EmitSound("weapons/pw_newspaper/sound-newspaper_holster.wav", 60)
	end
	return baseclass.Get("weapon_melee").Holster(self, wep)
end

if CLIENT then
	local meleeBase = baseclass.Get("weapon_melee")
	local baseAng = SWEP.weaponAng
	function SWEP:DrawWorldModel2(...)
		local wm = self.worldModel
		if IsValid(self:GetOwner()) and IsValid(wm) and wm:GetModel() == self.WorldModelReal then
			local hb = wm:LookupBone("ValveBiped.Bip01_R_Hand")
			local bm = wm:GetBoneMatrix(self.basebone or 1)
			local hm = hb and wm:GetBoneMatrix(hb)
			-- centre of the curled fingers = the hole in the fist
			local sum, n = Vector(0, 0, 0), 0
			for f = 1, 4 do
				for _, seg in ipairs({"", "1", "2"}) do
					local id = wm:LookupBone("ValveBiped.Bip01_R_Finger" .. f .. seg)
					local m = id and wm:GetBoneMatrix(id)
					if m then sum = sum + m:GetTranslation() n = n + 1 end
				end
			end
			if bm and hm and n > 0 then
				local _, ang = LocalToWorld(vector_origin, self.GripAngAdd or angle_zero, vector_origin, baseAng)
				self.weaponAng = ang
				local _, handAng = hm:GetTranslation(), hm:GetAngles()
				local grip = LocalToWorld(self.GripHandOffset, angle_zero, sum / n, handAng)
				local gripLocal = WorldToLocal(grip, angle_zero, bm:GetTranslation(), bm:GetAngles())
				local along = LocalToWorld(Vector(self.GripPoint * (self.modelscale or 1), 0, 0), angle_zero, vector_origin, ang)
				self.weaponPos = gripLocal - along
			end
		end
		return meleeBase.DrawWorldModel2(self, ...)
	end

	-- live tuning while holding the newspaper:
	--   chud_paper_grip x y z     nudge it from the fist centre
	--   chud_paper_rot p y r      turn it around the grip
	--   chud_paper_point n        which part of the paper is held (-17 bottom edge, 0 middle)
	local function held()
		local w = LocalPlayer():GetActiveWeapon()
		if IsValid(w) and w:GetClass() == "weapon_pw_newspaper" then return w end
		print("[newspaper] hold the newspaper first")
	end
	local function report(w)
		local g, a = w.GripHandOffset, w.GripAngAdd
		print(string.format("SWEP.GripPoint = %g\nSWEP.GripHandOffset = Vector(%g, %g, %g)\nSWEP.GripAngAdd = Angle(%g, %g, %g)",
			w.GripPoint, g.x, g.y, g.z, a.p, a.y, a.r))
	end
	concommand.Add("chud_paper_grip", function(_, _, a)
		local w = held() if not w then return end
		if #a >= 3 then w.GripHandOffset = Vector(tonumber(a[1]) or 0, tonumber(a[2]) or 0, tonumber(a[3]) or 0) end
		report(w)
	end)
	concommand.Add("chud_paper_rot", function(_, _, a)
		local w = held() if not w then return end
		if #a >= 3 then w.GripAngAdd = Angle(tonumber(a[1]) or 0, tonumber(a[2]) or 0, tonumber(a[3]) or 0) end
		report(w)
	end)
	concommand.Add("chud_paper_point", function(_, _, a)
		local w = held() if not w then return end
		if a[1] then w.GripPoint = tonumber(a[1]) or w.GripPoint end
		report(w)
	end)
end

-- RMB + LMB throws it, like the brick
function SWEP:CustomAttack2()
	local ply = self:GetOwner()
	if not IsValid(ply) then return end
	local ent = ents.Create("ent_throwable")
	if not IsValid(ent) then return end
	ent.WorldModel = self.WorldModelExchange or self.WorldModel

	ent:SetPos(select(1, hg.eye(ply, 60, hg.GetCurrentCharacter(ply))) - ply:GetAimVector() * 2)
	ent:SetAngles(ply:EyeAngles())
	ent:SetOwner(ply)
	ent:Spawn()

	ent.localshit = Vector(0, 0, 0)
	ent.wep = self:GetClass()
	ent.owner = ply
	ent.damage = 3
	ent.MaxSpeed = 650
	ent.DamageType = DMG_CLUB
	ent.AttackHit = "weapons/pw_newspaper/sound-newspaper_hit1.wav"
	ent.AttackHitFlesh = "weapons/pw_newspaper/sound-newspaper_hit3.wav"
	ent.noStuck = true

	local phys = ent:GetPhysicsObject()
	if IsValid(phys) then
		phys:SetVelocity(ply:GetAimVector() * ent.MaxSpeed)
		phys:AddAngleVelocity(VectorRand() * 300)
	end

	ply:EmitSound("weapons/pw_newspaper/sound-newspaper_swing.wav", 60, math.random(95, 105))
	ply:ViewPunch(Angle(0, 0, -6))
	ply:SelectWeapon("weapon_hands_sh")
	self:Remove()

	return true
end
