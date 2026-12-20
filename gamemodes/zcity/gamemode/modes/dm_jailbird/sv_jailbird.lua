local MODE = MODE

MODE.Chance = 0.01

function MODE:RoundStart()
	for _, ply in player.Iterator() do
		if not ply:Alive() then continue end
		ply:SetSuppressPickupNotices(true)
		ply.noSound = true

		local handsClass = hg.GetHandsWeaponClass and hg.GetHandsWeaponClass(ply) or "weapon_hands_sh"
		ply:Give(handsClass)

		local jailbird = ply:Give("weapon_jailbird")
		if IsValid(jailbird) then
			jailbird.InfiniteDurability = true
			if jailbird.SetDurability then jailbird:SetDurability(jailbird.MaxDurability or 10) end
		end

		ply:SelectWeapon(handsClass)

		local this = ply
		timer.Simple(0.1, function() if IsValid(this) then this.noSound = false end end)
		ply:SetSuppressPickupNotices(false)
		zb.GiveRole(ply, "Jailbird Fighter", Color(190,15,15))
		ply:SetNetVar("CurPluv", "pluvboss")
	end
end
