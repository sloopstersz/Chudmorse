-- From the SCP:SL Micro H.I.D. addon (Kona), loaded by chud_scpsl/sh_microhid.lua for the screen, audio, lights and FX.
local U=1/.0254
local cache={}
local function mat(n)cache[n]=cache[n]or Material("scpslhid/fx/"..n)return cache[n]end
local function vec(p)return Vector(p[1],p[2],p[3])end
local function fade(w)
 local p=w:GetPhase()local t=CurTime()-w:GetPhaseAt()
 if p==4 then return math.Clamp(t/SLHID.NativeFX.grow_time,0,1)end
 if p==2 and w:GetAnimationName()=="shoot_stop"then return 1-math.Clamp(t/SLHID.NativeFX.grow_time,0,1)end
 return 0
end
local function muzzle(w,vm)
 if vm then
  local i=vm:LookupBone("sl_root_main")local m=i and vm:GetBoneMatrix(i)
  if m then return m*(vec(SLHID.NativeFX.muzzle)*SLHID.ViewScale),m end
 else
  local drawable=w:UpdateWorldDrawModel()or w
  local id=drawable:LookupAttachment("muzzle")local a=id>0 and drawable:GetAttachment(id)
  if a then local i=drawable:LookupBone("sl_weapon")return a.Pos,i and drawable:GetBoneMatrix(i)end
 end
