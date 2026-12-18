-- From the SCP:SL Micro H.I.D. addon (Kona), loaded by chud_scpsl/sh_microhid.lua for the screen, audio, lights and FX.
local U=1/.0254
local cache={}
local function material(path)cache[path]=cache[path]or Material(path,"smooth")return cache[path]end
local function screenQuad(row,x,y,w,h,u0,v0,u1,v1)
 local b=row.basis local vertices={}
 for _,p in ipairs({{x,y,u0,v0},{x+w,y,u1,v0},{x+w,y+h,u1,v1},{x,y+h,u0,v1}})do
  vertices[#vertices+1]={x=(b[1]+p[1]*b[3]+p[2]*b[5])*1024/535,y=(b[2]+p[1]*b[4]+p[2]*b[6])*256/135,u=p[3],v=p[4]}
 end
 surface.DrawPoly(vertices)
end
function SWEP:ScreenMaterial()
 if self.NativeScreenMaterial then return self.NativeScreenMaterial end
 local id=self:EntIndex()self.NativeScreenRT=GetRenderTargetEx("slhid_screen_"..id,1024,256,RT_SIZE_OFFSCREEN,MATERIAL_RT_DEPTH_SEPARATE,0,CREATERENDERTARGETFLAGS_UNFILTERABLE_OK,IMAGE_FORMAT_RGBA8888)
 self.NativeScreenMaterial=CreateMaterial("SLHIDScreen"..id,"UnlitGeneric",{["$basetexture"]=self.NativeScreenRT:GetName(),["$model"]="1"})
 return self.NativeScreenMaterial
end
function SWEP:BindScreen(ent)
 self:ScreenMaterial()
 for i,n in ipairs(ent:GetMaterials())do if n=="models/kona/scpsl_microhid/screen"then ent:SetSubMaterial(i-1,"!"..self.NativeScreenMaterial:GetName())end end
end
function SWEP:RenderScreen()
 self:ScreenMaterial()local phase=self:GetPhase()local charge=math.Clamp(math.ceil(self:GetEnergy()*100),0,100)local windup=math.Clamp(math.ceil(self:GetWindup()*25),0,25)
 render.PushRenderTarget(self.NativeScreenRT)render.Clear(4,9,5,255,true,true)cam.Start2D()
 for _,row in ipairs(SLHID.ScreenLayout)do
  local name=row.texture local alpha=row.color.a local dynamic=row.dynamic
  if dynamic=="charge"then name="number_"..charge alpha=1
  elseif dynamic=="windup"then name="windup_"..windup alpha=1
  elseif dynamic=="jeff"then
   name="sprite_"..(charge==0 and 5774 or self:GetBroken()and 5781 or phase==3 and CurTime()-self:GetPhaseAt()>6 and 5879 or 5860)alpha=1
  elseif dynamic=="battery"then alpha=charge>row.index*12.5 and 1 or .04
  elseif string.sub(dynamic,1,5)=="phase"then
   local typ=tonumber(string.sub(dynamic,6))local enabled=typ==0 and phase==1 or typ==1 and phase==2 or typ==2 and phase==3 or typ==3 and phase==4 or typ==4 and phase==0 or typ==5 and self:GetBroken()
   local hz=typ==5 and .75 or (typ==0 or typ==1)and 1.5 or 3 local ratio=typ==5 and .5 or .7
   local blink=(CurTime()-self:GetPhaseAt())*hz%1<ratio
   if typ==4 and CurTime()-self:GetPhaseAt()>1 then blink=true end
   alpha=enabled and (blink and 1 or .05)or ((typ==0 or typ==1)and .1 or .025)
  end
  local mat=material("scpslhid/ui/"..name..".png")local w,h=unpack(row.dimensions)local x,y=0,0
  if row.center then
   local tex=mat:GetTexture("$basetexture")local tw,th=tex and tex:Width()or 1,tex and tex:Height()or 1
   x=row.horizontal==4 and x+w-tw or row.horizontal==1 and x or x+w/2-tw/2
   y=row.vertical==1024 and y+h-th or row.vertical==256 and y or y+h/2-th/2 w,h=tw,th
  end
  surface.SetMaterial(mat)surface.SetDrawColor(row.color.r*255,row.color.g*255,row.color.b*255,math.Clamp(alpha,0,1)*255)
  if row.slice then
   local s=row.slice local b=s.border local fx=math.min(1,w/math.max(.00001,b[1]+b[3]))local fy=math.min(1,h/math.max(.00001,b[2]+b[4]))
   local xs={x,x+b[1]*fx,x+w-b[3]*fx,x+w}local ys={y,y+b[2]*fy,y+h-b[4]*fy,y+h}
   local us={0,s.uv[1],1-s.uv[3],1}local vs={0,s.uv[2],1-s.uv[4],1}
   for ix=1,3 do for iy=1,3 do
    if s.fill or ix~=2 or iy~=2 then screenQuad(row,xs[ix],ys[iy],xs[ix+1]-xs[ix],ys[iy+1]-ys[iy],us[ix],vs[iy],us[ix+1],vs[iy+1])end
   end end
  else screenQuad(row,x,y,w,h,0,0,1,1)end
 end
 cam.End2D()render.PopRenderTarget()
end
local clips={ [0]={up=5396,fire=5111,stop=5532,abort=4990},[1]={up=4712,fire=4726,stop=4775,abort=5222},[2]={up=5367,fire=4885,stop=5523,abort=5036}}
function SWEP:StopNativeAudio()
 self.NativeAudioToken=(self.NativeAudioToken or 0)+1
 for _,ch in pairs(self.NativeAudioChannels or {})do if IsValid(ch)then ch:Stop()end end
 self.NativeAudioChannels={}self.NativeAudioPhase=nil
end
function SWEP:PlayNativeChannel(key,id,seek)
 self.NativeAudioChannels=self.NativeAudioChannels or {}local old=self.NativeAudioChannels[key]if IsValid(old)then old:Stop()end
 local token=self.NativeAudioToken or 0 local owner=self:GetOwner()local localOwner=owner==LocalPlayer()
 sound.PlayFile("sound/scpslhid/"..id..".wav",localOwner and "noplay noblock"or "3d mono noplay noblock",function(ch,err,why)
  if not IsValid(ch)then self.NativeAudioError=tostring(err)..":"..tostring(why)return end
  if not IsValid(self)or (self.NativeAudioToken or 0)~=token then ch:Stop()return end
  self.NativeAudioChannels[key]=ch
  if not localOwner then ch:SetPos(self:GetPos())ch:Set3DFadeDistance(self.HIDFadeNear or 600,self.HIDFadeFar or 30000)end
  ch:SetVolume(1)if seek and seek>0 then ch:SetTime(math.min(seek,math.max(0,(SLHID.AudioDuration[tostring(id)]or 0)-.01)))end ch:Play()
 end)
 self.NativeAudioEvents=self.NativeAudioEvents or {}self.NativeAudioEvents[#self.NativeAudioEvents+1]={at=CurTime(),key=key,id=id,seek=seek or 0}
 if #self.NativeAudioEvents>24 then table.remove(self.NativeAudioEvents,1)end
end
function SWEP:UpdateNativeAudio()
 local owner=self:GetOwner()local active=IsValid(owner)and owner:GetActiveWeapon()==self
 if not active then if self.NativeAudioPhase then self:StopNativeAudio()end return end
 local phase=self:GetPhase()local old=self.NativeAudioPhase local mode=self:GetFireMode()local c=clips[mode]or clips[0]
 if phase~=old then
  local elapsed=CurTime()-(self.NativeAudioPhaseAt or CurTime())self.NativeAudioToken=(self.NativeAudioToken or 0)+1
  if phase==1 then self:PlayNativeChannel("up",c.up,math.max(0,CurTime()-self:GetPhaseAt()))
  elseif phase==4 then self:PlayNativeChannel("fire",c.fire,math.max(0,CurTime()-self:GetPhaseAt()))
  elseif phase==2 then
   if old==4 then self:PlayNativeChannel("down",c.stop,0)
   else
    -- Native abort source seeks by elapsed windup; long-charge abort has its own curve.
    local seek
    if mode==1 then seek=elapsed<=1.8 and 2 or elapsed<=2 and Lerp((elapsed-1.8)/.2,2,.5)or Lerp(math.Clamp((elapsed-2)/4.8,0,1),.5,0)
    else seek=elapsed<.3 and Lerp(math.Clamp((elapsed-.1)/.2,0,1),1,.501)or elapsed<1 and Lerp((elapsed-.3)/.7,.501,.3)or Lerp(math.Clamp((elapsed-1)/.5,0,1),.3,0)end
    self:PlayNativeChannel("down",c.abort,seek)
   end
  end
  self.NativeAudioPhase=phase self.NativeAudioPhaseAt=CurTime()
 end
 local dt=math.Clamp(CurTime()-(self.NativeAudioAt or CurTime()),0,.1)self.NativeAudioAt=CurTime()
 for key,ch in pairs(self.NativeAudioChannels or {})do
  if IsValid(ch)then
   local wanted=key=="up"and (phase==1 or phase==3)or key=="fire"and phase==4 or key=="down"and (phase==2 or phase==0)
   ch:SetVolume(math.Approach(ch:GetVolume(),wanted and 1 or 0,dt*4))
   if owner~=LocalPlayer()then ch:SetPos(owner:WorldSpaceCenter())end
   if ch:GetVolume()==0 then ch:Stop()self.NativeAudioChannels[key]=nil end
  end
 end
end
hook.Add("PreRender","SLHIDScreensAudio",function()
 for _,w in ipairs(ents.FindByClass("weapon_scpslmicrohid"))do w:RenderScreen()w:UpdateNativeAudio()end
end)
