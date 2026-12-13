-- Keep these mode callbacks inactive while another mode is running.
local modeHookAPI = hook
local hook = setmetatable({}, {__index = modeHookAPI})
function hook.Add(event, id, callback)
    modeHookAPI.Add(event, "CHAOS_" .. id, function(...)
        local active = zb and (zb.CROUND_MAIN or zb.CROUND)
        if active ~= "chaos" then return end
        return callback(...)
    end)
end
function hook.Remove(event, id)
    modeHookAPI.Remove(event, "CHAOS_" .. id)
end

local MODE = MODE
MODE.NetSize_ChemicalResistanceBits = 8

local ChokeVictimSounds = {
	"painSounds/fiberWire1.mp3",
	"painSounds/fiberWire2.mp3",
}

if(SERVER)then
	for _, snd in ipairs(ChokeVictimSounds) do
		util.PrecacheSound(snd)
	end

	-- while being choked the victim can't get up on their own (only by struggling free)
	hook.Add("Should Fake Up", "HMCD_ChokeBlockGetUp", function(ply)
		if(ply.BeingVictimOfChoke)then return true end
	end)

	-- the victim's ragdoll doesn't collide with the choking player,
	-- otherwise at speed it knocks them over (hg.LightStunPlayer)
	hook.Add("ShouldCollide", "HMCD_ChokeNoCollideAttacker", function(ent1, ent2)
		if(not IsValid(ent1) or not IsValid(ent2))then return end

		local rag, ply
		if(ent1:IsRagdoll() and ent2:IsPlayer())then
			rag, ply = ent1, ent2
		elseif(ent2:IsRagdoll() and ent1:IsPlayer())then
			rag, ply = ent2, ent1
		else
			return
		end

		local data = ply.Ability_Choke
		if(data and data.Victim and data.Victim.FakeRagdoll == rag)then
			return false
		end
	end)
end
local chemical_degrade_speeds = {
	["HCN"] = 1,
	["KCN"] = 0.5,
}

MODE.DisarmReach = 90
MODE.NoDisarmWeapons = {
	["weapon_hands_sh"] = true,
}

--\\
function MODE.GetPlayerTraceToOtherVictim(ply, victim, dist)
	if(IsValid(victim))then
		local ragdoll = victim.FakeRagdoll or victim:GetNWEntity("RagdollDeath", victim.FakeRagdoll)
		
		if(IsValid(ragdoll))then
			--
		else
			ragdoll = victim
		end
		
		local bone_id = ragdoll:LookupBone("ValveBiped.Bip01_Spine2")
		
		if(bone_id)then
			local bone_matrix = ragdoll:GetBoneMatrix(bone_id)
			
			if(bone_matrix)then
				local pos, ang = bone_matrix:GetTranslation(), bone_matrix:GetAngles()
				local ply_offset_normal = pos - ply:GetShootPos()
				local ply_aim_normal = ply:GetAimVector()
					
				ply_offset_normal:Normalize()
				ply_aim_normal:Normalize()
				
				local ang_diff = -(math.deg(math.acos(ply_aim_normal:DotProduct(-ply_offset_normal))) - 180)
				
				if(ang_diff < 80)then
					local aim_ent, other_ply, trace = MODE.GetPlayerTraceToOther(ply, ply_offset_normal, dist)
					
					if(IsValid(aim_ent))then
						return aim_ent, other_ply, trace
					else
						return MODE.GetPlayerTraceToOther(ply, dist)
					end
				else
					return MODE.GetPlayerTraceToOther(ply, dist)
				end
			end
		end
	end
end
--//

--\\Neck Break
function MODE.CanPlayerBreakOtherNeck(ply, aim_ent)
	if(aim_ent:IsRagdoll())then
		local bone_id = aim_ent:LookupBone("ValveBiped.Bip01_Head1")
		
		if(bone_id)then
			local bone_matrix = aim_ent:GetBoneMatrix(bone_id)
			
			if(bone_matrix)then
				local pos, ang = bone_matrix:GetTranslation(), bone_matrix:GetAngles()
				local other_normal = -ang:Right()
				local ply_normal = pos - ply:GetShootPos()
				local dist_z = math.abs(pos.z - ply:GetShootPos().z)
				
				if(dist_z < 50) then
					ply_normal:Normalize()
					
					local ang_diff = -(math.deg(math.acos(ply_normal:DotProduct(other_normal))) - 180)
					
					if(ang_diff < 100)then
						return true
					end
				end
			end
		end
	elseif(aim_ent:IsPlayer())then
		local other_angle = aim_ent:EyeAngles()[2]
		local ply_angle = (aim_ent:GetPos() - ply:GetPos()):Angle()[2] --ply:EyeAngles()[2]
		local ang_diff = math.abs(math.AngleDifference(other_angle, ply_angle))
		
		if(ang_diff < 100)then
			return true
		end
	end
	
	return false
