-- Manhunt 2 executions, made for Z-City by MiauShow (Workshop 3851877880). Built into Chudmorse for the
-- Professional traitor skillset (sh_chud_professional.lua decides who may use them and with which weapon).
-- Do not run the Workshop version next to this one.

if not CLIENT then return end

local IsValid = IsValid

MH2Z = MH2Z or {}

local on = CreateClientConVar("mh2z_raise", "1", true, false, "The weapon of somebody who holds the execution key goes up in his hand (what you see)", 0, 1)
local up = CreateClientConVar("mh2z_raise_up", "6", true, false, "How high the weapon goes up while the execution key is held (inches, negative = down)", -20, 20)
local tilt = CreateClientConVar("mh2z_raise_tilt", "30", true, false, "How far the weapon tips up (degrees, negative = down)", -90, 90)
local gun = CreateClientConVar("mh2z_raise_gun", "0.5", true, false, "How much of the raise the guns get (0 = the guns stay where they are, 1 = like the melee weapons)", 0, 1)

local KEY = "MH2Z_Raise"
local GOING_UP, GOING_DOWN = 6, 5

function MH2Z.RaiseOf(ply)
	if not IsValid(ply) or not ply.GetNWFloat then
		return 0
	end

	return math.Clamp(ply:GetNWFloat(KEY, 0), 0, 1)
end

local function level(wep, owner)
	local now = RealTime()
	local dt = math.Clamp(now - (wep.mh2z_raise_t or now), 0, 0.1)

	wep.mh2z_raise_t = now

	local want = MH2Z.RaiseOf(owner)
	local cur = wep.mh2z_raise or 0

	if dt > 0 then
		cur = cur + (want - cur) * (1 - math.exp(-dt * (want > cur and GOING_UP or GOING_DOWN)))

		if math.abs(want - cur) < 0.002 then
			cur = want
		end
	end

	wep.mh2z_raise = cur

	return cur
end

function MH2Z.RaisePose(owner, pos, ang, p, scale)
	scale = scale or 1

	if not p or p <= 0 or scale <= 0 then
		return pos, ang
	end

	p = p * p * (3 - 2 * p)

	local eye = owner:EyeAngles()
	local out = Angle(ang.p, ang.y, ang.r)

	out:RotateAroundAxis(eye:Right(), tilt:GetFloat() * p * scale)

	return pos + eye:Up() * (up:GetFloat() * p * scale), out
end

local function pose(wep, pos, ang, scale)
	local owner = wep:GetOwner()

	if not on:GetBool() or not IsValid(owner) or not owner:IsPlayer() then
		return pos, ang
	end

	local p = level(wep, owner)

	if p <= 0 then
		return pos, ang
	end

	local ok, pos2, ang2 = pcall(MH2Z.RaisePose, owner, pos, ang, p, scale)

	if ok and pos2 and ang2 then
		return pos2, ang2
	end

	return pos, ang
end

function MH2Z.RaiseWrap(wep)
	if not IsValid(wep) or wep.MH2Z_RaiseWrapped then
		return false
	end

	-- E is held down while charging, and Z-City lowers a weapon while E is down: not now
	local use = wep.InUse

	if isfunction(use) then
		wep.InUse = function(self, ...)
			local owner = self:GetOwner()

			if IsValid(owner) and owner:IsPlayer() and owner:GetNWBool("ChudProCharge") and not IsValid(owner.FakeRagdoll) then
				return true
			end

			return use(self, ...)
		end
	end

	if isfunction(wep.ModelAnim) then
		local old = wep.ModelAnimAdd

		wep.MH2Z_RaiseWrapped = true

		wep.ModelAnimAdd = function(self, model, pos, ang)
			if old then
				local pos2, ang2 = old(self, model, pos, ang)

				if pos2 and ang2 then
					pos, ang = pos2, ang2
				end
			end

			return pose(self, pos, ang, 1)
		end

		return true
	end

	if isfunction(wep.PosAngChanges) then
		local old = wep.PosAngChanges

		wep.MH2Z_RaiseWrapped = true

		wep.PosAngChanges = function(self, ply, ...)
			local pos, ang = old(self, ply, ...)

			if pos and ang then
				return pose(self, pos, ang, gun:GetFloat())
			end

			return pos, ang
		end

		return true
	end

	return false
end

local nextScan = 0

hook.Add("Think", "mh2z_raise", function()
	local now = RealTime()

	if now < nextScan then
		return
	end

	nextScan = now + 0.1

	if not on:GetBool() then
		return
	end

	for _, ply in ipairs(player.GetAll()) do
		if ply:GetNWBool("ChudProCharge") or MH2Z.RaiseOf(ply) > 0 then
			local wep = ply:GetActiveWeapon()

			if IsValid(wep) then
				MH2Z.RaiseWrap(wep)
			end
		end
	end
end)
