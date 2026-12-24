"""Session privacy, opt-in saved history and transition-only automatic resets."""
from test_layout import vm, Path

vm.execute("""
event("PLAYER_LEAVING_WORLD")
EchoLedgerFights={"kept",sequence=1,meter={},procTotals={Legacy=17}}
zone="none";count=0
function GetInstanceInfo()return zone,zone,1 end
function GetNumPartyMembers()return count end
function GetNumRaidMembers()return 0 end
function GetSpellInfo(id)return "Spell "..id end
""")
vm.execute(Path("EchoLedger/Layout.lua").read_text(encoding="utf-8-sig"))
vm.execute("""
local driver=frames[#frames]
local function enter(kind)driver.scripts.OnEvent(nil,kind or "PLAYER_ENTERING_WORLD") end
enter()
event("PLAYER_ENTERING_WORLD");tick(.2)
local disk=EchoLedgerArchive()
local db=disk.meter
local session=EchoLedgerCombatLog()
assert(session~=disk and not db.saveCombat and db.total==nil)
local function click(b)b.scripts.OnClick(b,"LeftButton") end
click(EchoLedgerMeter.settings)
local settings=EchoLedgerMeterSettings.rows
local function run()
 event("PLAYER_REGEN_DISABLED")
 send("SPELL_DAMAGE","me",nil,0,"target","Target",0,104872,"Counter-strike",4,75,0,4)
 now=now+.25;event("PLAYER_REGEN_ENABLED")
end
for i=1,150 do run() end
assert(session.meter.total.fights==150 and #session.reports==30 and #session==0)
assert(session.procTotals["Counter-strike"]==150)
assert(not db.total and not db.last and not disk.reports and not disk.procHistory)
assert(disk.sequence==1 and #disk==1 and disk.procTotals.Legacy==17 and not disk.procTotals["Counter-strike"])
click(settings.resetDungeon)
zone="party";enter()
assert(session.meter.total.fights==0 and #session.reports==30)
run();enter();enter("ZONE_CHANGED_NEW_AREA")
assert(session.meter.total.fights==1)
zone="raid";enter();assert(session.meter.total.fights==1)
click(settings.resetPvP);zone="arena";enter();assert(session.meter.total.fights==0)
run();click(settings.resetGroup);count=2;enter("PARTY_MEMBERS_CHANGED")
assert(session.meter.total.fights==0)
run();count=3;enter("PARTY_MEMBERS_CHANGED")
assert(session.meter.total.fights==1)
click(settings.saveCombat)
assert(EchoLedgerCombatLog()==disk and db.saveCombat)
run()
assert(#disk==2 and #disk.reports==1 and db.total.fights==1 and disk[1]=="kept")
click(settings.saveCombat)
run()
assert(EchoLedgerCombatLog()==session and session.meter.total.fights==2)
assert(#disk==2 and db.total.fights==1 and disk.procTotals["Counter-strike"]==1)
event("PLAYER_REGEN_DISABLED");click(settings.saveCombat);assert(not db.saveCombat)
event("PLAYER_REGEN_ENABLED")
print("Session isolation, 150 fights, archive protection and instance/group resets passed")
""")
