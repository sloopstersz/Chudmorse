-- WhatsApp Perfume. Parfum de luxe conçu pour vous.
-- Chudmorse: rebuilt on weapon_tpik_base. The perfume's own c_perfume.mdl (it has the
-- ValveBiped arm and hand bones) is the TPIK model, so the player's real arms play the
-- draw / unbox / spray / throw animations for everyone, like the molotov and vodka.
if SERVER then AddCSLuaFile() end

local CLASS = "weapon_whatsapp_perfume"
local BOX, BOTTLE = "models/whatsapp_perfume/box.mdl", "models/whatsapp_perfume/bottle.mdl"
local RADIUS, REACH, LIFE = 43, 115, 12
local BURST, BURSTLIFE = 140, 4
local GIBS = { "cap", "nozzle", "glass1", "glass2", "glass3" }
game.AddDecal( "wa_splash", "models/whatsapp_perfume/wa_splat" )
for i, g in ipairs( GIBS ) do
	GIBS[ i ] = "models/whatsapp_perfume/gib_" .. g .. ".mdl"
	util.PrecacheModel( GIBS[ i ] )
end
util.PrecacheModel( "models/whatsapp_perfume/c_perfume.mdl" )

-- WhatsApp Perfume: for him, for her, for the group chat.
SWEP.Base = "weapon_tpik_base"
SWEP.PrintName = "WhatsApp Perfume"
SWEP.Instructions = "LMB - unboxed: spray (hold) / boxed: throw the box\nRMB - boxed: unbox / unboxed: throw the bottle\nR - theme music"
SWEP.Category = "WhatsApp Perfume"
SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Slot = 4
SWEP.SlotPos = 20

SWEP.ViewModel = ""
SWEP.WorldModel = BOX
SWEP.WorldModelReal = "models/whatsapp_perfume/c_perfume.mdl"
SWEP.WorldModelExchange = false
SWEP.HoldType = "slam"
SWEP.WorkWithFake = true
SWEP.DrawCrosshair = false
SWEP.DrawAmmo = false
SWEP.AutoSwitchTo = false
SWEP.AutoSwitchFrom = false

-- The perfume amount is the "Perfume" network var (0-100), not the clip, so Z-City's
-- ammo / inventory code can't empty it.
SWEP.Primary.ClipSize = -1
SWEP.Primary.DefaultClip = -1
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "none"
SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

-- Both hands follow the model (the unbox uses both)
SWEP.setlh = true
SWEP.setrh = true
-- c_ model origin is the camera; same placement as the other c_ TPIK items (molotov)
SWEP.HoldPos = Vector( 2, 0.2, -1.5 )
SWEP.HoldAng = Angle( 0, 0, 0 )
-- No camera bob from the hand moving (the spray loop would shake the screen)
SWEP.ViewBobCamBase = "ValveBiped.Bip01_Spine4"
SWEP.ViewBobCamBone = "ValveBiped.Bip01_Spine4"

if CLIENT then
	SWEP.WepSelectIcon = Material( "vgui/whatsapp_perfume/select.png", "smooth mips" )
	SWEP.IconOverride = "entities/weapon_whatsapp_perfume.png"
	SWEP.BounceWeaponIcon = false
end

-- Sequence lengths from c_perfume.mdl (frames / 30 fps)
SWEP.AnimList = {
	["draw_box"] = { "draw_box", 0.5, false },
	["draw"] = { "draw", 0.467, false },
	["unbox"] = { "unbox", 1, false },
	["idle_box"] = { "idle_box", 3.2, true },
	["idle"] = { "idle", 3.2, true },
	["spray"] = { "spray", 0.533, false },
	["spray_loop"] = { "spray_loop", 0.5, true },
	["spray_out"] = { "spray_out", 0.3, false },
	["throw"] = { "throw", 0.7, false },
	["throw_box"] = { "throw_box", 0.7, false },
}

-- WhatsApp Perfume. Two blue ticks, one unforgettable scent.
function SWEP:SetupDataTables()
	self:NetworkVar( "Bool", 0, "Unboxed" )
	self:NetworkVar( "Bool", 1, "Looping" )
	self:NetworkVar( "Int", 0, "Level" )
	self:NetworkVar( "Int", 1, "Perfume" )
end

function SWEP:Initialize()
	self:SetHold( self.HoldType )
	if SERVER then
		self:SetPerfume( 100 )
		self:SetLevel( 10 )
	end
