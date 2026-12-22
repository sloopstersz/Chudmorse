-- Manhunt 2 executions, made for Z-City by MiauShow (Workshop 3851877880). Built into Chudmorse for the
-- Professional traitor skillset (sh_chud_professional.lua decides who may use them and with which weapon).
-- Do not run the Workshop version next to this one.

-- The original drew spinning triangles around the victim's head in here. Now the only sign of an execution being charged
-- is the hand that goes up (miaushow_mh2z_raise.lua). The file stays: it takes the place of the Workshop one.

if not CLIENT then return end

MH2Z = MH2Z or {}

function MH2Z.HoldRange()
	local c = GetConVar("chud_prof_range")

	return c and c:GetFloat() or 90
end
