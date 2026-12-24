"""Class collisions, short fights, display thresholds and lossless history."""
from test_panels import vm

vm.execute("""
local seen,shared={},{}
local count,overlaps=0,0
for key,id in pairs(EchoLedgerPositions) do
 local class,tree,row,col=key:match("^(%u+):(.+):(%d+):(%d+)$")
 local def=EchoLedgerTalents[id]
 assert(class==def[1] and tonumber(row)==def[2] and tonumber(col)==def[3])
 assert(EchoLedgerTalentID(class,tree,tonumber(row),tonumber(col),nil)==id)
 assert(not seen[id]);seen[id]=true;count=count+1
 local short=tree..":"..row..":"..col
 if shared[short] then overlaps=overlaps+1 end
 shared[short]=true
end
assert(count==850 and overlaps==97)
assert(EchoLedgerTalentID("SHAMAN","Unknown",1,2,"talent:564:1")==564)
assert(not EchoLedgerTalentID("ROGUE","Restoration",1,2))

local function click(b)b.scripts.OnClick(b,"LeftButton") end
event("PLAYER_REGEN_ENABLED")
local m=EchoLedgerMeter
local log=EchoLedgerArchive()
log.meter.overall=false
log.meter.meter.hidden=false
event("PLAYER_REGEN_DISABLED")
send("SPELL_DAMAGE","me","Player",0,"enemy","Enemy",0,10,"Lightning Bolt",8,130,30,8,0,0,0,false)
send("SPELL_HEAL","me",nil,0,"me",nil,0,33,"Healing Wave",8,100,25)
send("SWING_DAMAGE","boss","boss",0,"me",nil,0,180,0,1,6,20,10,false)
assert(EchoLedgerHUDValues()==0)
now=now+.0625
assert(EchoLedgerHUDValues()==1600)
now=now+.1875
local d,h,t=EchoLedgerHUDValues()
assert(d==400 and h==300 and t==720)
event("PLAYER_REGEN_ENABLED")
click(m.tabs[1])
assert(m.summary.caption:find("400 DPS") and m.summary.caption:find("250ms"),m.summary.caption)
click(m.tabs[2]);assert(m.summary.caption:find("300 HPS"))
click(m.report)
local line=EchoLedgerCombatReport.full.line
assert(line:find("400 DPS") and line:find("300 HPS") and line:find("250ms"),line)
event("PLAYER_REGEN_DISABLED")
send("SPELL_DAMAGE","me","Player",0,"enemy","Enemy",0,10,"Lightning Bolt",8,999999)
now=now+1;event("PLAYER_REGEN_ENABLED");click(m.tabs[1])
assert(m.summary.caption:find("1.00m DPS",1,true),m.summary.caption)

local function raw(i)
 return "profile:1700000000:"..(i+5)..":SHAMAN:20::0,250,10,1,0~S123456789.icon,10,1,0,0~T123456789,12,1,0"
end
local history={meter={saveCombat=true},sequence=1005,procHistory={}}
for i=1,1000 do
 history[i]=raw(i)
 history.procHistory[i+5]={["A,1: B ~"]=i,["123"]=3}
end
history[1]="unknown old record"
EchoLedgerFights=history
function InCombatLockdown()return true end
tick(.2);assert(not history.compactedThrough)
function InCombatLockdown()return false end
tick(.2);assert(history.compactedThrough==4)
for i=1,250 do tick(.2) end
assert(history.compactedThrough==936 and not history.compactionErrors)
assert(history[1]=="unknown old record" and #history==1000 and history.sequence==1005)
assert(#history.sourceLabels==2 and #history[2]<#raw(2))
for i=2,1000 do
 local row,counts=EchoLedgerArchivedFight(i)
 assert(row==raw(i) and counts["A,1: B ~"]==i and counts["123"]==3)
 assert(type(history.procHistory[i+5])==(i>936 and "table" or "string"))
end
event("PLAYER_REGEN_DISABLED");now=now+1;event("PLAYER_REGEN_ENABLED");tick(.2)
assert(history.compactedThrough==937 and history.sequence==1006 and #history==1001)
assert(EchoLedgerArchivedFight(937)==raw(937))
""")
