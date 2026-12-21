-- Chudmorse: draws silk cocoons and the strands they hang from, plus the prompts for being stuck
-- in one (mash jump) and for cutting someone down (hold use).
EvilCrawler = EvilCrawler or {}
local Web = EvilCrawler.Web

local SCAN_GAP = 0.5
local SILK = Color(232, 230, 220)
local STRAND = Color(240, 238, 230, 200)
local KEY_BG = Color(10, 8, 9, 200)
local BAR_BG = Color(255, 255, 255, 25)
local HELIX_TURNS = 7
local HELIX_STEPS = 56

-- Body segments, head to feet: bone, next bone, radius.
local SEGMENTS = {
	{ "ValveBiped.Bip01_Head1", "ValveBiped.Bip01_Spine2", 8.5 },
	{ "ValveBiped.Bip01_Spine2", "ValveBiped.Bip01_Pelvis", 12.5 },
	{ "ValveBiped.Bip01_Pelvis", "KNEES", 10.5 },
	{ "KNEES", "FEET", 7.5 },
}

local function PickTexture()
	for _, name in ipairs({ "models/props_c17/furniturefabric001a", "models/props_c17/furniturefabric002a" }) do
		local m = Material(name)
		local tex = m and not m:IsError() and m:GetTexture("$basetexture")
		if tex and not tex:IsError() then return tex:GetName() end
	end
	return "vgui/white"
end

local silkMat = CreateMaterial("chud_crawler_silk", "UnlitGeneric", {
	["$basetexture"] = PickTexture(), ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$translucent"] = 1,
})
local strandMat = CreateMaterial("chud_crawler_strand", "UnlitGeneric", {
	["$basetexture"] = "vgui/white", ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$translucent"] = 1, ["$nocull"] = 1,
})

surface.CreateFont("EvilCrawlerWebKey", { font = "Roboto", size = 26, weight = 800 })
surface.CreateFont("EvilCrawlerWebText", { font = "Roboto", size = 18, weight = 600 })

local cocoons, nextScan = {}, 0

local function Scan()
	local now = RealTime()
	if now < nextScan then return end
	nextScan = now + SCAN_GAP
	cocoons = {}
	for _, rag in ipairs(ents.FindByClass("prop_ragdoll")) do
		if rag:GetNW2Float(Web.PROGRESS_VAR, 0) > 0 then cocoons[rag] = true end
	end
end

local function Bone(rag, name)
	if name == "KNEES" or name == "FEET" then
		local l = name == "KNEES" and "ValveBiped.Bip01_L_Calf" or "ValveBiped.Bip01_L_Foot"
		local r = name == "KNEES" and "ValveBiped.Bip01_R_Calf" or "ValveBiped.Bip01_R_Foot"
		local a, b = Bone(rag, l), Bone(rag, r)
		if a and b then return (a + b) * 0.5 end
		return a or b
	end
	local b = rag:LookupBone(name)
	if not b then return end
	local m = rag:GetBoneMatrix(b)
	return m and m:GetTranslation() or rag:GetBonePosition(b)
end

local function Lit(pos, k, alpha)
	local light = render.ComputeLighting(pos, Vector(0, 0, 1)) + render.GetAmbientLightColor() * 0.5
	local l = math.Clamp(math.max(light.x, light.y, light.z) * 1.6, 0.22, 1.1)
	return Color(math.min(255, SILK.r * l), math.min(255, SILK.g * l), math.min(255, SILK.b * l), alpha)
end

local function Blob(a, b, radius, col)
	local dir = b - a
	local len = dir:Length()
	if len < 0.5 then return end
	local m = Matrix()
	m:Translate((a + b) * 0.5)
	m:Rotate(dir:Angle())
	m:Scale(Vector(len * 0.5 + radius * 0.45, radius, radius))
	cam.PushModelMatrix(m)
	render.DrawSphere(vector_origin, 1, 18, 12, col)
	cam.PopModelMatrix()
end

