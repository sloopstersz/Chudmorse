-- Everything a client needs for the Professional's choke hold, takedowns and executions. The files are in the content pack;
-- this lets a dedicated server hand out whatever a client does not have from the Workshop yet.
if not SERVER then return end

local DIRS = {
	"models/chudmorse/professional", "materials/chudmorse/pro", "sound/chudmorse/professional",
	"models/fuzyaker/manhunt", "sound/fzk",
	"models/miaushow", "materials/models/miaushow", "sound/miaushow",
	"models/noob_dev2323/gib/l4d", "materials/models/noob_dev2323/gibs/l4d",
	"materials/mh2z",
}
local EXT = { mdl = true, vvd = true, vtx = true, phy = true, ani = true, vmt = true, vtf = true, png = true, wav = true, mp3 = true, ogg = true }

local count = 0
local function add(dir, depth)
	local files, dirs = file.Find(dir .. "/*", "GAME")
	for _, f in ipairs(files or {}) do
		if EXT[string.lower(string.GetExtensionFromFilename(f) or "")] then
			resource.AddSingleFile(dir .. "/" .. f)
			count = count + 1
		end
	end
	if depth >= 5 then return end
	for _, d in ipairs(dirs or {}) do add(dir .. "/" .. d, depth + 1) end
end

for _, dir in ipairs(DIRS) do add(dir, 0) end

for _, f in ipairs((file.Find("materials/entities/weapon_mh2_*.png", "GAME")) or {}) do resource.AddSingleFile("materials/entities/" .. f) end
if file.Exists("particles/zgm3_head_explosion.pcf", "GAME") then resource.AddSingleFile("particles/zgm3_head_explosion.pcf") end

if count == 0 then
	ErrorNoHalt("[Professional] none of the animation files are on this server: update the content pack (chudmorse_content_pack)\n")
end
