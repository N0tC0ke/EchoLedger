"""Time the actual nearby() loop in the Lua 5.1 WoW simulator, without unrelated HUD work."""
from time import perf_counter
from statistics import median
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
local bars={}
for _,f in ipairs(frames) do
 if f.plate and f.mask then
  bars[#bars+1]=f
  for _,o in ipairs({f.value,f.level,f.name,f.flag,f.warning,f.cast.spell}) do
   local set=o.SetText
   o.SetText=function(self,s)writes=writes+1;set(self,s)end
  end
 end
end
assert(#bars==40,#bars)
function stress(rounds,combat)
 local archive=EchoLedgerArchive()
 local initial=#archive
 local sum=0
 for pass=1,rounds do
  for i=1,40 do byToken[plates[i].namePlateUnitToken]=nil end
  now=now+.2;scan(now)
  for i=1,40 do byToken[plates[i].namePlateUnitToken]=plates[i] end
  now=now+1;scan(now)
  if combat then
   event("PLAYER_REGEN_DISABLED")
   local source=UnitGUID("player")
   local totem="totem-"..pass.."-"..initial
   send("SPELL_SUMMON",source,nil,0,totem,nil,0,11,"Totem",4)
   for i=1,10 do send("SPELL_DAMAGE",totem,nil,0,"target",nil,0,12,"Searing Bolt",4,20) end
   now=now+2;event("PLAYER_REGEN_ENABLED")
  end
  driver.scripts.OnUpdate(driver,.2)
 end
 for i=initial+1,#archive do sum=sum+#archive[i] end
 collectgarbage("collect");collectgarbage("collect")
 return #frames,collectgarbage("count"),#archive-initial,sum
end
function runCrowd(moving)
 mixed=moving
 writes,animations,scans,reads=0,0,0,0
 for tick=1,100 do
  for frame=1,6 do
   now=now+1/60
   if frame==1 then scan(now) end
   for _,f in ipairs(bars) do
    if f.scripts.OnUpdate then animations=animations+1;f.scripts.OnUpdate(f,1/60) end
   end
  end
 end
 return writes,animations,scans,reads
end
""")
for mode in (False, True):
    results = []
    for _ in range(5):
        begin = perf_counter()
        counts = vm.globals().runCrowd(mode)
        results.append((perf_counter()-begin)*1000)
    print("mixed" if mode else "idle", round(median(results), 2), "ms per simulated 10s; label writes, animation ticks, region scans, aura calls", counts)
    labels, callbacks, scans, aura_reads = counts
    assert 0 < scans < 600 and 0 < aura_reads < 1000
    if mode:
        assert 0 < labels < 1500 and 0 < callbacks < 6000
    else:
        assert labels == callbacks == 0

# Exercise pool reuse as units disappear and reappear, separately from
# retained fight records. Frame count must stabilize after warmup.
warm = vm.globals().stress(60, False)
idle = vm.globals().stress(60, False)
fights = vm.globals().stress(60, True)
assert warm[0] == idle[0] == fights[0]
assert idle[1] - warm[1] < 128 and idle[2] == 0
assert fights[2] == 60 and fights[3] > 0
print("40-nameplate reuse and 60 archived fights passed")
