-- WhatsApp Perfume. Handle with care, or do not.
AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "WhatsApp Perfume"
ENT.Spawnable = false

if CLIENT then
	function ENT:Draw( flags )
		self:DrawModel( flags )
	end
	ENT.DrawTranslucent = ENT.Draw
	ENT.RenderGroup = RENDERGROUP_BOTH
	return
end

function ENT:Initialize()
	self:SetModel( self.Boxed and "models/whatsapp_perfume/box.mdl" or "models/whatsapp_perfume/bottle.mdl" )
	if not self.Boxed then self:SetBodygroup( 1, 10 - ( self.Level or 10 ) ) end
	self:PhysicsInit( SOLID_VPHYSICS )
	self:SetMoveType( MOVETYPE_VPHYSICS )
	self:SetSolid( SOLID_VPHYSICS )
	self:SetCollisionGroup( COLLISION_GROUP_PROJECTILE )
	local p = self:GetPhysicsObject()
	if IsValid( p ) then
		p:SetMass( self.Boxed and 3 or 2 )
		p:Wake()
	end
	self.born = CurTime()
end

local function alive( e )
	if not IsValid( e ) then return false end
	if e:IsPlayer() then return e:Alive() end
	return ( e:IsNPC() or e:IsNextBot() ) and e:Health() > 0
end

function ENT:PhysicsCollide( data )
	if self.hit or self.landed then return end
	self.hit = { ent = data.HitEntity, pos = data.HitPos, vel = data.OurOldVelocity, normal = -data.HitNormal }
	self:NextThink( CurTime() )
end

-- WhatsApp Perfume. Still sealed, still dangerous.
function ENT:Thud()
	local h = self.hit
	self.hit = nil
	self.landed = true
	if alive( h.ent ) then
		local d = DamageInfo()
		d:SetDamage( 5 )
		d:SetDamageType( DMG_CLUB )
		d:SetAttacker( IsValid( self.Thrower ) and self.Thrower or game.GetWorld() )
		d:SetInflictor( self )
		d:SetDamagePosition( h.pos )
		d:SetDamageForce( h.vel * 3 )
		h.ent:TakeDamageInfo( d )
	end
	-- Chudmorse: the box lands as a normal, still-sealed perfume you can pick back up (E)
	local wep = ents.Create( "weapon_whatsapp_perfume" )
	if IsValid( wep ) then
		wep:SetPos( self:GetPos() )
		wep:SetAngles( self:GetAngles() )
		wep:Spawn()
		wep.IsSpawned = true
		local from, to = self:GetPhysicsObject(), wep:GetPhysicsObject()
		if IsValid( from ) and IsValid( to ) then
			to:SetVelocity( from:GetVelocity() * 0.5 )
			to:AddAngleVelocity( from:GetAngleVelocity() * 0.5 )
		end
		self:Remove()
		return
	end
	self:SetOwner( NULL )
	self:SetCollisionGroup( COLLISION_GROUP_NONE )
	SafeRemoveEntityDelayed( self, 60 )
end

function ENT:Think()
	if self.landed then return end
	local now = self:WorldSpaceCenter()
	if not self.hit and self.last then
		local tr = util.TraceHull( { start = self.last, endpos = now, mins = Vector( -5, -5, -5 ), maxs = Vector( 5, 5, 5 ), filter = { self, self:GetOwner() }, mask = MASK_SHOT_HULL } )
		if tr.Hit and alive( tr.Entity ) then
			self.hit = { ent = tr.Entity, pos = tr.HitPos, vel = self:GetVelocity(), normal = tr.HitNormal }
		end
	end
	self.last = now
	if not self.hit and CurTime() > self.born + 8 then
		self.hit = { pos = now, vel = vector_origin, normal = vector_up }
	end
	if self.hit then
		if self.Boxed then
			self:Thud()
			return
		end
		self:Break()
		return
	end
	self:NextThink( CurTime() )
	return true
end

-- WhatsApp Perfume. This message was deleted.
function ENT:Break()
	if self.broken then return end
	self.broken = true
	local h, level = self.hit, self.Level or 10
	local owner = IsValid( self.Thrower ) and self.Thrower or game.GetWorld()
	local normal = h.normal:LengthSqr() > 0 and h.normal or vector_up
	if alive( h.ent ) then
		local d = DamageInfo()
		d:SetDamage( level == 0 and 40 or 30 )
		d:SetDamageType( DMG_CLUB )
		d:SetAttacker( owner )
		d:SetInflictor( self )
		d:SetDamagePosition( h.pos )
		d:SetDamageForce( h.vel * 5 )
		h.ent:TakeDamageInfo( d )
	end
	local at = self:GetPos()
	if level > 0 then
		WAPerfume.Burst( h.pos + normal * 12, self.Thrower )
		util.Decal( "wa_splash", h.pos + normal * 8, h.pos - normal * 8, self )
		if IsValid( h.ent ) then
			local under = util.TraceLine( { start = h.pos + normal * 8, endpos = h.pos - Vector( 0, 0, 120 ), mask = MASK_SOLID_BRUSHONLY } )
			if under.Hit then util.Decal( "wa_splash", under.HitPos + under.HitNormal * 4, under.HitPos - under.HitNormal * 4 ) end
		end
	end
	self:EmitSound( "physics/glass/glass_bottle_break" .. math.random( 1, 2 ) .. ".wav", 80 )
	WAPerfume.Shatter( at, self:GetAngles(), h.vel * 0.06 + normal * 30 )
	net.Start( "wa_break" )
	net.WriteVector( at + normal * 4 )
	net.WriteVector( normal )
	net.WriteBool( level > 0 )
	net.SendPVS( at )
	self:Remove()
end
