from test_modules import vm
vm.execute("""
local driver,events
for _,f in ipairs(frames) do
 if f.scripts.OnUpdate and f.scripts.OnEvent then driver=f
 elseif f.scripts.OnEvent then events=f end
end
local writes,bindings=0,0
local key="SHIFT-A"
function GetBindingKey(k)bindings=bindings+1;return key end
local art="texture1"
local reads,counts=0,0
function GetActionTexture(i)reads=reads+1;return art end
function GetActionCooldown(i)return 0,0,1 end
function GetActionCount(i)counts=counts+1;return 1 end
local function tick()
 now=now+.11
 driver.scripts.OnUpdate(driver,.11)
end
SlashCmdList.ECHOLEDGERPANEL("clean")
events.scripts.OnEvent(nil,"UPDATE_BINDINGS")
tick();tick()
local slots=0
for i=1,6 do
 local bar=_G["EchoLedger_bar"..i]
 if not bar.hidden then
  for _,b in ipairs(bar.slots) do
   slots=slots+1
   for _,label in ipairs({b.keyLabel,b.note,b.time,b.countLabel}) do
    local old=label.SetText
    function label:SetText(t)writes=writes+1;old(self,t)end
   end
   function b.icon:SetTexture(t)self.art=t;writes=writes+1 end
   function b.basePlate:SetTexture()writes=writes+1 end
  end
 end
end
assert(slots>0)
bindings=0;reads=0;counts=0
for i=1,100 do tick() end
print("Idle action bars",slots,"slots",writes,"writes",bindings,"binding lookups")
assert(writes==0 and bindings==0)
print("Idle artwork and count requests",reads,counts)
assert(reads>0 and reads<=slots*11 and counts<=slots*11)
local b=EchoLedger_bar1.slots[2]
art="texture2";key="ALT-Q"
events.scripts.OnEvent(nil,"UPDATE_BINDINGS");tick()
assert(b.icon.art==art and b.keyLabel.caption=="AQ",b.keyLabel.caption)
art="texture3";reads=0
for i=1,80 do events.scripts.OnEvent(nil,"ACTIONBAR_SLOT_CHANGED",2) end
for i=1,2 do now=now+.016;driver.scripts.OnUpdate(driver,.016) end
assert(b.icon.art==art and reads<=slots)
art=nil;events.scripts.OnEvent(nil,"ACTIONBAR_SLOT_CHANGED",2)
now=now+.03;driver.scripts.OnUpdate(driver,.03)
assert(b.artwork==nil)
local trace=EchoLedgerArchive().recentFrames
local clock=0
function GetNetStats()return 0,0,48 end
function debugprofilestop()clock=clock+7;return clock end
for i=1,14 do driver.scripts.OnUpdate(driver,10.1) end
driver.scripts.OnUpdate(driver,.016)
driver.scripts.OnUpdate(driver,.09)
assert(#trace.buckets==12)
local prev=trace.buckets[(trace.index+10)%12+1]
assert(prev.ping==48 and prev.low)
assert(trace.buckets[trace.index].over12==2 and trace.buckets[trace.index].over17==1 and trace.buckets[trace.index].over25==1)
local bucket=trace.buckets[trace.index]
assert(bucket.overlap>=1 and bucket.peak==7 and bucket.before==7)
SlashCmdList.ECHOLEDGERPANEL("lag")
SlashCmdList.ECHOLEDGERPANEL("lag last")
local log=EchoLedgerArchive()
assert(#log.lagReports==1 and log.lagEvents[1].reason=="baseline")
function GetCVar(key)return key=="maxFPS" and "180" or "30" end
for i=1,70 do driver.scripts.OnUpdate(driver,1/30) end
assert(log.lagEvents[#log.lagEvents].reason=="steady30")
SlashCmdList.ECHOLEDGERPANEL("lagg")
assert(#log.lagReports==2 and log.lagReports[2].regular==70 and log.lagReports[1].regular==0)
assert(log.lagReports[2].limit==180 and log.lagReports[2].background==30)
for i=1,15 do SlashCmdList.ECHOLEDGERPANEL("lag") end
assert(#log.lagReports==12)
events.scripts.OnEvent(nil,"ACTIONBAR_UPDATE_COOLDOWN")
events.scripts.OnEvent(nil,"ACTIONBAR_UPDATE_COOLDOWN")
driver.scripts.OnUpdate(driver,.06)
local batch=trace.buckets[trace.index]
assert(batch.eventCount==2 and batch.eventPeak==14 and batch.slowEventName=="ACTIONBAR_UPDATE_COOLDOWN")
assert(EchoLedgerEventCost.count==0 and not EchoLedgerEventCost.name)
print("Rolling stall diagnostics passed")
""")