end

local function levelOf( amount )
	return math.ceil( math.Clamp( amount, 0, 100 ) / 10 )
end

function SWEP:UsePerfume( amount )
	self:SetPerfume( math.max( self:GetPerfume() - amount, 0 ) )
	self:SetLevel( levelOf( self:GetPerfume() ) )
end

function SWEP:Refill()
	self:SetPerfume( 100 )
	self:SetLevel( 10 )
end

function SWEP:Reload()
end

function SWEP:DrawAnim()
	return self:GetUnboxed() and "draw" or "draw_box"
end

function SWEP:IdleAnim()
	return self:GetUnboxed() and "idle" or "idle_box"
end

-- WhatsApp Perfume. Online, and you can tell.
function SWEP:Deploy()
	self:SetHold( self.HoldType )
	if SERVER then
		self.spraying = false
		self.throwing = nil
		self.rWas = true
		self:Then( self:DrawAnim() )
		self:SetNextPrimaryFire( CurTime() + 0.5 )
		self:SetNextSecondaryFire( CurTime() + 0.5 )
	end
	return true
end

function SWEP:OwnerChanged()
	local o = self:GetOwner()
	if IsValid( o ) and o:IsPlayer() then
		self:SetHold( self.HoldType )
		if SERVER and o:GetActiveWeapon() == self then self:Then( self:DrawAnim() ) end
	end
end

if SERVER then
	util.AddNetworkString( "wa_puff" )
	util.AddNetworkString( "wa_break" )
	WAPerfume = WAPerfume or {}

	util.AddNetworkString( "wa_scent" )

	-- Spray clouds hurt nobody. Getting sprayed leaves a scent (little clouds around you)
<<<<<<< HEAD
	-- for SCENT_TIME seconds; the sixth spray makes you puke every PUKE_EVERY seconds
	-- until the scent wears off.
	local SCENT_TIME, PUKE_HITS, PUKE_EVERY = 30, 6, 10
=======
	-- for SCENT_TIME seconds; the tenth spray makes you puke every PUKE_EVERY seconds
	-- until the scent wears off.
	local SCENT_TIME, PUKE_HITS, PUKE_EVERY = 30, 10, 15
