-- Manhunt 2 executions, made for Z-City by MiauShow (Workshop 3851877880). Built into Chudmorse for the
-- Professional traitor skillset (sh_chud_professional.lua decides who may use them and with which weapon).
-- Do not run the Workshop version next to this one.

if not CLIENT then return end

local IsValid, CurTime = IsValid, CurTime

local tpik = CreateClientConVar("mh2z_tpik", "1", true, false, "Hide the Z-City hands (TPIK) while an execution plays")
local fov = CreateClientConVar("mh2z_fov", "100", true, false, "Field of view while your own execution plays (0 = leave it alone)")

MH2Z = MH2Z or {}

local function inScene(ply)
	return IsValid(ply) and ply:GetNWFloat("MH2Z_Kill", 0) > CurTime()
end

local black, blackfor = 0, 0

net.Receive("mh2z_black", function()
	blackfor = math.Clamp(net.ReadFloat(), 0.5, 20)
	black = CurTime() + blackfor
end)

hook.Add("HUDPaint", "mh2z_black", function()
	local left = black - CurTime()

	if left <= 0 then
		return
	end

	local a = math.min((blackfor - left) / 0.15, 1) * 255

	if left < 0.5 then
		a = a * (left / 0.5)
	end

	surface.SetDrawColor(0, 0, 0, a)
	surface.DrawRect(0, 0, ScrW(), ScrH())
end)

hook.Add("CreateMove", "mh2z_lock", function(cmd)
	if inScene(LocalPlayer()) then
		cmd:ClearButtons()
		cmd:ClearMovement()
	end
end)

local function mine(ply)
	return tpik:GetBool() and inScene(ply)
end

local TPIKFN

local function wrapShouldTPIK()
	local cur = istable(hg) and hg.ShouldTPIK

	if not isfunction(cur) or cur == TPIKFN then
		return
	end

	local orig = cur

	hg.MH2Z_TPIK = orig

	local function wrapper(ply)
		if mine(ply) then
			ply.cachedval = false
			ply.cachedtpik = CurTime() + 0.1
			ply.MH2Z_WasOff = true

			return false
		end

		if IsValid(ply) and ply.MH2Z_WasOff then
			ply.MH2Z_WasOff = nil
			ply.cachedtpik = 0
		end

		return orig(ply)
	end

	TPIKFN = wrapper
	hg.ShouldTPIK = wrapper
end

hook.Add("InitPostEntity", "mh2z_tpik", wrapShouldTPIK)

local myfov

hook.Add("Think", "mh2z_fov", function()
	local ply = LocalPlayer()

	if not IsValid(ply) then
		return
	end

	local hg_fov = GetConVar("hg_fov")

	if not hg_fov or fov:GetInt() <= 0 then
		return
	end

	local on = inScene(ply)

	if on and not myfov then
		myfov = hg_fov:GetInt()
		RunConsoleCommand("hg_fov", math.Clamp(fov:GetInt(), 75, 130))
	elseif not on and myfov then
		RunConsoleCommand("hg_fov", myfov)
		myfov = nil
	end
end)

local WRAP = { "DrawWorldModel", "DrawWorldModelTranslucent", "DrawWorldModel2", "DrawLaser" }
local MODELS = { "worldModel", "worldModel2" }

function MH2Z.HideWeapon(wep)
	if wep.MH2Z_Hidden then
		return
	end

	local saved = { own = {} }
	wep.MH2Z_Hidden = saved

	for _, name in ipairs(WRAP) do
		saved.own[name] = wep[name]
		wep[name] = function() end
	end

	local pose = wep.SetHandPos

	saved.own.SetHandPos = pose

	if isfunction(pose) then
		wep.SetHandPos = function(self, ...)
			if tpik:GetBool() then
				return
			end

			return pose(self, ...)
		end
	end

	for _, name in ipairs(MODELS) do
		local wm = wep[name]

		if IsValid(wm) and wm.SetNoDraw then
			wm:SetNoDraw(true)
		end
	end
end

function MH2Z.ShowWeapon(wep)
	local saved = wep.MH2Z_Hidden

	if not saved then
		return
	end

	wep.MH2Z_Hidden = nil

	for _, name in ipairs(WRAP) do
		wep[name] = saved.own[name]
	end

	wep.SetHandPos = saved.own.SetHandPos

end

-- Every wrapper put around a Z-City function is remembered, so nothing is ever wrapped twice.
MH2Z.Wrappers = MH2Z.Wrappers or {}

local function guard(name, instead)
	local cur = istable(hg) and hg[name]

	if not isfunction(cur) or MH2Z.Wrappers[cur] then
		return
	end

	local orig = cur

	local function wrapper(...)
		if instead(orig, ...) then
			return
		end

		return orig(...)
	end

	MH2Z.Wrappers[wrapper] = true
	hg[name] = wrapper
end

local function wrapZCity()
	wrapShouldTPIK()

	-- called for every player and ragdoll right after its bones are set up: the place to pose people and draw what they hold
	guard("MainTPIKFunction", function(_, ent, ply, wep)
		if ChudPro and ChudPro.PoseBody and ChudPro.PoseBody(ent, ply) then
			return true
		end

		if IsValid(ply) and inScene(ply) then
			if ChudPro and ChudPro.DrawHeld then
				ChudPro.DrawHeld(ent, ply, wep)
			end

			return mine(ply)
		end
	end)

	-- the weapon in the hand is drawn by ChudPro.DrawHeld, the ones on the back stay
	guard("RenderWeapons", function(_, ent, owner)
		if not IsValid(owner) or not inScene(owner) then
			return
		end

		local active = owner:GetActiveWeapon()

		for _, w in ipairs(owner:GetWeapons()) do
			if w ~= active and w.ishgweapon and isfunction(hg.DrawWorldModel) then
				hg.DrawWorldModel(w)
			end
		end

		return true
	end)

	guard("DrawWorldModel", function(_, wep)
		local owner = IsValid(wep) and wep.GetOwner and wep:GetOwner()

		return IsValid(owner) and inScene(owner) and owner.GetActiveWeapon and owner:GetActiveWeapon() == wep
	end)
end

local nextWrap = 0

hook.Add("InitPostEntity", "mh2z_wrap", wrapZCity)

hook.Add("Think", "mh2z_hide", function()
	local now = CurTime()

	if now >= nextWrap then
		nextWrap = now + 1
		wrapZCity()
	end

	for _, ply in ipairs(player.GetAll()) do
		local wep = ply:GetActiveWeapon()

		if IsValid(wep) then
			if inScene(ply) then
				MH2Z.HideWeapon(wep)
			elseif wep.MH2Z_Hidden then
				MH2Z.ShowWeapon(wep)
			end
		end
	end
end)
