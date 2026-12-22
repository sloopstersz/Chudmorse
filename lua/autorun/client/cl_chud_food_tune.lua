-- Dev helper for the food items whose own model is fitted into the pack animation (swap = true in
-- lua/autorun/sh_chud_food.lua). Hold the item and run:
--   chud_food_fit                    prints the held item's id and its current fit correction
--   chud_food_fit_pos x y z          moves our model on the item bone (units, in the bone's space)
--   chud_food_fit_ang p y r          turns it
--   chud_food_fit_scale s            sets its size
--   chud_food_fit_reset              back to the automatic fit
-- Changes only affect your own client. Copy the printed ofs/ang/scale into that item's line in
-- sh_chud_food.lua to keep them. chud_tpik_holdpos / chud_tpik_holdang move the whole animation.

local function heldFood()
	local ply = LocalPlayer()
	local wep = IsValid(ply) and ply:GetActiveWeapon()
	if not IsValid(wep) or not wep.GetFoodData then
		print("[chud_food] hold a food item first")
		return
	end
	local item, set = wep:GetFoodData()
	if not item then print("[chud_food] this item has no data yet") return end
	return wep, item, set
end

local function report(item, set)
	local t = ChudFood.Tune[item.id] or {}
	local ofs = t.ofs or item.ofs or vector_origin
	local ang = t.ang or item.ang or angle_zero
	print(string.format("[chud_food] %s (set %s%s)", item.id, item.set, item.swap and ", our model swapped in" or ", pack model"))
	if not item.swap then print("[chud_food] nothing to fit: this item shows the pack's own model") return end
	local line = string.format("ofs = Vector(%g, %g, %g), ang = Angle(%g, %g, %g)", ofs.x, ofs.y, ofs.z, ang.p, ang.y, ang.r)
	if t.scale or item.scale then line = line .. string.format(", scale = %g", t.scale or item.scale) end
	print("[chud_food] add to its line: " .. line)
end

concommand.Add("chud_food_fit", function()
	local _, item, set = heldFood()
	if item then report(item, set) end
end)

concommand.Add("chud_food_fit_pos", function(_, _, args)
	local _, item, set = heldFood()
	if not item then return end
	ChudFood.Tune[item.id] = ChudFood.Tune[item.id] or {}
	ChudFood.Tune[item.id].ofs = Vector(tonumber(args[1]) or 0, tonumber(args[2]) or 0, tonumber(args[3]) or 0)
	report(item, set)
end)

concommand.Add("chud_food_fit_ang", function(_, _, args)
	local _, item, set = heldFood()
	if not item then return end
	ChudFood.Tune[item.id] = ChudFood.Tune[item.id] or {}
	ChudFood.Tune[item.id].ang = Angle(tonumber(args[1]) or 0, tonumber(args[2]) or 0, tonumber(args[3]) or 0)
	report(item, set)
end)

concommand.Add("chud_food_fit_scale", function(_, _, args)
	local _, item, set = heldFood()
	if not item then return end
	ChudFood.Tune[item.id] = ChudFood.Tune[item.id] or {}
	ChudFood.Tune[item.id].scale = tonumber(args[1])
	report(item, set)
end)

concommand.Add("chud_food_fit_reset", function()
	local _, item, set = heldFood()
	if not item then return end
	ChudFood.Tune[item.id] = nil
	if ChudFood.ClearFitCache then ChudFood.ClearFitCache() end
	report(item, set)
end)
