-- Chudmorse / Z-City glue for Syhgma's evil entities (server).
-- Z-City puts players into "fake" ragdolls, routes all player damage through its organism system,
-- and dresses bodies through networked appearance vars. These helpers make the evil creatures play
-- nicely with all of that. Everything here is a no-op when the Z-City functions aren't present.

-- The living player whose Z-City fake ragdoll this is (or whose ragdoll this npc_bullseye stands in for).
function Evil.ZLive(ent)
	if not IsValid(ent) then return end
	local ply = ent.ply
	if not (IsValid(ply) and ply:IsPlayer() and ply:Alive()) then return end
	if ent:GetClass() == "npc_bullseye" then
		return IsValid(ply.FakeRagdoll) and ply or nil
	end
	if ply.FakeRagdoll == ent then return ply end
end

-- Stand a ragdolled player back up (forced, instant) so a creature can take hold of the real player.
-- Rate limited so an unconscious player who keeps falling over doesn't get stood up every tick.
function Evil.ZUnfake(ply, always)
	if not (IsValid(ply) and ply:IsPlayer() and ply:Alive()) then return false end
	if not IsValid(ply.FakeRagdoll) then return true end
	if not (istable(hg) and isfunction(hg.FakeUp)) then return false end
	local now = CurTime()
	if not always and (ply.EvilZUnfakeAt or 0) > now then return false end
	ply.EvilZUnfakeAt = now + 3
	hg.FakeUp(ply, true, true)
	return not IsValid(ply.FakeRagdoll)
end

-- Give a body the Z-City clothes/accessories of whoever it came from (a player or one of their ragdolls).
function Evil.ZDress(rag, src)
	if not IsValid(rag) or not IsValid(src) or not istable(src.CurAppearance) then return end
	rag.CurAppearance = table.Copy(src.CurAppearance)
	if isfunction(ApplyAppearanceRagdoll) then
		local ok, err = pcall(ApplyAppearanceRagdoll, rag, src)
		if not ok then ErrorNoHalt("[Evil/Z-City] couldn't dress a body: " .. tostring(err) .. "\n") end
	end
end

-- Z-City works out player injuries by tracing from the damage position. Plain TakeDamage() calls
-- from the creatures carry no position, so the hit would land nowhere. Point it at the chest instead.
local function Evil_(ent)
	if not IsValid(ent) then return false end
	return string.StartWith(ent:GetClass(), "evil_") or ent.EvilBarnacle or IsValid(ent.EvilHitboxOwner)
end

local function Chest(ent)
	local bone = ent:LookupBone("ValveBiped.Bip01_Spine2")
	local m = bone and ent:GetBoneMatrix(bone)
	return m and m:GetTranslation() or ent:WorldSpaceCenter()
end

local function AimDamage(ent, dmg)
	if not ent.organism then return end
	local att, inf = dmg:GetAttacker(), dmg:GetInflictor()
	local from = Evil_(inf) and inf or Evil_(att) and att
	if not from then return end
	local body = ent:IsPlayer() and IsValid(ent.FakeRagdoll) and ent.FakeRagdoll or ent
	local chest = Chest(body)
	local dir = dmg:GetDamageForce()
	if dir:IsZero() then dir = chest - from:WorldSpaceCenter() end
	if dir:IsZero() then dir = -vector_up end
	dir:Normalize()
	-- Start just outside the body so Z-City's organ trace walks into it.
	local pos = dmg:GetDamagePosition()
	if pos:IsZero() or pos:DistToSqr(chest) > 48 * 48 then dmg:SetDamagePosition(chest - dir * 12) end
	if dmg:GetDamageForce():IsZero() then dmg:SetDamageForce(dir * math.max(dmg:GetDamage(), 1) * 50) end
end

-- Has to run before Z-City's own damage hook. ULib only knows HOOK_HIGH once it has loaded, which is
-- after these autorun files, so add it now and again once everything is up.
hook.Add("EntityTakeDamage", "EvilZCityDamage", AimDamage, HOOK_HIGH)
hook.Add("Initialize", "EvilZCityDamage", function()
	hook.Add("EntityTakeDamage", "EvilZCityDamage", AimDamage, HOOK_HIGH)
end)

-- Evil Fungus: a ragdolled-but-alive player is not food. Once they die their body is.
hook.Add("Think", "EvilZCityFungusFood", function()
	local foods = EvilFungus and EvilFungus.Foods
	if not foods then return end
	local now = CurTime()
	if now < (Evil.ZFoodCheck or 0) then return end
	Evil.ZFoodCheck = now + 1
	for ent in pairs(foods) do
		if Evil.ZLive(ent) then foods[ent] = nil end
	end
end)

hook.Add("PostPlayerDeath", "EvilZCityFungusFood", function(ply)
	timer.Simple(0.2, function()
		if not (IsValid(ply) and EvilFungus and EvilFungus.Food and EvilFungus.Foods) then return end
		local rag = ply.RagdollDeath
		if not IsValid(rag) then rag = ply:GetNWEntity("RagdollDeath") end
		if IsValid(rag) and not rag.EvilFungusSleeper and EvilFungus.Food(rag) then EvilFungus.Foods[rag] = true end
	end)
end)