end

function MODE.BreakOtherNeck(ply, other_ply, aim_ent)
	if(other_ply:Alive())then
		if SERVER then hook.Run("ChudAchievementNeckSnap", ply, other_ply) end
		other_ply:Kill()
		other_ply:ViewPunch(Angle(0, 0, -10))
		
		aim_ent.organism.spine3 = 1
		
		aim_ent:EmitSound("neck_snap_01.wav", 60, 100, 1, CHAN_AUTO)

		timer.Simple(0.1, function()
			local ent = other_ply:GetNWEntity("RagdollDeath")

			if IsValid(ent) then
				ent:RemoveInternalConstraint(ent:TranslateBoneToPhysBone(ent:LookupBone("ValveBiped.Bip01_Head1")))

				local spine = ent:TranslateBoneToPhysBone(ent:LookupBone("ValveBiped.Bip01_Spine2"))
				local head = ent:TranslateBoneToPhysBone(ent:LookupBone("ValveBiped.Bip01_Head1"))

				local pspine = ent:GetPhysicsObjectNum(spine)
				local phead = ent:GetPhysicsObjectNum(head)

				local lpos, lang = WorldToLocal(phead:GetPos() + phead:GetAngles():Forward() * -2 + phead:GetAngles():Up() * -1.5, angle_zero, pspine:GetPos(), pspine:GetAngles())
                
				phead:SetPos(pspine:GetPos() + pspine:GetAngles():Forward() * 12.9 + pspine:GetAngles():Right() * -1)

				local cons = constraint.AdvBallsocket(ent, ent, spine, head, lpos, nil, 0, 0, -55, -90, -50, 55, 35, 50, 0, 0, 0, 0, 0)
			end
		end)
	end
end

function MODE.StartBreakingOtherNeck(ply, other_ply)
	ply.Ability_NeckBreak = {
		Victim = other_ply,
		Progress = 0,
	}
	other_ply.BeingVictimOfNeckBreak = true
	
	if(SERVER)then
		other_ply:ViewPunch(Angle(0, -10, -10))
		
		net.Start("CHAOS_BeingVictimOfNeckBreak")
			net.WriteBool(true)
		net.Send(other_ply)
		
		net.Start("CHAOS_BreakingOtherNeck")
			net.WriteBool(true)
			net.WriteEntity(ply)
			net.WriteEntity(other_ply)
		net.SendPVS(ply:GetShootPos())
	end
end

function MODE.StopBreakingOtherNeck(ply)
	if(ply.Ability_NeckBreak and IsValid(ply.Ability_NeckBreak.Victim))then
		ply.Ability_NeckBreak.Victim.BeingVictimOfNeckBreak = false
	end
	
	if(SERVER and ply.Ability_NeckBreak and IsValid(ply.Ability_NeckBreak.Victim))then
		net.Start("CHAOS_BeingVictimOfNeckBreak")
			net.WriteBool(false)
		net.Send(ply.Ability_NeckBreak.Victim)

		net.Start("CHAOS_BreakingOtherNeck")
			net.WriteBool(false)
			net.WriteEntity(ply)
		net.SendPVS(ply:GetShootPos())
	end
	
	ply.Ability_NeckBreak = nil
end

function MODE.ContinueBreakingOtherNeck(ply)
	local break_data = ply.Ability_NeckBreak
	local victim = break_data.Victim
	local aim_ent, other_ply, trace = MODE.GetPlayerTraceToOtherVictim(ply, victim)
	
	if(IsValid(aim_ent) and (aim_ent:IsPlayer() or aim_ent:IsRagdoll()))then
		if(IsValid(victim) and victim:Alive() and MODE.CanPlayerBreakOtherNeck(ply, aim_ent) and other_ply == victim)then
			break_data.Progress = break_data.Progress + FrameTime() * 300
			
			if(break_data.Progress >= 100)then
				if(SERVER)then
					MODE.BreakOtherNeck(ply, break_data.Victim, aim_ent)
				end
				
				
				MODE.StopBreakingOtherNeck(ply)
			end
		else
			MODE.StopBreakingOtherNeck(ply)
		end
	else
		MODE.StopBreakingOtherNeck(ply)
	end
end

