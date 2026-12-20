local MODE = MODE

MODE.name = "zzombies"
MODE.PrintName = "Zombie Survival"
MODE.Description = "Zombies are coming out all over the city. Hold out until the National Guard arrives, then get to the extraction."

-- Length of the riot-style startup screen, in seconds.
MODE.IntroDuration = 7

-- No phases: one clock. The National Guard arrives GuardArrival seconds after the round starts,
-- then the survivors have ExtractionWindow seconds to get out (or, on maps without extraction
-- points, to stay alive until the guard has secured the area).
MODE.GuardArrival = 210 -- 3:30
MODE.ExtractionWindow = 120  -- seconds survivors have to extract once the National Guard are in
MODE.ExtractionRadius = 100  -- size of the extraction zone
MODE.ExtractionHold = 10     -- seconds you have to stay inside the zone to be extracted

-- National Guard arrival.
MODE.GuardMax = 5            -- most players that can be picked
MODE.GuardIntroDuration = 10 -- length of their intro, in seconds
MODE.GuardPreroll = 2        -- their song starts this many seconds before the intro does

-- NPC zombie director.
MODE.ZombieMinDistance = 800      -- never spawn closer than this to a survivor
MODE.ZombieMaxDistance = 4000     -- prefer spots at most this far from the nearest survivor
MODE.ZombieDespawnDistance = 4500 -- zombies this far from everyone for a while are recycled closer
MODE.ZombieBaseCap = 6            -- zombies alive at once: base + per survivor, ramping up over the round
MODE.ZombieCapPerSurvivor = 3
MODE.ZombieSpawnIntervalStart = 4    -- seconds between spawns at the start...
MODE.ZombieSpawnIntervalEnd = 1.25   -- ...and when the National Guard is about to arrive

-- Point groups for the zbattle toolgun.
zb = zb or {}
zb.Points = zb.Points or {}

-- Where survivors can reach extraction once the National Guard is in.
zb.Points.zzombiesextraction = zb.Points.zzombiesextraction or {}
zb.Points.zzombiesextraction.Color = Color(60, 200, 90)
zb.Points.zzombiesextraction.Name = "zzombiesextraction"

-- Where the National Guard arrives.
zb.Points.zzombiesguard = zb.Points.zzombiesguard or {}
zb.Points.zzombiesguard.Color = Color(60, 90, 0)
zb.Points.zzombiesguard.Name = "zzombiesguard"

-- Old supply crate landing points (no longer used, kept so saved maps still load).
zb.Points.zzombiessupply = zb.Points.zzombiessupply or {}
zb.Points.zzombiessupply.Color = Color(230, 160, 45)
zb.Points.zzombiessupply.Name = "zzombiessupply"

-- Where NPC zombies come out. Without any, they use the map's random spawns and navmesh.
zb.Points.zzombiesspawn = zb.Points.zzombiesspawn or {}
zb.Points.zzombiesspawn.Color = Color(190, 30, 30)
zb.Points.zzombiesspawn.Name = "Zombie Spawns"

-- Indoor alternative: these points take priority over helicopter landing points.
zb.Points.zzombiesgroundextraction = zb.Points.zzombiesgroundextraction or {}
zb.Points.zzombiesgroundextraction.Color = Color(70, 220, 180)
zb.Points.zzombiesgroundextraction.Name = "Zombie Ground Extraction"
