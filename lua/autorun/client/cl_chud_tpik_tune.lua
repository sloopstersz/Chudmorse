-- Dev helper for lining up TPIK items (pills, vodka, bandage, syringes...).
-- Hold the item and run:
--   chud_tpik_holdpos            prints the current HoldPos / HoldAng
--   chud_tpik_holdpos x y z      moves the item: x = forward, y = right, z = up
--   chud_tpik_holdang p y r      turns it
--   chud_tpik_raise pitch        pills only: how far they tilt up while being taken
--   chud_tpik_check              checks the item's animations against its model's sequences
-- Changes only affect your own client until you copy the printed line into the weapon's file.

local function heldTPIK()
	local ply = LocalPlayer()
	local wep = IsValid(ply) and ply:GetActiveWeapon()
	if not IsValid(wep) or not wep.HoldPos then
		print("[chud_tpik] hold a TPIK item first")
		return
	end
	return wep
end

local function report(wep)
	local p, a = wep.HoldPos, wep.HoldAngIdle or wep.HoldAng or angle_zero
	print(string.format("[chud_tpik] %s\nSWEP.HoldPos = Vector(%g, %g, %g)\nSWEP.HoldAng = Angle(%g, %g, %g)",
		wep:GetClass(), p.x, p.y, p.z, a.p, a.y, a.r))
end

concommand.Add("chud_tpik_holdpos", function(_, _, args)
	local wep = heldTPIK()
	if not wep then return end
	if #args >= 3 then
		wep.HoldPos = Vector(tonumber(args[1]) or 0, tonumber(args[2]) or 0, tonumber(args[3]) or 0)
	end
	report(wep)
end)

concommand.Add("chud_tpik_holdang", function(_, _, args)
	local wep = heldTPIK()
	if not wep then return end
	if #args >= 3 then
		wep.HoldAng = Angle(tonumber(args[1]) or 0, tonumber(args[2]) or 0, tonumber(args[3]) or 0)
		-- items that tilt while in use (pills) build on HoldAngIdle
		if wep.HoldAngIdle then wep.HoldAngIdle = Angle(wep.HoldAng) end
	end
	report(wep)
end)

-- chud_tpik_raise <pitch>   how far pills tilt up while being taken (negative = up), e.g. -22
concommand.Add("chud_tpik_raise", function(_, _, args)
	local wep = heldTPIK()
	if not wep then return end
	if wep.UseRaisePitch == nil then print("[chud_tpik] this item doesn't tilt while in use") return end
	if args[1] then wep.UseRaisePitch = tonumber(args[1]) or wep.UseRaisePitch end
	print(string.format("[chud_tpik] %s\nSWEP.UseRaisePitch = %g", wep:GetClass(), wep.UseRaisePitch))
end)


-- chud_tpik_check   lists the held TPIK item's animations, the model sequence each one names, and
-- whether the model really has it (a missing one silently plays the idle instead), plus what the
-- model is playing right now.
concommand.Add("chud_tpik_check", function()
	local wep = heldTPIK()
	if not wep then return end
	local mdl = wep.worldModel
	if not IsValid(mdl) then print("[chud_tpik] the item has no TPIK model yet") return end
	print(string.format("[chud_tpik] %s, model %s", wep:GetClass(), mdl:GetModel()))
	if wep.WorldModelReal and mdl:GetModel() ~= wep.WorldModelReal then
		print("  (the model is the dropped one right now, so sequence checks may be wrong)")
	end
	local missing = 0
	for name, data in SortedPairs(wep.AnimList or {}) do
		local seq = istable(data) and data[1] or name
		local id = isstring(seq) and mdl:LookupSequence(seq) or -1
		local ok = id and id >= 0
		if not ok then missing = missing + 1 end
		print(string.format("  %-8s -> sequence %-12s %s", tostring(name), tostring(seq),
			ok and string.format("ok (#%d, %.2fs)", id, mdl:SequenceDuration(id)) or "MISSING from this model"))
	end
	print(string.format("  playing now: %s, cycle %.2f (item's animation: %s)",
		tostring(mdl:GetSequenceName(mdl:GetSequence())), mdl:GetCycle(), tostring(wep.anim)))
	if missing > 0 then
		print("  " .. missing .. " animation(s) name a sequence this model doesn't have; those play the idle instead")
	end
end)

-- Held-prop offsets for items that put a model in the hand (newspaper, ballin', brick...):
--   chud_tpik_wpos x y z     SWEP.weaponPos
--   chud_tpik_wang p y r     SWEP.weaponAng
--   chud_tpik_wscale s       SWEP.modelscale
local function reportW(wep)
	local p, a = wep.weaponPos or vector_origin, wep.weaponAng or angle_zero
	print(string.format("[chud_tpik] %s\nSWEP.weaponPos = Vector(%g, %g, %g)\nSWEP.weaponAng = Angle(%g, %g, %g)\nSWEP.modelscale = %g",
		wep:GetClass(), p.x, p.y, p.z, a.p, a.y, a.r, wep.modelscale or 1))
end

concommand.Add("chud_tpik_wpos", function(_, _, args)
	local wep = heldTPIK()
	if not wep then return end
	if #args >= 3 then wep.weaponPos = Vector(tonumber(args[1]) or 0, tonumber(args[2]) or 0, tonumber(args[3]) or 0) end
	reportW(wep)
end)

concommand.Add("chud_tpik_wang", function(_, _, args)
	local wep = heldTPIK()
	if not wep then return end
	if #args >= 3 then wep.weaponAng = Angle(tonumber(args[1]) or 0, tonumber(args[2]) or 0, tonumber(args[3]) or 0) end
	reportW(wep)
end)

concommand.Add("chud_tpik_wscale", function(_, _, args)
	local wep = heldTPIK()
	if not wep then return end
	if args[1] then wep.modelscale = tonumber(args[1]) or wep.modelscale end
	reportW(wep)
end)