hook.Add("HG_MovementCalc_2", "CHAOS_SubRole_Abilities", function(mul, ply, cmd)
	if(ply.BeingVictimOfNeckBreak or ply.BeingVictimOfDisarmament or ply.BeingVictimOfChoke)then
		mul[1] = mul[1] * 0.3
	end
end)
--//

--\\Brawler choke
local BRAWLER_CHOKE_STAMINA_DRAIN = 7 -- victim's stamina
local BRAWLER_CHOKE_O2_DRAIN = 2.5 -- victim's air per second (full is about 30)
local BRAWLER_CHOKE_PAIN_RATE = 3
local BRAWLER_CHOKE_ESCAPE_RATE = 40
local BRAWLER_CHOKE_ESCAPE_DECAY = 60
local BRAWLER_CHOKE_ESCAPE_THRESHOLD = 100
local BRAWLER_CHOKE_PINNED_ESCAPE_MUL = 0.5
local BRAWLER_CHOKE_TAPED_ESCAPE_MUL = 0.4

function MODE.CanPlayerChokeOther(ply, aim_ent)
	if not IsValid(ply) or not IsValid(aim_ent) then return false end
	if ply:GetPos():DistToSqr(aim_ent:GetPos()) > 75 * 75 then return false end
	if aim_ent:IsRagdoll() and IsValid(aim_ent.ply) and aim_ent.ply:Alive() then return true end
	if aim_ent:IsPlayer() then
		local other_angle = aim_ent:EyeAngles()[2]
		local ply_angle = (aim_ent:GetPos() - ply:GetPos()):Angle()[2]
		local ang_diff = math.abs(math.AngleDifference(other_angle, ply_angle))
		if ang_diff < 120 then return true end
	end
	return false
end

function MODE.StartChokingOther(ply, other_ply)
	if not other_ply.organism then return false end
	if ply.Ability_Choke then return false end

	local wasDown = IsValid(other_ply.FakeRagdoll)
	local taped = other_ply:GetNetVar("ducttaped_hands", false) or other_ply:GetNetVar("ducttaped_legs", false)

	ply.Ability_Choke = {
		Victim = other_ply,
		Progress = 0,
		Struggle = 0,
		Pinned = wasDown,
		Taped = taped,
		Weapon = ply:GetActiveWeapon(),
	}
	other_ply.BeingVictimOfChoke = true

	if SERVER then
		if not IsValid(other_ply.FakeRagdoll) then hg.Fake(other_ply) end
		local rag = other_ply.FakeRagdoll
		if IsValid(rag) then
			rag.StrangleLocked = true
			rag._brawler_old_collision = rag._fiberwire_spawn_colgroup or rag:GetCollisionGroup()
			rag:SetCollisionGroup(COLLISION_GROUP_DEBRIS)

			-- Grab the victim by the head the same way Disarm does (hg.SetCarryEnt2): held in front of the
			-- brawler, following their view, hands on the victim. Next tick, once the ragdoll has settled in.
			timer.Simple(0, function()
				if not IsValid(ply) or not IsValid(other_ply) or not other_ply.BeingVictimOfChoke then return end
				local rag2 = other_ply.FakeRagdoll
				if not IsValid(rag2) then return end
				local bon = rag2:LookupBone("ValveBiped.Bip01_Head1")
				local phys = bon and rag2:GetPhysicsObjectNum(rag2:TranslateBoneToPhysBone(bon))
				if not IsValid(phys) then return end
				local eye = ply:EyeAngles()
				hg.SetCarryEnt2(ply, rag2, bon, phys:GetMass(), Vector(-2, 0, 0),
					ply:GetAimVector() * 22 + eye:Up() * 2 + eye:Right() * -3 + ply:GetShootPos(), eye + Angle(-90, 90, 0))
			end)
		end

		hg.SetFreemove(other_ply, false)
		other_ply:ViewPunch(Angle(0, -10, -10))

		net.Start("CHAOS_BeingVictimOfChoke")
			net.WriteBool(true)
		net.Send(other_ply)

		net.Start("CHAOS_ChokingOther")
			net.WriteBool(true)
			net.WriteEntity(ply)
			net.WriteEntity(other_ply)
		net.SendPVS(ply:GetShootPos())
	end
end