local function DrawCocoon(rag, me)
	local k = rag:GetNW2Float(Web.PROGRESS_VAR, 0)
	if k <= 0 then return end
	local points = {}
	for i, seg in ipairs(SEGMENTS) do
		local a, b = Bone(rag, seg[1]), Bone(rag, seg[2])
		if not (a and b) then return end
		points[i] = { a, b, seg[3] }
	end
	local inside = rag:GetNW2Entity(Web.OWNER_VAR) == me and not me:ShouldDrawLocalPlayer()
	local grow = 0.35 + 0.65 * math.min(1, k * 1.3)
	local alpha = 255 * math.Clamp(k * 1.6, 0, 1)

	render.SetMaterial(silkMat)
	for i, p in ipairs(points) do
		if not (inside and i == 1) then Blob(p[1], p[2], p[3] * grow, Lit((p[1] + p[2]) * 0.5, k, alpha)) end
	end

	-- Silk lines wound round it, more of them the further along it is.
	local head, feet = points[1][1], points[#points][2]
	local axis = feet - head
	local len = axis:Length()
	if len < 1 then return end
	local fwd = axis / len
	local side = fwd:Cross(math.abs(fwd.z) > 0.9 and Vector(1, 0, 0) or Vector(0, 0, 1)):GetNormalized()
	local upv = fwd:Cross(side)
	local steps = math.ceil(HELIX_STEPS * k)
	render.SetMaterial(strandMat)
	local last
	for i = 0, steps do
		local t = i / HELIX_STEPS
		local seg = points[math.min(#points, math.floor(t * #points) + 1)]
		local r = seg[3] * grow + 0.8
		local ang = t * HELIX_TURNS * math.pi * 2 + rag:EntIndex()
		local pos = head + axis * t + (side * math.cos(ang) + upv * math.sin(ang)) * r
		if last then render.DrawBeam(last, pos, 0.7, 0, 1, STRAND) end
		last = pos
	end

	if rag:GetNW2Bool(Web.HUNG_VAR, false) then
		local anchor = rag:GetNW2Vector(Web.ANCHOR_VAR, vector_origin)
		local mid = feet + fwd * 3
		render.DrawBeam(anchor, mid, 1.4, 0, 1, STRAND)
		render.DrawBeam(anchor + side * 1.5, mid - side * 1.5, 0.6, 0, 1, STRAND)
		render.DrawBeam(anchor - side * 1.5, mid + side * 1.5, 0.6, 0, 1, STRAND)
	end
end

hook.Add("PostDrawTranslucentRenderables", "EvilCrawlerWeb", function(depth, skybox)
	if depth or skybox then return end
	Scan()
	if next(cocoons) == nil then return end
	local me = LocalPlayer()
	for rag in pairs(cocoons) do
		if IsValid(rag) and not rag:IsDormant() then DrawCocoon(rag, me) end
	end
end)

local function Prompt(cx, cy, key, text, k)
	local kw, kh = 150, 44
	local x, y = cx - kw * 0.5, cy - kh * 0.5
	draw.RoundedBox(6, x, y, kw, kh, KEY_BG)
	surface.SetDrawColor(SILK)
	surface.DrawOutlinedRect(x, y, kw, kh, 2)
	draw.SimpleText(key:upper(), "EvilCrawlerWebKey", cx, cy, SILK, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	local bw, bh = 220, 6
	local bx, by = cx - bw * 0.5, y + kh + 14
	surface.SetDrawColor(BAR_BG)
	surface.DrawRect(bx, by, bw, bh)
	surface.SetDrawColor(SILK)
	surface.DrawRect(bx, by, bw * math.Clamp(k, 0, 1), bh)
	draw.SimpleText(text, "EvilCrawlerWebText", cx, by + 12, SILK, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
end

hook.Add("HUDPaint", "EvilCrawlerWeb", function()
	local ply = LocalPlayer()
	if not IsValid(ply) then return end
	local rag = Web.Trapped(ply)
	if rag and ply:Alive() then
		local text = "Tear out of the silk"
		local dieAt = rag:GetNW2Float(Web.DIE_VAR, 0)
		if dieAt > 0 then text = text .. string.format("  -  air: %ds", math.max(0, math.ceil(dieAt - CurTime()))) end
		Prompt(ScrW() * 0.5, ScrH() * 0.7, input.LookupBinding("+jump") or "space", text, ply:GetNW2Float(Web.FREE_VAR, 0))
		return
	end
	if not ply:Alive() then return end
	Scan()
	local aimed = Web.Aimed(ply, cocoons)
	if not aimed then return end
	Prompt(ScrW() * 0.5, ScrH() * 0.62, input.LookupBinding("+use") or "e", "Hold to cut down", ply:GetNW2Float(Web.CUT_VAR, 0))
end)

hook.Add("RenderScreenspaceEffects", "EvilCrawlerWeb", function()
	local ply = LocalPlayer()
	local rag = IsValid(ply) and ply:Alive() and Web.Trapped(ply)
	if not rag then return end
	local dieAt, k = rag:GetNW2Float(Web.DIE_VAR, 0), 0
	local air = EvilCrawler.Setting("web_time")
	if dieAt > 0 and air > 0 then k = 1 - math.Clamp((dieAt - CurTime()) / air, 0, 1) end
	DrawColorModify({
		["$pp_colour_addr"] = 0.05, ["$pp_colour_addg"] = 0.05, ["$pp_colour_addb"] = 0.04,
		["$pp_colour_brightness"] = -0.05 - 0.35 * k * k,
		["$pp_colour_contrast"] = 0.85,
		["$pp_colour_colour"] = 0.35 * (1 - k),
		["$pp_colour_mulr"] = 0, ["$pp_colour_mulg"] = 0, ["$pp_colour_mulb"] = 0,
	})
	DrawToyTown(2 + math.floor(4 * k), ScrH() * 0.5)
end)
