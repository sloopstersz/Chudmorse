-- Chudmorse: the crawling thing wraps the people it catches in silk and hangs them from the ceiling
-- instead of eating them. Shared bits: network names and the on/off switch.
EvilCrawler = EvilCrawler or {}
local Web = EvilCrawler.Web or {}
EvilCrawler.Web = Web

Web.PROGRESS_VAR = "EvilCrawlerWeb"       -- body: 0..1 how wrapped it is
Web.HUNG_VAR = "EvilCrawlerWebHung"       -- body: hanging from a strand
Web.ANCHOR_VAR = "EvilCrawlerWebAnchor"   -- body: where the strand meets the ceiling
Web.OWNER_VAR = "EvilCrawlerWebOwner"     -- body: the player inside, if any
Web.DIE_VAR = "EvilCrawlerWebDie"         -- body: when the air runs out (0 = never)
Web.TRAPPED_VAR = "EvilCrawlerWebbed"     -- player: the cocoon they're stuck in
Web.FREE_VAR = "EvilCrawlerWebFree"       -- player: 0..1 torn out of it
Web.CUT_VAR = "EvilCrawlerWebCut"         -- player: 0..1 cutting someone else down
Web.CUT_TIME = 2.5
Web.CUT_RANGE = 110

function Web.Enabled()
	return EvilCrawler.Setting and EvilCrawler.Setting("web") ~= 0
end

function Web.Trapped(ply)
	local rag = ply:GetNW2Entity(Web.TRAPPED_VAR)
	return IsValid(rag) and rag
end

function Web.Center(rag)
	local b = rag:LookupBone("ValveBiped.Bip01_Spine2") or rag:LookupBone("ValveBiped.Bip01_Pelvis")
	return b and rag:GetBonePosition(b) or rag:WorldSpaceCenter()
end

-- The cocoon someone is aiming at, close enough to cut.
function Web.Aimed(ply, list)
	local eye, aim = ply:EyePos(), ply:GetAimVector()
	local best, bestDot = nil, 0.92
	for rag in pairs(list) do
		if IsValid(rag) and rag:GetNW2Float(Web.PROGRESS_VAR, 0) >= 1 then
			local to = Web.Center(rag) - eye
			local dist = to:Length()
			if dist < Web.CUT_RANGE then
				local dot = aim:Dot(to / math.max(dist, 1))
				if dot > bestDot then best, bestDot = rag, dot end
			end
		end
	end
	return best
end
