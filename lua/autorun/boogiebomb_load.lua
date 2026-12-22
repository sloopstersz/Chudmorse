-- Boogie Bomb (by Framboise), ported to Chudmorse / Z-City TPIK.
-- Throw it and everyone caught in the blast is forced to dance until the music ends or they get hit.
BoogieBomb = BoogieBomb or {}

if SERVER then
	AddCSLuaFile("boogiebomb/sh_config.lua")
	AddCSLuaFile("boogiebomb/sh_dance.lua")
	AddCSLuaFile("boogiebomb/cl_dance.lua")
end

include("boogiebomb/sh_config.lua")
include("boogiebomb/sh_dance.lua")

if SERVER then
	include("boogiebomb/sv_dance.lua")
else
	include("boogiebomb/cl_dance.lua")
end
