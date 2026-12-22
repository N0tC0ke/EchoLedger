"""Count native calls across simulated Echo polls and unrelated combat traffic."""
from test_live import vm

vm.execute("""
event("PLAYER_LEAVING_WORLD")
owned={perks={}};locked={perks={}}
for i=1,40 do owned.perks[i]={spellId=300000+i,stack=1} end
local spells,guids=0,0
local originalGUID=UnitGUID
function UnitGUID(unit)guids=guids+1;return originalGUID(unit) end
local missing=true
function GetSpellInfo(id)
 spells=spells+1
 if id==300040 and missing then return nil end
 return "Effect "..id
end
event("PLAYER_ENTERING_WORLD");tick(1)
spells=0
for i=1,20 do now=now+1;tick(1) end
assert(spells==20)
missing=false;tick(1)
spells=0
collectgarbage("collect");collectgarbage("stop")
local before=collectgarbage("count")
for i=1,3600 do now=now+1;tick(1) end
local allocated=collectgarbage("count")-before
collectgarbage("restart")
guids=0
for i=1,50000 do send("SPELL_AURA_REMOVED","other",nil,0,"someone",nil,0,1,"Buff") end
print("Hour of polls: spell reads",spells,"allocated KiB",math.floor(allocated),"unrelated GUID calls",guids)
assert(spells<5000 and allocated<1000 and guids==0)
event("PLAYER_REGEN_DISABLED")
local fight=EchoLedgerCurrentFight()
send("SPELL_DAMAGE","me",nil,0,"target",nil,0,1,"Effect 300040",4,10)
assert(fight.echoes[300040][2]==10)
owned.perks[1].spellId=400001;tick(1)
assert(fight.owned[300001]==1 and not fight.owned[400001])
owned.perks[2].stack="bad";tick(1)
send("SPELL_DAMAGE","me",nil,0,"target",nil,0,400001,"New",4,10)
assert(fight.echoes[400001][2]==10 and select(5,EchoLedgerHUDValues())==40)
event("PLAYER_REGEN_ENABLED")
owned.perks={{spellId=200237,stack=1}};tick(1)
event("PLAYER_REGEN_DISABLED")
local start=now
local polls=0
function GetSpellCooldown()
 polls=polls+1
 return start,now-start<.31 and 1.5 or 5,1
end
frames[1].scripts.OnEvent(nil,"UNIT_SPELLCAST_SUCCEEDED","player","Shock")
for i=1,240 do now=now+1/240;tick(1/240) end
assert(polls<=7 and EchoLedgerCurrentFight().procs["Temporal Flow ~"]==1)
event("PLAYER_REGEN_ENABLED")
""")
