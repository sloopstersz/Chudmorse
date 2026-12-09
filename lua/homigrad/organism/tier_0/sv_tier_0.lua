hg.organism = hg.organism or {}
--local Organism = hg.organism
hg.organism.list = hg.organism.list or {}
local hook_Run = hook.Run
function hg.organism.EnsureO2(org)
	if not istable(org) then return end

	local o2 = org.o2
	if istable(o2) then
		if not isnumber(o2.range) then o2.range = 30 end
		if not isnumber(o2.regen) then o2.regen = 4 end
		if not isnumber(o2.k) then o2.k = 0.5 end
		if not isnumber(o2[1]) then o2[1] = o2.range end
		if not isnumber(o2.curregen) then o2.curregen = o2.regen end
		return o2
	end

	o2 = {
		[1] = isnumber(o2) and o2 or 30,
		range = 30,
		regen = 4,
		k = 0.5,
		curregen = 4
	}
	org.o2 = o2
	return o2
end

function hg.organism.Add(ent)
	ent.organism = {
		owner = ent
	}

	local org = ent.organism
	org.owner = ent
	hg.organism.list[ent] = org
	return org
end

function hg.organism.Clear(org)
	if not istable(org) then return end
	hook_Run("Org Clear", org)//.owner.organism_internal)
	if IsValid(org.owner) then org.owner.fullsend = true end
	hg.send_organism(org)
end

function hg.organism.Remove(ent)
	local org = hg.organism.list[ent]
	if org then org.owner = nil end
	hg.organism.list[ent] = nil
end

hook.Add("PlayerInitialSpawn", "homigrad-organism", function(ply) hg.organism.Add(ply) end)
hook.Add("Player Spawn", "homigrad-organism", function(ply) hg.organism.Clear(ply.organism) end)
hook.Add("PlayerDisconnected", "homigrad-organism", function(ply) hg.organism.Remove(ply) end)
hook.Add("PostPlayerDeath", "homigrad-organism", function(ply)
	local ragdoll = ply:GetNWEntity("RagdollDeath")
	
	if not IsValid(ragdoll) then ragdoll = ply.FakeRagdoll end

	if IsValid(ragdoll) then
		local newOrg = hg.organism.Add(ragdoll)
		table.Merge(newOrg, ply.organism)

		hook.Run("RagdollDeath", ply, ragdoll)

		zb.net.list[ragdoll] = zb.net.list[ragdoll] or {}
		table.Merge(zb.net.list[ragdoll], zb.net.list[ply] or {})

		newOrg.alive = false
		newOrg.owner = ragdoll
		ragdoll:CallOnRemove("organism", hg.organism.Remove, ragdoll)
		newOrg.owner.fullsend = true
		hg.send_bareinfo(newOrg)
	end

	hg.organism.Clear(ply.organism)

	hook.Run("PostPostPlayerDeath", ply, ragdoll)
end)

local tickrate = 1 / 10
local CurTime = CurTime
local SysTime = SysTime

-- Chudmorse: every organism on the map used to be worked out in the same tick, ten times a second, bodies and unhurt
-- soldiers included. That was a spike every 0.1 s. Now each one has its own turn:
-- players and anyone who is hurt 10x a second as before, unhurt NPCs 2x, bodies 5x and later 2x.
-- The time that has passed is handed on, so bleeding and healing are as fast as before.
local function Bleeding(org)
	return (org.bleed or 0) > 0 or (org.internalBleed or 0) > 0 or (org.wounds and next(org.wounds) ~= nil) or (org.arterialwounds and next(org.arterialwounds) ~= nil)
end

local function Interval(owner, org)
	if owner:IsPlayer() then return tickrate end
	if owner:IsNPC() then
		if org.npcKnocked or org.otrub or org.fake or (org.pain or 0) > 0.5 or (org.shock or 0) > 0.5 or Bleeding(org) or IsValid(owner.FakeRagdoll) then return tickrate end
		return 0.5
	end
	org.hgBodySince = org.hgBodySince or CurTime()
	if CurTime() - org.hgBodySince < 45 or owner:GetVelocity():LengthSqr() > 400 then return 0.2 end
	return 0.5
end

local function ThinkOrganism(owner, org, dt)
	if not istable(org.o2) then hg.organism.EnsureO2(org) end
	if hg.IsJuggernautHP and hg.IsJuggernautHP(owner) then
		hg.UpdateJuggernautHP(owner, org)
	else
		if ZZUpdateZombieOrganism then ZZUpdateZombieOrganism(owner, org) end
		hook_Run("Org Think", owner, org, dt)
		if ZZUpdateZombieOrganism then ZZUpdateZombieOrganism(owner, org) end
	end
end

local due = {}
timer.Create("homigrad-organism", 0, 0, function()
	local now = CurTime()
	local count = 0

	-- Collected first: people die in here, and their bodies are added to the list.
	for owner, org in pairs(hg.organism.list) do
		if not IsValid(owner) or org.owner ~= owner then
			hg.organism.list[owner] = nil
		elseif not org.godmode then
			local nextThink = org.hgNextThink
			if not nextThink then
				org.hgNextThink = now + math.Rand(0, tickrate) -- spread them out
			elseif nextThink <= now then
				count = count + 1
				due[count] = owner
			end
		end
	end

	for i = 1, count do
		local owner = due[i]
		due[i] = nil
		local org = hg.organism.list[owner]
		if org and IsValid(owner) and org.owner == owner then
			local sysTime = SysTime()
			local dt = org.hgLastThink and math.min(sysTime - org.hgLastThink, 1) * game.GetTimeScale() or tickrate
			org.hgLastThink = sysTime
			-- Keep the rhythm, but do not try to catch up after a hang.
			local interval = Interval(owner, org)
			org.hgNextThink = math.max((org.hgNextThink or now) + interval, now + interval * 0.5)
			-- One broken organism must not stop everybody after it.
			ProtectedCall(function() ThinkOrganism(owner, org, dt) end)
		end
	end
end)

-- Somebody who was left alone until now and gets hit is looked at right away.
hook.Add("PostEntityTakeDamage", "homigrad-organism-wake", function(ent)
	local org = ent.organism
	if org and not ent:IsPlayer() then org.hgNextThink = 0 end
end)

local lastcall = SysTime()
hook.Add("Org Think Call", "homigrad-organism", function(owner, org)
	if not IsValid(owner) or not org or org.owner ~= owner then return end
	local sysTime = SysTime()
	if (sysTime - lastcall) < tickrate then return end
	lastcall = sysTime
	if not istable(org.o2) then hg.organism.EnsureO2(org) end
	if hg.IsJuggernautHP and hg.IsJuggernautHP(owner) then
		hg.UpdateJuggernautHP(owner, org)
	else
		if ZZUpdateZombieOrganism then ZZUpdateZombieOrganism(owner, org) end
	hook_Run("Org Think", owner, org, 0.00001)
        if ZZUpdateZombieOrganism then ZZUpdateZombieOrganism(owner, org) end
	end
end)


hook.Add("Fake", "organism", function(ply, ragdoll)
	ragdoll.organism = ply.organism
	--zb.net.list[ragdoll] = zb.net.list[ply]
end)
