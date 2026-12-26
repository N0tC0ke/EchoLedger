"""Native lookup budget and recycled nameplate aura correctness."""
from test_modules import vm

vm.execute("""
local function lookup(fn, key, seen)
 if not fn or seen[fn] then return end
 seen[fn]=true
 for i=1,100 do
  local n,v=debug.getupvalue(fn,i)
  if not n then break end
  if n==key then return v end
  if type(v)=="function" then
   local hit=lookup(v,key,seen)
   if hit then return hit end
  end
 end
end
local driver
for _,f in ipairs(frames) do
 if f.scripts.OnEvent and f.scripts.OnUpdate then driver=f end
end
local ui=assert(lookup(driver.scripts.OnUpdate,"UI",{}))
local scan=assert(lookup(ui.tick,"nearby",{}))
local byToken,plates={},{}
local writes,animations,scans,reads=0,0,0,0
local function art()
 local o={a=1}
 function o:GetAlpha()return self.a end
 function o:SetAlpha(v)self.a=v end
 return o
end
for i=1,40 do
 local u="nameplate"..i
 local p={namePlateUnitToken=u}
 local regions={}
 for j=1,10 do regions[j]=art() end
 function p:IsVisible()return true end
 function p:GetChildren()return regions[1],regions[2] end
 function p:GetRegions()scans=scans+1;return unpack(regions,3) end
 plates[i]=p;byToken[u]=p
end
function C_NamePlate.GetNamePlates()return plates end
function C_NamePlate.GetNamePlateForUnit(u)return byToken[u] end
function UnitExists(u)return byToken[u]~=nil or u=="player" end
function UnitGUID(u)return u end
function UnitName(u)return u end
function UnitCanAttack()return true end
function UnitIsUnit(a,b)return a=="nameplate1" and b=="target" end
function UnitReaction()return 2 end
function UnitIsPlayer()return false end
function UnitLevel()return 22 end
function UnitClassification()return "normal" end
function UnitBuff()reads=reads+1 end
function UnitDebuff()reads=reads+1 end
function UnitChannelInfo()end
local mixed=false
function UnitCastingInfo(u)
 if mixed and u=="nameplate1" then return "Bolt",nil,nil,nil,now*1000,(now+2)*1000,nil,1,false end
end
function UnitHealthMax()return 1000 end
function UnitHealth(u)
 if mixed and #u==10 then return 500+math.floor(now*100)%400 end
 return 1000
end
SlashCmdList.ECHOLEDGERPANEL("clean")
now=now+2;scan(now)
local lookups=0
local resolve=C_NamePlate.GetNamePlateForUnit
function C_NamePlate.GetNamePlateForUnit(u)
 lookups=lookups+1
 return resolve(u)
end
local auraCfg=ui.widgets.plates.cfg
auraCfg.nearby=true;auraCfg.attach=true;auraCfg.weak=false
auraCfg.otherEffects=2;auraCfg.mine=false;auraCfg.watchOnly=false
auraCfg.debuffs=true;auraCfg.timedOnly=false
local tag="old"
function UnitDebuff(u,i)
 if i==1 then return tag,nil,"icon",1,nil,15,now+15,"player",nil,nil,101 end
end
local target
function UnitIsUnit(u,t)return t=="target" and u==target end
now=now+1;scan(now)
local first
for _,b in ipairs(frames) do
 if b.key=="plates" and b.token and b.slots and b.slots[1] then first=first or b end
end
assert(first and first.slots[1].tipName=="old")
local id=first.token
local writes,anchors=0,0
local oldTexture,oldPoint=first.slots[1].icon.SetTexture,first.SetPoint
function first:SetPoint(...) anchors=anchors+1;return oldPoint(self,...) end
local icon=first.slots[1].icon
function icon:SetTexture(...)writes=writes+1;return oldTexture(self,...) end

for i=1,100 do now=now+.10;scan(now) end
print("40 plates, 101 sweeps, native plate lookups",lookups)
assert(lookups==4040,lookups)
assert(writes==0 and anchors==0,"unchanged aura redrawn")
local function replace()
 local unit=id
 function UnitGUID(u)return u==unit and "replacement" or u end
 tag="new"
 now=now+.001;scan(now)
 assert(first.slots[1].tipName=="new","old debuff after GUID change")
end
replace()
local events
for _,frame in ipairs(frames) do
 if frame.scripts.OnEvent and not frame.scripts.OnUpdate then events=frame end
end
events.scripts.OnEvent(nil,"NAME_PLATE_UNIT_REMOVED",id)
assert(first.hidden and not first.token,"orphaned aura after removal")
events.scripts.OnEvent(nil,"NAME_PLATE_UNIT_ADDED",id)
now=now+.01;scan(now)
local seen={}
for _,b in ipairs(frames) do
 if b.key=="plates" and b.token then seen[b.token]=true end
end
for u in pairs(byToken) do if not seen[u] then target=u;break end end
now=now+.01;scan(now)
assert(target and ui.targetPlate==byToken[target],"target missed beyond 12 aura hosts")
local cfg=EchoLedgerArchive().meter.hud.nameplates
cfg.enabled=false
auraCfg.otherEffects=3;auraCfg.buffs=true;auraCfg.goodMax=1
function UnitBuff(u,i)
 if i==1 then return "Expired",nil,"expired",1,nil,10,now-1 end
 if i==2 then return "Fresh",nil,"fresh",1,nil,10,now+9 end
end
now=now+1;scan(now)
assert(first.benefits[1].tipName=="Fresh" and first.auraHost==byToken[first.token])
assert(ui.targetPlate==byToken[target])
auraCfg.nearby=false;scan(now+.1)
assert(first.hidden and not first.nativePlate and not first.auraHost)
""")
