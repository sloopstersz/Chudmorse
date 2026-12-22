-- Boogie Bomb settings (shared). Other code can change these after load.
BoogieBomb.Config = BoogieBomb.Config or {}
local C = BoogieBomb.Config

-- Blast
C.Radius              = C.Radius              or 300   -- how far it reaches
C.RequireLineOfSight  = (C.RequireLineOfSight == nil) and true or C.RequireLineOfSight -- walls block it
C.FuseMaxTime         = C.FuseMaxTime         or 10    -- goes off by itself after this many seconds

-- Dance
C.DanceAct            = C.DanceAct            or ACT_GMOD_TAUNT_DANCE -- fallback if the ActMod dance isn't found
-- ActMod's "Dance Moves" (Fortnite default dance). ActMod adds its dances to every player model as
-- extra sequences; the bomb looks the sequence up by name on each player. Set C.DanceSequence to an
-- exact sequence name to force one (boogiebomb_findseq <text> in console lists what the model has).
C.DanceSequence       = C.DanceSequence       or nil
C.DanceSeqPatterns    = C.DanceSeqPatterns    or { "dancemoves", "dance_moves", "default_dance", "defaultdance" }
C.DanceDuration       = C.DanceDuration       or 7.45  -- length of the dance music
C.CameraDistance      = C.CameraDistance      or 110   -- third person camera distance while dancing

-- Sounds (relative to sound/)
-- The original track was impact + 0.5s of silence + music, so the music started 2.3s late.
-- Now the impact plays at the blast and dancers get the music on its own, starting at once.
C.SoundImpact         = C.SoundImpact         or "boogiebomb/impact_tight.mp3"
C.SoundDance          = C.SoundDance          or "boogiebomb/dance_music.mp3"
C.SoundLevelImpact    = C.SoundLevelImpact    or 85
C.SoundLevelDance     = C.SoundLevelDance     or 80

-- Model
C.BombModel           = C.BombModel           or "models/boogiebomb/boogiebomb.mdl"

-- Send the sounds/model to clients with resource.AddFile (leave off if clients get them another way)
C.AddResources        = C.AddResources == true
