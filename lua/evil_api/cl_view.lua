local views = {}

-- First view any active evil camera wants (used by the Z-City glue in cl_zcity.lua).
function Evil.ActiveView(ply, origin, angles, fov, znear, zfar)
	for _, v in pairs(views) do
		if v.on then
			local ok, view = pcall(v.calc, ply, origin, angles, fov, znear, zfar)
			if ok and istable(view) then return view end
		end
	end
end

function Evil.View(name, active, calc, stop)
	hook.Remove("CalcView", name)
	views[name] = { active = active, calc = calc, stop = stop, on = false }
end

hook.Add("Think", "EvilView", function()
	local ply = LocalPlayer()
	if not IsValid(ply) then return end
	for name, v in pairs(views) do
		local on = v.active(ply) and true or false
		if on ~= v.on then
			v.on = on
			if on then
				hook.Add("CalcView", name, v.calc)
			else
				hook.Remove("CalcView", name)
				if v.stop then v.stop() end
			end
		end
	end
end)