>>>>>>> main
	local clouds, scented = {}, {}
	local nextSpray = 0

	local function victim( e )
		if e:IsPlayer() then return e:Alive() and e:GetObserverMode() == OBS_MODE_NONE end
		return ( e:IsNPC() or e:IsNextBot() ) and e:Health() > 0
	end

	local function sendScent( e, untilT )
		net.Start( "wa_scent" )
		net.WriteEntity( e )
		net.WriteFloat( untilT )
		net.Broadcast()
	end

	local function clearScent( e )
		if not scented[ e ] then return end
		scented[ e ] = nil
		if IsValid( e ) then sendScent( e, 0 ) end
	end

	local function puke( e )
		if not e:IsPlayer() then return end
		if hg and hg.organism and hg.organism.Vomit then
			hg.organism.Vomit( e )
		else
			e:EmitSound( "player/pl_pain" .. math.random( 5, 7 ) .. ".wav", 70 )
		end
	end

	-- A new spray (a click, a smashed bottle) gets a new id; each id counts once per person.
	function WAPerfume.NewSpray()
		nextSpray = nextSpray + 1
		return nextSpray
	end

	-- Full dose at once (caught in a smashed bottle's cloud): scented and puking right away.
	function WAPerfume.Soak( e )
		local now = CurTime()
		local s = scented[ e ]
		if not s then
			s = { hits = 0, seen = {} }
			scented[ e ] = s
		end
		s.hits = math.max( s.hits, PUKE_HITS )
		s.untilT = now + SCENT_TIME
		-- tell clients when the time moved on by more than a second (standing in it keeps extending it)
		if s.untilT - ( s.sent or 0 ) > 1 then
			s.sent = s.untilT
			sendScent( e, s.untilT )
		end
		if not s.nextPuke then s.nextPuke = now end
	end

	-- WhatsApp Perfume. You can mute the chat, but not the smell.
	timer.Create( "wa_perfume", 0.25, 0, function()
		local now = CurTime()
		for _, ply in ipairs( player.GetAll() ) do
			if ply:GetNWBool( "wa_music" ) and not ( ply:Alive() and ply:HasWeapon( CLASS ) ) then
				ply:SetNWBool( "wa_music", false )
			end
		end
		for i = #clouds, 1, -1 do
			local c = clouds[ i ]
			if now > c.die then
				table.remove( clouds, i )
			else
				for _, found in ipairs( ents.FindInSphere( c.pos, c.r ) ) do
					-- a knocked-down player is their ragdoll: count it as the player
					local e = found
					if found:IsRagdoll() and hg and hg.RagdollOwner then
						local owner = hg.RagdollOwner( found )
						if IsValid( owner ) and owner:IsPlayer() then e = owner end
					end
					if not victim( e ) or ( not c.burst and e == c.owner ) then continue end
					local gap = found:WorldSpaceCenter() - c.pos
					if gap:Length2D() > c.r or math.abs( gap.z ) > c.r * 0.5 + 40 then continue end
					if c.burst and util.TraceLine( { start = c.pos, endpos = found:WorldSpaceCenter(), mask = MASK_SOLID_BRUSHONLY } ).Hit then continue end
					-- the cloud from a smashed bottle: straight to puking
					if c.burst then
						WAPerfume.Soak( e )
						continue
					end
					local s = scented[ e ]
					if not s then
						s = { hits = 0, seen = {} }
						scented[ e ] = s
					end
					if not s.seen[ c.id ] then
						s.seen[ c.id ] = true
						s.hits = s.hits + 1
						s.untilT = now + SCENT_TIME
						s.sent = s.untilT
						sendScent( e, s.untilT )
						if s.hits >= PUKE_HITS and not s.nextPuke then s.nextPuke = now end
					end
				end
			end
		end
		for e, s in pairs( scented ) do
			if not IsValid( e ) or not victim( e ) or now > s.untilT then
				clearScent( e )
				continue
			end
			if s.nextPuke and now >= s.nextPuke then
				s.nextPuke = now + PUKE_EVERY
				puke( e )
			end
		end
	end )

	-- WhatsApp Perfume, now forwarded to everyone nearby.
	function WAPerfume.Burst( pos, owner )
		clouds[ #clouds + 1 ] = { pos = pos, die = CurTime() + BURSTLIFE, owner = owner, r = BURST, burst = true, id = WAPerfume.NewSpray() }
	end

	hook.Add( "PostCleanupMap", CLASS, function()
		table.Empty( clouds )
		for e in pairs( scented ) do clearScent( e ) end
	end )
	hook.Add( "PostPlayerDeath", CLASS, function( ply )
		clearScent( ply )
		ply:SetNWBool( "wa_music", false )
	end )
	hook.Add( "PlayerSpawn", CLASS, function( ply ) clearScent( ply ) end )

	hook.Add( "PlayerGiveSWEP", CLASS, function( ply, class )
		local w = class == CLASS and ply:GetWeapon( CLASS )
		if IsValid( w ) then w:Refill() end
	end )

	hook.Add( "PlayerCanPickupWeapon", CLASS, function( ply, wep )
		if wep:GetClass() ~= CLASS then return end
		local have = ply:GetWeapon( CLASS )
		if not IsValid( have ) or have == wep then return end
		if have:GetPerfume() < 100 and wep:GetPerfume() > 0 then
			have:Refill()
			ply:EmitSound( "items/ammo_pickup.wav" )
			wep:Remove()
		end
		return false
	end )

	-- Plays a TPIK animation for everyone; after a one-shot one, goes back to idle.
	function SWEP:Then( name )
		self:PlayAnim( name )
		local a = self.AnimList[ name ]
		self.idleAt = ( a and not a[ 3 ] ) and CurTime() + a[ 2 ] or nil
	end

	function SWEP:Patch( name )
		local f = RecipientFilter()
		f:AddAllPlayers()
		local s = CreateSound( self:GetOwner(), "whatsapp_perfume/" .. name, f )
		s:SetSoundLevel( 70 )
		s:Play()
		return s
	end

	local function handsFree( o )
		if not hg then return true end
		if hg.CanUseRightHand and not hg.CanUseRightHand( o ) then return false end
		return true
	end

	-- WhatsApp Perfume. One spray and the whole group is typing.
	function SWEP:Puff( count )
		local o = self:GetOwner()
		local eye, aim = o:GetShootPos(), o:GetAimVector()
		local tr = util.TraceHull( { start = eye, endpos = eye + aim * REACH, mins = Vector( -6, -6, -6 ), maxs = Vector( 6, 6, 6 ), filter = { o, o.FakeRagdoll }, mask = MASK_SOLID_BRUSHONLY } )
		local pos = tr.HitPos
		local fresh = true
		for _, c in ipairs( clouds ) do
			if c.owner == o and not c.burst and c.pos:DistToSqr( pos ) < 24 * 24 then
				c.die = CurTime() + LIFE
				c.id = self.sprayId
				fresh = false
				break
			end
		end
		if fresh then clouds[ #clouds + 1 ] = { pos = pos, die = CurTime() + LIFE, owner = o, r = RADIUS, id = self.sprayId } end
		net.Start( "wa_puff" )
		net.WriteVector( eye + aim * 18 + o:EyeAngles():Right() * 4 - o:EyeAngles():Up() * 4 )
		net.WriteVector( pos )
		net.WriteUInt( count, 6 )
		net.SendPVS( pos )
	end

	function SWEP:StopSpray( tail )
		if not self.spraying then return end
		self.spraying = false
		if self.once then self.once:FadeOut( 0.2 ) self.once = nil end
		if self:GetLooping() then
			self:SetLooping( false )
		end
		if tail and IsValid( self:GetOwner() ) then
			self:GetOwner():EmitSound( "whatsapp_perfume/spray_end.wav", 70 )
			self:Then( "spray_out" )
		end
	end

	function SWEP:StopMusic()
		local o = self:GetOwner()
		if IsValid( o ) and o:IsPlayer() then o:SetNWBool( "wa_music", false ) end
	end

	-- WhatsApp Perfume. Delete for everyone.
	function SWEP:Throw( boxed )
		if self.throwing then return end
		self:StopSpray()
		self.throwing = CurTime() + 0.3
		self.boxed = boxed
		self.thrown = false
		self.idleAt = nil
		self:PlayAnim( boxed and "throw_box" or "throw" )
		local o = self:GetOwner()
		o:SetAnimation( PLAYER_ATTACK1 )
		o:AnimRestartGesture( GESTURE_SLOT_GRENADE, ACT_HL2MP_GESTURE_RANGE_ATTACK_GRENADE, true )
		o:EmitSound( "weapons/slam/throw.wav", 65 )
	end

	function WAPerfume.Shatter( pos, ang, vel )
		for _, m in ipairs( GIBS ) do
			local g = ents.Create( "prop_physics" )
			if not IsValid( g ) then continue end
			g:SetModel( m )
			g:SetPos( pos )
			g:SetAngles( ang )
			g:Spawn()
			g:SetCollisionGroup( COLLISION_GROUP_DEBRIS )
			local p = g:GetPhysicsObject()
			if IsValid( p ) then
				p:SetVelocity( vel + VectorRand() * 35 )
				p:AddAngleVelocity( VectorRand() * 90 )
			end
			g:SetRenderMode( RENDERMODE_TRANSALPHA )
			timer.Simple( 14, function()
				if IsValid( g ) then g:SetRenderFX( kRenderFxFadeFast ) end
			end )
			SafeRemoveEntityDelayed( g, 15 )
		end
	end

	function SWEP:Launch()
		local o = self:GetOwner()
		local eye, ang = o:GetShootPos(), o:EyeAngles()
		local want = eye + ang:Forward() * 20 + ang:Right() * 6 - ang:Up() * 6
		local tr = util.TraceHull( { start = eye, endpos = want, mins = Vector( -4, -4, -4 ), maxs = Vector( 4, 4, 4 ), filter = { o, o.FakeRagdoll }, mask = MASK_SOLID_BRUSHONLY } )
		local e = ents.Create( "wa_thrown" )
		if not IsValid( e ) then return end
		e.Boxed = self.boxed
		if self.boxed then cleanup.Add( o, "props", e ) end
		e.Level = levelOf( self:GetPerfume() )
		e.Thrower = o
		e:SetPos( tr.HitPos - Vector( 0, 0, 4 ) )
		e:SetAngles( Angle( 0, ang.y - 90, 0 ) )
		e:SetOwner( o )
		e:Spawn()
		local p = e:GetPhysicsObject()
		if IsValid( p ) then
			local body = hg and hg.GetCurrentCharacter and hg.GetCurrentCharacter( o ) or o
			p:SetVelocity( ang:Forward() * 950 + Vector( 0, 0, 120 ) + ( IsValid( body ) and body:GetVelocity() or o:GetVelocity() ) )
			p:AddAngleVelocity( VectorRand() * 350 )
		end
	end

	function SWEP:PrimaryAttack()
		if self.throwing or self.spraying then return end
		if not handsFree( self:GetOwner() ) then return end
		if not self:GetUnboxed() then
			self:Throw( true )
			return
		end
		self:SetNextPrimaryFire( CurTime() + 0.45 )
		if self:GetPerfume() <= 0 then
			self:GetOwner():EmitSound( "weapons/pistol/pistol_empty.wav", 60 )
			return
		end
		self:UsePerfume( 5 )
		self.spraying = true
		self.sprayId = WAPerfume.NewSpray()
		self.since = CurTime()
		self.drain = CurTime() + 0.5
		self.puff = CurTime() + 0.3
		self.once = self:Patch( "spray_once.wav" )
		self:Then( "spray" )
		self:GetOwner():SetAnimation( PLAYER_ATTACK1 )
		self:Puff( 26 )
	end

	function SWEP:SecondaryAttack()
		if self.throwing or self.spraying then return end
		if not handsFree( self:GetOwner() ) then return end
		if self:GetUnboxed() then
			self:Throw( false )
			return
		end
		self:SetUnboxed( true )
		self:Then( "unbox" )
		self:SetNextPrimaryFire( CurTime() + 1 )
		self:SetNextSecondaryFire( CurTime() + 1.2 )
		self:GetOwner():EmitSound( "physics/cardboard/cardboard_box_impact_soft2.wav", 60 )
	end

	-- WhatsApp Perfume. Last seen smelling incredible.
	function SWEP:Think()
		local o = self:GetOwner()
		if not IsValid( o ) or not o:IsPlayer() then return end
		self:SetHold( self.HoldType )
		local now = CurTime()
		local level = levelOf( self:GetPerfume() )
		if self:GetLevel() ~= level then self:SetLevel( level ) end
		if self.throwing then
			if now >= self.throwing and not self.thrown then
				self.thrown = true
				self:Launch()
			end
			if now >= self.throwing + 0.3 then
				self:Discard()
			end
			return
		end
		local r = o:KeyDown( IN_RELOAD )
		if r and not self.rWas then
			local on = not o:GetNWBool( "wa_music" )
			o:SetNWFloat( "wa_start", now )
			o:SetNWBool( "wa_music", on )
		end
		self.rWas = r
		if self.spraying then
			if not o:KeyDown( IN_ATTACK ) or ( self:GetPerfume() <= 0 and now > self.since + 0.5 ) then
				self:StopSpray( true )
			else
				if not self:GetLooping() and now > self.since + 0.3 then
					if self.once then self.once:FadeOut( 0.2 ) self.once = nil end
					self:SetLooping( true )
					self:Then( "spray_loop" )
				end
				while self:GetPerfume() > 0 and now >= self.drain do
					self:UsePerfume( 1 )
					self.drain = self.drain + 0.1
				end
				if now >= self.puff and self:GetPerfume() > 0 then
					self.puff = now + 0.15
					self:Puff( 5 )
				end
			end
		end
		if self.idleAt and now >= self.idleAt then
			self.idleAt = nil
			self:PlayAnim( self:IdleAnim() )
		end
	end

	function SWEP:Discard()
		local o = self:GetOwner()
		if not IsValid( o ) then return end
		self.throwing = nil
		o:SetNWBool( "wa_music", false )
		o:StripWeapon( CLASS )
		if o:HasWeapon( "weapon_hands_sh" ) then o:SelectWeapon( "weapon_hands_sh" ) end
	end

	function SWEP:Holster()
		self:StopSpray()
		self.idleAt = nil
		if self.throwing and self.thrown then
			timer.Simple( 0, function()
				if IsValid( self ) then self:Remove() end
			end )
		end
		self.throwing = nil
		return true
	end

	function SWEP:OnRemove()
		self:StopSpray()
		self:StopMusic()
	end

	function SWEP:OnDrop()
		self:StopSpray()
		self:StopMusic()
		self.throwing = nil
		self.idleAt = nil
	end
else
	function SWEP:PrimaryAttack()
	end

	function SWEP:SecondaryAttack()
	end

	function SWEP:Think()
		self:SetHold( self.HoldType )
		-- box or opened bottle for the ragdoll / dropped model
		self.WorldModel = self:GetUnboxed() and BOTTLE or BOX
	end

	function SWEP:Holster()
		return true
	end

	function SWEP:CustomAmmoDisplay()
		return { Draw = false }
	end

	-- The TPIK model drives the arms, but the body's arm IK can't always put the hand exactly
	-- where the model's hand is, so the box / bottle drawn with it floated next to the hand.
	-- Now the TPIK model only steers the hands (its box / bottle / cap bones are hidden) and a
	-- second copy is drawn lined up with the body's real right hand, so it sits in the grip.
	SWEP.HideMeshBones = { "wa_box", "wa_bottle", "wa_cap" }

	-- Same spot the TPIK base puts its model at (weapon_tpik_base DrawWorldModel2)
	local function holdPose( self, owner )
		local tr = hg.eyeTrace( owner, 60 )
		if not tr then return end
		local eye = owner:EyeAngles()
		local pos = tr.StartPos + eye:Forward() * ( self.HoldPos[ 1 ] - 4 ) + eye:Right() * self.HoldPos[ 2 ] + eye:Up() * self.HoldPos[ 3 ]
		local _, ang = LocalToWorld( vector_origin, self.HoldAng or angle_zero, vector_origin, eye )
		local sprint = self.sprintanim or 0
		return LocalToWorld( self.sprint_pos * sprint, self.sprint_ang * sprint, pos, ang )
	end

	local RHAND = "ValveBiped.Bip01_R_Hand"

	-- Liquid level (bodygroup 1 "liquid": 0 = full ... 9 = almost empty, 10 = no liquid)
	function SWEP:DrawWorldModel2()
		local wm = self.worldModel
		if IsValid( wm ) then wm:SetBodygroup( 1, 10 - self:GetLevel() ) end
		weapons.GetStored( "weapon_tpik_base" ).DrawWorldModel2( self )

		local owner = self:GetOwner()
		wm = self.worldModel
		if not IsValid( owner ) or not IsValid( wm ) or wm:GetModel() ~= self.WorldModelReal then return end
		if not owner.shouldTransmit or owner.NotSeen then return end
		local body = hg.GetCurrentCharacter( owner )
		if not IsValid( body ) then return end
		local pos, ang = holdPose( self, owner )
		if not pos then return end

		local wmHand, bodyHand = wm:LookupBone( RHAND ), body:LookupBone( RHAND )
		local wmMat = wmHand and wm:GetBoneMatrix( wmHand )
		local bodyMat = bodyHand and body:GetBoneMatrix( bodyHand )
		if wmMat and bodyMat then
			local lpos, lang = WorldToLocal( pos, ang, wmMat:GetTranslation(), wmMat:GetAngles() )
			pos, ang = LocalToWorld( lpos, lang, bodyMat:GetTranslation(), bodyMat:GetAngles() )
		end

		local prop = self.propModel
		if not IsValid( prop ) then
			prop = ClientsideModel( self.WorldModelReal )
			if not IsValid( prop ) then return end
			prop:SetNoDraw( true )
			self.propModel = prop
			self:CallOnRemove( "wa_remove_prop", function()
				if IsValid( prop ) then prop:Remove() end
			end )
		end
		prop:SetSequence( wm:GetSequence() )
		prop:SetCycle( wm:GetCycle() )
		prop:SetBodygroup( 1, 10 - self:GetLevel() )
		prop:SetRenderOrigin( pos )
		prop:SetRenderAngles( ang )
		prop:InvalidateBoneCache()
		prop:SetupBones()
		prop:DrawModel()
	end

	function SWEP:DrawPostWorldModel()
		local wm = self.worldModel
		if not IsValid( wm ) then return end
		if wm:GetModel() == self.WorldModelReal then
			wm:SetBodygroup( 1, 10 - self:GetLevel() )
		end
	end

	-- Dropped on the ground: show the bottle if it was opened
	function SWEP:DrawWorldModel()
		if IsValid( self:GetOwner() ) then return end
		self.WorldModel = self:GetUnboxed() and BOTTLE or BOX
		self:DrawWorldModel2()
		if IsValid( self.worldModel ) and self:GetUnboxed() then
			self.worldModel:SetBodygroup( 1, 10 - self:GetLevel() )
		end
	end

	function SWEP:OnRemove()
		if IsValid( self.worldModel ) then self.worldModel:Remove() end
		if IsValid( self.propModel ) then self.propModel:Remove() end
	end

	-- A smoke sprite right at the camera fills the whole screen and gets cut off by the nearest wall,
	-- which tints everything behind it green. Fade a puff out as the camera gets inside it.
	local function camFade( pos, size )
		local d = pos:Distance( EyePos() )
		return math.Clamp( ( d - size * 0.6 ) / size, 0, 1 )
	end

	local function fadeNearCamera( p, born, life, alpha, size0, size1 )
		p:SetNextThink( CurTime() )
		p:SetThinkFunction( function( self )
			local f = math.Clamp( ( CurTime() - born ) / life, 0, 1 )
			local a = alpha * ( 1 - f ) * camFade( self:GetPos(), Lerp( f, size0, size1 ) )
			self:SetStartAlpha( a )
			self:SetEndAlpha( a )
			self:SetNextThink( CurTime() )
		end )
	end

	-- WhatsApp Perfume. A fragrance with end-to-end encryption.
	local function smoke( em, from, to, life, alpha, size, speed )
		local p = em:Add( string.format( "particle/smokesprites_00%02d", math.random( 7, 16 ) ), from )
		if not p then return end
		local born, l = CurTime(), math.random( -20, 20 )
		local rise = math.Rand( 0.4, 1.8 )
		p:SetDieTime( life )
		p:SetStartAlpha( alpha )
		p:SetEndAlpha( 0 )
		p:SetStartSize( 2 )
		p:SetEndSize( size )
		p:SetRoll( math.Rand( 0, 6 ) )
		p:SetRollDelta( math.Rand( -0.4, 0.4 ) )
		p:SetColor( 125 + l, 225 + l, 90 + l )
		p:SetNextThink( CurTime() )
		p:SetThinkFunction( function( self )
			local t = CurTime() - born
			local pos = LerpVector( 1 - math.exp( -t * speed ), from, to ) + Vector( 0, 0, rise * t )
			self:SetPos( pos )
			local f = math.Clamp( t / life, 0, 1 )
			local a = alpha * ( 1 - f ) * camFade( pos, Lerp( f, 2, size ) )
			self:SetStartAlpha( a )
			self:SetEndAlpha( a )
			self:SetNextThink( CurTime() )
		end )
	end

	net.Receive( "wa_puff", function()
		local from, to, count = net.ReadVector(), net.ReadVector(), net.ReadUInt( 6 )
		local em = ParticleEmitter( to )
		if not em then return end
		for i = 1, count do
			local off = VectorRand():GetNormalized() * math.Rand( 0, RADIUS - 16 )
			smoke( em, from, to + off, LIFE * math.Rand( 0.75, 1 ), 120, math.Rand( 22, 32 ), math.Rand( 2.5, 5 ) )
		end
		em:Finish()
	end )

	net.Receive( "wa_break", function()
		local pos, normal = net.ReadVector(), net.ReadVector()
		local wet = net.ReadBool()
		if not wet then return end
		local em = ParticleEmitter( pos )
		if not em then return end
		for i = 1, 90 do
			local p = em:Add( "effects/splash" .. math.random( 1, 2 ), pos + VectorRand() * 4 )
			if p then
				local dir = ( VectorRand() + normal * 0.9 ):GetNormalized()
				p:SetVelocity( dir * math.Rand( 80, 300 ) )
				p:SetGravity( Vector( 0, 0, -600 ) )
				p:SetCollide( true )
				p:SetDieTime( math.Rand( 0.6, 1.3 ) )
				p:SetStartAlpha( 230 )
				p:SetEndAlpha( 0 )
				p:SetStartSize( math.Rand( 2, 6 ) )
				p:SetEndSize( 0.5 )
				p:SetRoll( math.Rand( 0, 6 ) )
				p:SetColor( 95, 215, 60 )
				p:SetLighting( false )
			end
		end
		for i = 1, 90 do
			local off = VectorRand()
			off.z = off.z * 0.35
			off = off:GetNormalized() * math.Rand( 15, BURST - 35 )
			local tr = util.TraceLine( { start = pos + normal * 8, endpos = pos + normal * 8 + off, mask = MASK_SOLID_BRUSHONLY } )
			smoke( em, pos, tr.HitPos, BURSTLIFE * math.Rand( 0.8, 1.2 ), 150, math.Rand( 35, 60 ), math.Rand( 3, 6 ) )
		end
		em:Finish()
	end )

	-- Scent: little perfume clouds around someone who got sprayed, until the time runs out.
	local scents = {}
	net.Receive( "wa_scent", function()
		local e, untilT = net.ReadEntity(), net.ReadFloat()
		if not IsValid( e ) then return end
		scents[ e ] = untilT > CurTime() and { untilT = untilT, next = 0 } or nil
	end )

	local function scentPuff( e )
		local body = ( hg and hg.GetCurrentCharacter and e:IsPlayer() and hg.GetCurrentCharacter( e ) ) or e
		if not IsValid( body ) or body:IsDormant() then return end
		local center = body:WorldSpaceCenter()
		local em = ParticleEmitter( center )
		if not em then return end
		for i = 1, 2 do
			local off = VectorRand()
			off.z = 0
			off = off:GetNormalized() * math.Rand( 12, 22 ) + Vector( 0, 0, math.Rand( -28, 8 ) )
			local p = em:Add( string.format( "particle/smokesprites_00%02d", math.random( 7, 16 ) ), center + off )
			if p then
				local l = math.random( -20, 20 )
				p:SetVelocity( VectorRand() * 4 + Vector( 0, 0, math.Rand( 2, 6 ) ) )
				p:SetAirResistance( 20 )
				local life, s0, s1 = math.Rand( 1.8, 2.8 ), math.Rand( 2, 4 ), math.Rand( 8, 13 )
				p:SetDieTime( life )
				p:SetStartAlpha( 70 )
				p:SetEndAlpha( 0 )
				p:SetStartSize( s0 )
				p:SetEndSize( s1 )
				fadeNearCamera( p, CurTime(), life, 70, s0, s1 )
				p:SetRoll( math.Rand( 0, 6 ) )
				p:SetRollDelta( math.Rand( -0.4, 0.4 ) )
				p:SetColor( 125 + l, 225 + l, 90 + l )
			end
		end
		em:Finish()
	end

	hook.Add( "Think", CLASS .. "_scent", function()
		local now = CurTime()
		for e, s in pairs( scents ) do
			if not IsValid( e ) or now > s.untilT or ( e:IsPlayer() and not e:Alive() ) then
				scents[ e ] = nil
			elseif now >= s.next then
				s.next = now + 0.3
				scentPuff( e )
			end
		end
	end )

	-- WhatsApp Perfume. A nine minute voice note for your nose.
	local loops, songs = {}, {}

	hook.Add( "Think", CLASS, function()
		local me = LocalPlayer()
		if not IsValid( me ) then return end
		for _, ply in ipairs( player.GetAll() ) do
			local w = ply:GetActiveWeapon()
			local on = IsValid( w ) and w:GetClass() == CLASS and w:GetLooping()
			if on and not loops[ ply ] then
				local s = CreateSound( ply, "whatsapp_perfume/spray_loop.wav" )
				s:SetSoundLevel( 70 )
				s:Play()
				loops[ ply ] = s
			elseif not on and loops[ ply ] then
				loops[ ply ]:FadeOut( 0.2 )
				loops[ ply ] = nil
			end
			if ply:GetNWBool( "wa_music" ) and not songs[ ply ] then
				local song = { start = ply:GetNWFloat( "wa_start" ) }
				songs[ ply ] = song
				sound.PlayFile( "sound/whatsapp_perfume/theme.mp3", "3d mono noblock noplay", function( ch )
					if not IsValid( ch ) then return end
					if songs[ ply ] ~= song then
						ch:Stop()
						return
					end
					ch:Set3DFadeDistance( 100000, 1000000 )
					ch:SetVolume( 0 )
					ch:EnableLooping( true )
					ch:SetTime( ( CurTime() - song.start ) % math.max( ch:GetLength(), 1 ) )
					ch:Play()
					song.ch = ch
				end )
			end
		end
		for ply, song in pairs( songs ) do
			if not IsValid( ply ) or not ply:GetNWBool( "wa_music" ) or ply:GetNWFloat( "wa_start" ) ~= song.start then
				if IsValid( song.ch ) then song.ch:Stop() end
				songs[ ply ] = nil
			elseif IsValid( song.ch ) then
				local at = ply:EyePos()
				song.ch:SetPos( at )
				local far = math.Clamp( 1 - ( me:EyePos():Distance( at ) - 200 ) / 900, 0, 1 )
				song.ch:SetVolume( ply:IsDormant() and 0 or far * far )
			end
		end
		for ply, s in pairs( loops ) do
			if not IsValid( ply ) then
				s:Stop()
				loops[ ply ] = nil
			end
		end
	end )
end