function MODE.StopChokingOther(ply)
	local data = ply.Ability_Choke
	if data and IsValid(data.Victim) then
		local victim = data.Victim
		victim.BeingVictimOfChoke = false

		if SERVER then
			-- Let go of the Disarm-style grab.
			if IsValid(ply) and hg.SetCarryEnt2 and IsValid(victim.FakeRagdoll) and ply:GetNetVar("carryent2") == victim.FakeRagdoll then
				hg.SetCarryEnt2(ply)
			end

			local rag = victim.FakeRagdoll
			if IsValid(rag) then
				rag.StrangleLocked = nil
				if rag._brawler_old_collision then
					rag:SetCollisionGroup(rag._brawler_old_collision)
					rag._brawler_old_collision = nil
				end
				if rag._hmcd_choke_sound_name then
					rag:StopSound(rag._hmcd_choke_sound_name)
					rag._hmcd_choke_sound_name = nil
				end
			end
			hg.SetFreemove(victim, true)

			net.Start("CHAOS_BeingVictimOfChoke")
				net.WriteBool(false)
			net.Send(victim)

			net.Start("CHAOS_ChokingOther")
				net.WriteBool(false)
				net.WriteEntity(ply)
			net.SendPVS(ply:GetShootPos())
		end
	end

	ply.Ability_Choke = nil
end