end
local function gradient(keys,t)
 for i=2,#keys do
  local a,b=keys[i-1],keys[i]
  if t<=b.time then local f=math.Clamp((t-a.time)/math.max(.00001,b.time-a.time),0,1)local result={}
   for j=1,#a.value do result[j]=Lerp(f,a.value[j],b.value[j])end return result
  end
 end
 return keys[#keys].value
end
local function drawBeam(a,b,width,clock,weight)
 -- PPE's electric arcs use separate large, low-alpha glow children around
 -- the sharp arc. Apply the same local layering without global bloom.
 local dir=(b-a):GetNormalized()local basis=dir:Angle()local paths={}
 for ribbon=1,2 do
  local points={}
  for j=0,18 do
   local t=j/18 local p=LerpVector(t,a,b)
   if j>0 and j<18 then p=p+basis:Right()*math.sin(clock*43+j*7+ribbon)*width*.3+basis:Up()*math.cos(clock*37+j*11+ribbon)*width*.3 end
   points[#points+1]=p
  end
  paths[ribbon]=points
 end
 for _,layer in ipairs({{2.8,Color(100,135,255,65*weight)},{.95,Color(155,180,255,120*weight)}})do
  render.SetMaterial(mat("bloom_beam"))
  for _,points in ipairs(paths)do
   render.StartBeam(#points)
   for j,p in ipairs(points)do render.AddBeam(p,width*layer[1],(j-1)/18,layer[2])end
   render.EndBeam()
  end
 end
 -- Native trail material 374 uses _SrcBlend=One, _DstBlend=One, _Glow=3.
 -- Default Source additive applies base alpha again and erases thin mip lines.
 render.OverrideBlend(true,BLEND_ONE,BLEND_ONE,BLENDFUNC_ADD)
 for ribbon=1,2 do
  render.SetMaterial(mat("trail_"..((math.floor(clock*24)+ribbon*3)%8)))render.StartBeam(19)
  for j=0,18 do
   local t=j/18 local p=paths[ribbon][j+1]
   render.AddBeam(p,width,t,Color(170*weight,190*weight,255*weight,255))
  end
  render.EndBeam()
 end
 render.OverrideBlend(false)
end
function SWEP:DrawElectricity(vm)
 local phase=self:GetPhase()
 local origin,main=muzzle(self,vm)if not origin then return end
 local sceneScale=vm and SLHID.ViewScale or SLHID.WorldFX.scale
 local progress=self:GetWindup()local clock=CurTime()local weight=fade(self)
 local angle=EyeAngles()local right,up=angle:Right(),angle:Up()
 if phase==0 and not self:GetBroken()then return end
 if main and progress>0 then
  for i,arc in ipairs(SLHID.NativeFX.arcs)do
   local f=math.Clamp(progress,0,1)*100 local l=math.floor(f)+1 local rate=Lerp(f-math.floor(f),arc.emission[l],arc.emission[math.min(101,l+1)])
   if rate>0 then
    local pos=main*(vm and vec(arc.point)*sceneScale or vec(SLHID.WorldFX.arcs[i]))local size=arc.size*sceneScale
    render.SetMaterial(mat("bloom_sprite"))
    render.DrawSprite(pos,size*2.8,size*2.8,Color(115,145,255,45*math.Clamp(rate/15,0,1)))
    render.SetMaterial(mat("lightning_"..(math.floor(clock*35+i*3)%25)))
    render.DrawSprite(pos,size,size,Color(148,167,255,255*math.Clamp(rate/15,0,1)))
   end
  end
 end
 if weight>0 then
  local def=SLHID.NativeFX.muzzle_particles local elapsed=math.max(0,clock-self:GetPhaseAt())local last=math.floor(elapsed*def.rate)
  render.SetMaterial(mat("shock"))
  for birth=math.max(0,last-math.ceil(def.life*def.rate)),last do
   local age=elapsed-birth/def.rate
   if age>=0 and age<def.life then
    local f=age/def.life*100 local i=math.floor(f)+1 local native=SLHID.MuzzlePresentation
    local sr=(math.sin(birth*29.19)*33111.71)%1
    -- User-requested muzzle-only Source presentation scale; retain native
    -- size distribution and gradients without changing lights or beam width.
    local size=Lerp(sr,native.size_min_HU,native.size_max_HU)*sceneScale*native.display_scale*Lerp(f-math.floor(f),def.size_curve[i],def.size_curve[math.min(101,i+1)])
    local r=(math.sin(birth*17.13)*43758.5453)%1 local a,b=def.color_min,def.color_max
    local c=gradient(native.color_keys,age/def.life)local alpha=gradient(native.alpha_keys,age/def.life)[1]
    render.DrawSprite(origin,size,size,Color(Lerp(r,a.r,b.r)*255*c[1],Lerp(r,a.g,b.g)*255*c[2],Lerp(r,a.b,b.b)*255*c[3],Lerp(r,a.a,b.a)*255*weight*alpha))
   end
  end
  if vm and main then
   -- Native AimedLaser.Update skips camera aiming in _viewmodelMode=true.
   -- Preserve the authored particle axis in this camera; only world beams aim.
   local mode=self:GetFireMode()local range=(mode==0 and 6 or mode==1 and 10 or 4)*U
   local direction=((main*vec(SLHID.NativeFX.beam_axis))-main:GetTranslation()):GetNormalized()
   local finish=origin+direction*range*sceneScale*SLHID.NativeFX.range_lifetime_ratio*SLHID.NativeFX.beam_speed
   -- Source's viewmodel draw has a separate projection/depth range. Preserve
   -- its pixel coordinates in a bounded camera-space draw, keeping the long
   -- Unity viewmodel particle out of the Source viewmodel far clipping plane.
   local eye,angle=EyePos(),EyeAngles()local owner=self:GetOwner()
   local ratio=math.tan(math.rad(owner:GetFOV())/2)/math.tan(math.rad(self.ViewModelFOV)/2)
   local function projected(p)local d=p-eye return angle:Forward()*d:Dot(angle:Forward())+(angle:Right()*d:Dot(angle:Right())+angle:Up()*d:Dot(angle:Up()))*ratio end
   local a,b=projected(origin),projected(finish)local depthScale=32/math.max(32,a:Length(),b:Length())
   cam.Start3D(eye,angle,owner:GetFOV())
   drawBeam(eye+a*depthScale,eye+b*depthScale,SLHID.NativeFX.trail_width*sceneScale*weight*depthScale,clock,weight)
   cam.End3D()
   self.NativeFXStats={at=clock,phase=phase,width_HU=SLHID.NativeFX.trail_width*weight,range_HU=range,visual_length_HU=origin:Distance(finish),origin=origin,finish=finish,projection="native_viewmodel_axis",source_local_size=true}
  end
 end
 if self:GetBroken()and clock-self:GetBrokenAt()<.4 then
  local t=(clock-self:GetBrokenAt())/.4 render.SetMaterial(mat("glow"))render.DrawSprite(origin,t*4*U*sceneScale,t*4*U*sceneScale,Color(180,200,255,255*(1-t)))
 end
end
function SWEP:DrawDischargeBeam()
 local weight=fade(self)if weight<=0 then return end
 local owner=self:GetOwner()if not IsValid(owner)then return end
 local first=owner==LocalPlayer()and not owner:ShouldDrawLocalPlayer()
 if first then return end
 local origin=muzzle(self,first and owner:GetViewModel()or nil)if not origin then return end
 local rawOrigin=origin
 if first then
  -- Source viewmodel and world use different projection matrices. Convert
  -- the bone point into the world pass before drawing the world-length arc.
  local eye,angle=EyePos(),EyeAngles()local offset=origin-eye
  local ratio=math.tan(math.rad(owner:GetFOV())/2)/math.tan(math.rad(self.ViewModelFOV)/2)
  origin=eye+angle:Forward()*offset:Dot(angle:Forward())+(angle:Right()*offset:Dot(angle:Right())+angle:Up()*offset:Dot(angle:Up()))*ratio
 end
 local mode=self:GetFireMode()local range=(mode==0 and 6 or mode==1 and 10 or 4)*U
 local finish=util.TraceLine({start=owner:GetShootPos(),endpos=owner:GetShootPos()+owner:GetAimVector()*range,filter=function(e)return e~=owner and e~=self and e:GetClass()~="gmod_hands"and not e:IsWeapon()end,mask=MASK_SHOT}).HitPos
 local width=SLHID.NativeFX.trail_width*SLHID.WorldFX.scale*weight
 local clock=CurTime()
 drawBeam(origin,finish,width,clock,weight)
 render.SetMaterial(mat("shock"))render.DrawSprite(finish,width*2,width*2,Color(170,190,255,240*weight))
 self.NativeFXStats={at=clock,phase=self:GetPhase(),width_HU=width,range_HU=range,projection="world_from_viewmodel",origin=rawOrigin,world_origin=origin,finish=finish,first=first,source_local_size=true}
end
function SWEP:UpdateNativeLights()
 local owner=self:GetOwner()if not IsValid(owner)or owner:GetActiveWeapon()~=self then return end
 local first=owner==LocalPlayer()and not owner:ShouldDrawLocalPlayer()
 local vm=first and owner:GetViewModel()or nil
 local origin,main=muzzle(self,vm)if not origin then return end
 local clock=CurTime()local weight=fade(self)local slots={}
 local function illuminate(slot,pos,def,strength)
  if strength<=.001 then return end
  local light=DynamicLight(0x4D480000+self:EntIndex()*8+slot)if not light then return end
  local c=def.color light.pos=pos light.r=c.r*255 light.g=c.g*255 light.b=c.b*255
  local brightness=def.lumens*def.intensity_multiplier/600*strength
  light.brightness=brightness
  light.Size=def.range_HU light.Decay=def.range_HU*8 light.DieTime=clock+.09
  slots[#slots+1]={slot=slot,pos=pos,brightness=brightness,radius=def.range_HU,die=clock+.09,first=first}
 end
 if weight>0 then
  local def=SLHID.LightData.beam local range=(self:GetFireMode()==1 and 10 or self:GetFireMode()==2 and 4 or 6)*U
  local finish=util.TraceLine({start=owner:GetShootPos(),endpos=owner:GetShootPos()+owner:GetAimVector()*range,filter={owner,self},mask=MASK_SHOT}).HitPos
  illuminate(0,origin,def,weight)
  for slot=1,math.min(4,def.max_lights-1)do
   local t=(clock*def.rate*.11+slot/5)%1
   illuminate(slot,LerpVector(t,origin,finish),def,weight*.7)
  end
 elseif self:GetEnergy()>0 and not self:GetBroken()then
  local def=SLHID.LightData.idle local t=clock*def.rate local birth=math.floor(t)
  local flicker=(1-(t-birth))^3*(.35+.65*math.abs(math.sin(birth*17.13+self:EntIndex())))
  local pos=origin
  if first and main then pos=main*vec(def.vm)
  else
   local model=IsValid(self.WorldDrawModel)and self.WorldDrawModel or self
   local id=model:LookupBone("sl_weapon")local m=id and model:GetBoneMatrix(id)
   if m then pos=m*vec(def.world)end
  end
  illuminate(5,pos,def,flicker)
 end
 if self:GetBroken()then
  local age=clock-self:GetBrokenAt()
  for slot,name in ipairs({"burst","broken"})do
   local def=SLHID.LightData[name]local at=slot==1 and 0 or .4
   if age>=at and age<at+def.life then illuminate(5+slot,origin,def,1-(age-at)/def.life)end
  end
 end
 self.NativeLightStats={at=clock,first=first,phase=self:GetPhase(),lights=slots}
end
hook.Add("PreRender","SLHIDNativeLightUpdate",function()
 for _,w in ipairs(ents.FindByClass("weapon_scpslmicrohid"))do w:UpdateNativeLights()end
end)
-- The base gamemode draws c_hands after global PostDrawViewModel hooks and
-- before the weapon callback. The particle camera must not run between the
-- weapon and its hands: its depth mapping would affect the later hand draw.
hook.Remove("PostDrawViewModel","SLHIDViewFX")
function SWEP:PostDrawViewModel(vm)
 self:DrawElectricity(vm)
end
hook.Add("PostDrawTranslucentRenderables","SLHIDWorldFX",function(depth,sky)
 if depth or sky then return end
 for _,w in ipairs(ents.FindByClass("weapon_scpslmicrohid"))do
  local owner=w:GetOwner()
  if IsValid(owner)then
   w:DrawDischargeBeam()
   if owner~=LocalPlayer()or owner:ShouldDrawLocalPlayer()then w:DrawElectricity()end
  end
 end
end)
