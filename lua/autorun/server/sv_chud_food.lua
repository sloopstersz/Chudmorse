-- Admin helpers for the food items (lua/autorun/sh_chud_food.lua):
--   chud_food_list          prints every item id, its pool and its animation set
--   chud_food_give <id>     gives you that item (superadmin), to test each animation
--   chud_food_give all      gives one of each... one at a time: it drops the rest at your feet

concommand.Add("chud_food_list", function(ply)
	if IsValid(ply) and not ply:IsSuperAdmin() then return end
	local lines = {}
	for id, item in SortedPairs(ChudFood.Items) do
		lines[#lines + 1] = string.format("%-14s %-5s %-12s %s%s", id, item.pool, item.set, item.name, item.swap and " (own model)" or "")
	end
	local text = table.concat(lines, "\n")
	if IsValid(ply) then ply:PrintMessage(HUD_PRINTCONSOLE, text) else print(text) end
end)

local function SpawnFood(id, pos)
	local item = ChudFood.Items[id]
	if not item then return end
	local wep = ents.Create(item.pool == "big" and "weapon_bigconsumable" or "weapon_smallconsumable")
	if not IsValid(wep) then return end
	wep.ForceFoodItem = id
	wep:SetPos(pos)
	wep:Spawn()
	return wep
end

concommand.Add("chud_food_give", function(ply, _, args)
	if not IsValid(ply) or not ply:IsSuperAdmin() then return end
	local id = args[1]
	if id == "all" then
		local i = 0
		for itemId in SortedPairs(ChudFood.Items) do
			i = i + 1
			SpawnFood(itemId, ply:GetPos() + Vector(math.cos(i * 0.4) * 40, math.sin(i * 0.4) * 40, 20))
		end
		return
	end
	if not ChudFood.Items[id or ""] then
		ply:PrintMessage(HUD_PRINTCONSOLE, "[chud_food] unknown id, see chud_food_list")
		return
	end
	local wep = SpawnFood(id, ply:GetPos() + Vector(0, 0, 40))
	if IsValid(wep) then
		ply:PickupWeapon(wep)
		ply:SelectWeapon(wep:GetClass())
	end
end)