function MODE.ContinueChokingOther(ply)
	local ability_data = ply.Ability_Choke
	local victim = ability_data.Victim

	if IsValid(victim) and victim:Alive() and IsValid(victim.FakeRagdoll) and ply:GetPos():DistToSqr(victim.FakeRagdoll:GetPos()) <= 85 * 85 then
		local rag = victim.FakeRagdoll
		local org = victim.organism
		if org then
			org.choking = true
			org.beingchoked = CurTime()
			org.painadd = (org.painadd or 0) + FrameTime() * BRAWLER_CHOKE_PAIN_RATE
		end

		-- The victim is the one choking: air goes fast (out cold in about 8 s, dead a few seconds after if held on),
		-- and struggling wears them out. The brawler isn't drained at all.
		if org then
			if istable(org.o2) and org.o2[1] then
				org.o2[1] = math.max(org.o2[1] - FrameTime() * BRAWLER_CHOKE_O2_DRAIN, 0)
			end
			if istable(org.stamina) then
				org.stamina.subadd = (org.stamina.subadd or 0) + FrameTime() * BRAWLER_CHOKE_STAMINA_DRAIN
			end
		end

		local t = CurTime()
		if IsValid(rag) and (not rag._hmcd_choke_sound or rag._hmcd_choke_sound < t) then
			local snd = ChokeVictimSounds[math.random(#ChokeVictimSounds)]
			rag:EmitSound(snd, 72, math.Clamp(victim.VoicePitch or 100, 85, 115), 0.9, CHAN_VOICE)
			rag._hmcd_choke_sound_name = snd
			local dur = SoundDuration(snd)
			if dur <= 0 then dur = 2.0 end
			rag._hmcd_choke_sound = t + dur + 0.3
		end

		local escapeMul = 1
		if ability_data.Taped then escapeMul = escapeMul * BRAWLER_CHOKE_TAPED_ESCAPE_MUL end
		if ability_data.Pinned then escapeMul = escapeMul * BRAWLER_CHOKE_PINNED_ESCAPE_MUL end

		if victim:KeyDown(IN_USE) or victim:KeyDown(IN_JUMP) then
			ability_data.Struggle = ability_data.Struggle + FrameTime() * BRAWLER_CHOKE_ESCAPE_RATE * escapeMul
		else
			ability_data.Struggle = math.max(ability_data.Struggle - FrameTime() * BRAWLER_CHOKE_ESCAPE_DECAY, 0)
		end

		ability_data.Progress = math.Clamp(ability_data.Struggle, 0, BRAWLER_CHOKE_ESCAPE_THRESHOLD)

		net.Start("CHAOS_ChokeProgress")
			net.WriteFloat(ability_data.Progress)
		net.Send(ply)

		if ability_data.Struggle >= BRAWLER_CHOKE_ESCAPE_THRESHOLD then
			MODE.StopChokingOther(ply)
		end
	else
		MODE.StopChokingOther(ply)
	end
end
--//

--\\Disarm
function MODE.CanPlayerDisarmOtherPly(ply, other_ply)
	--[[if(other_ply and IsValid(other_ply:GetActiveWeapon()))then
		if(MODE.NoDisarmWeapons[other_ply:GetActiveWeapon():GetClass()])then
			return false
		end
	else
		return false
	end--]]
	
	return true
end

function MODE.CanPlayerDisarmOther(ply, aim_ent)
	if(aim_ent:IsRagdoll())then
		local bone_id = aim_ent:LookupBone("ValveBiped.Bip01_Spine2")
		
		if(bone_id)then
			local bone_matrix = aim_ent:GetBoneMatrix(bone_id)
			
			if(bone_matrix)then
				local pos, ang = bone_matrix:GetTranslation(), bone_matrix:GetAngles()
				local other_normal = ang:Right()
				local ply_normal = pos - ply:GetShootPos()
				local dist_z = math.abs(pos.z - ply:GetShootPos().z)
				
				if(dist_z < 50) then
					ply_normal:Normalize()
					
					local ang_diff = -(math.deg(math.acos(ply_normal:DotProduct(other_normal))) - 180)
					
					if(ang_diff < 90)then
						return 2
					else
						return 1.5
					end
				end
			end
		end
	elseif(aim_ent:IsPlayer())then
		local other_angle = aim_ent:EyeAngles()[2]
		local ply_angle = (aim_ent:GetPos() - ply:GetPos()):Angle()[2] --ply:EyeAngles()[2]
		local ang_diff = math.abs(math.AngleDifference(other_angle, ply_angle))
		
		if(ang_diff < 70)then
			return 2
		else
			return 1.5
		end
	end
	
	return false
end

function MODE.DisarmOther(ply, other_ply, aim_ent)
	if(other_ply:Alive())then
		local weapon = other_ply:GetActiveWeapon()

		if(IsValid(weapon) and !weapon.NoDrop)then
			other_ply:DropWeapon(weapon)
			ply:PickupWeapon(weapon, false)
		end

		hg.LightStunPlayer(other_ply)
		timer.Simple(0,function()
			local rag = hg.GetCurrentCharacter(other_ply)
			if IsValid(rag) and rag ~= other_ply then
				local bon = rag:LookupBone("ValveBiped.Bip01_Head1")
				local physnum = rag:TranslateBoneToPhysBone(bon)
				local phys = rag:GetPhysicsObjectNum(physnum)
				local dist = 25--phys:GetPos():Distance(ply:EyePos())
				
				hg.SetCarryEnt2(ply, rag, bon, phys:GetMass(), Vector(-2,0,0), ply:GetAimVector() * dist + ply:EyeAngles():Up() * 5 + ply:EyeAngles():Right() * -5 + ply:GetShootPos(), ply:EyeAngles() + Angle(-90, 90, 0))
			end
		end)
	end
end

function MODE.StartDisarmingOther(ply, other_ply)
	ply.Ability_Disarm = {
		Victim = other_ply,
		Progress = 0,
	}
	other_ply.BeingVictimOfDisarmament = true
	
	if(SERVER)then
		-- other_ply:ViewPunch(Angle(0, -10, -10))
		
		net.Start("CHAOS_BeingVictimOfDisarmament")
			net.WriteBool(true)
		net.Send(other_ply)
		
		net.Start("CHAOS_DisarmingOther")
			net.WriteBool(true)
			net.WriteEntity(other_ply)
		net.Send(ply)
	end
end

function MODE.StopDisarmingOther(ply)
	if(ply.Ability_Disarm and IsValid(ply.Ability_Disarm.Victim))then
		ply.Ability_Disarm.Victim.BeingVictimOfDisarmament = false
	end
	
	if(SERVER and ply.Ability_Disarm and IsValid(ply.Ability_Disarm.Victim))then
		net.Start("CHAOS_BeingVictimOfDisarmament")
			net.WriteBool(false)
		net.Send(ply.Ability_Disarm.Victim)

		net.Start("CHAOS_DisarmingOther")
			net.WriteBool(false)
		net.Send(ply)
	end
	
	ply.Ability_Disarm = nil
end

function MODE.ContinueDisarmingOther(ply)
	local ability_data = ply.Ability_Disarm
	local victim = ability_data.Victim
	local aim_ent, other_ply, trace = MODE.GetPlayerTraceToOtherVictim(ply, victim, MODE.DisarmReach)
	
	if(IsValid(aim_ent) and (aim_ent:IsPlayer() or aim_ent:IsRagdoll()))then
		local disarm_strength = MODE.CanPlayerDisarmOther(ply, aim_ent)
		
		if(IsValid(victim) and victim:Alive() and disarm_strength and other_ply == victim and MODE.CanPlayerDisarmOtherPly(ply, other_ply))then
			ability_data.Progress = ability_data.Progress + FrameTime() * 250 * disarm_strength
			
			if(ability_data.Progress >= 100)then
				if(SERVER)then
					MODE.DisarmOther(ply, victim, aim_ent)
				end
				
				
				MODE.StopDisarmingOther(ply)
			end
		else
			MODE.StopDisarmingOther(ply)
		end
	else
		MODE.StopDisarmingOther(ply)
	end
end

hook.Add("PlayerSwitchWeapon", "CHAOS_SubRole_Abilities", function(ply)
	if(ply.BeingVictimOfDisarmament)then
		return true
	end
end)
--//
