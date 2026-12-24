"""Regression checks for character state, combat attribution and world changes."""
from test_layout import vm, Path

vm.execute("""
event("PLAYER_LEAVING_WORLD")
assert(EchoLedgerCurrentFight()==nil and EchoLedgerHUDHit()==nil)
assert(select(5,EchoLedgerHUDValues())==0)
local rows={{},{},{},{}}
EchoLedgerFights={"old fight",sequence=0,meter={saveCombat=true,total={rows=rows},mode=99,page=999}}
owned={perks={{spellId=200404,stack=2}}}
locked={perks={{spellId=200404,stack=1}}}
function UnitClass()return "Shaman","SHAMAN" end
function GetSpellInfo(id)return "Spell "..id end
function UnitPowerType()return 0 end
function GetCombatRatingBonus()return 3 end
""")
vm.execute(Path("EchoLedger/Layout.lua").read_text(encoding="utf-8-sig"))
vm.execute("""
local driver=frames[#frames]
driver.scripts.OnEvent()
local log=EchoLedgerFights
assert(log.profile and log.meter.page==9 and log.meter.mode==7 and log.meter.total.fights==0)
event("PLAYER_ENTERING_WORLD");tick(.02)
assert(select(5,EchoLedgerHUDValues())==2)
event("PLAYER_REGEN_DISABLED")
send("SPELL_SUMMON","me",nil,0,"temporary",nil,0,11,"Totem",4)
send("SPELL_DAMAGE","temporary",nil,0,"target",nil,0,12,"Bolt",4,50)
local f=EchoLedgerCurrentFight()
assert(f.damage==50 and f.owned[200404]==2)
owned.perks[1].stack=5;tick(1.1)
assert(f.owned[200404]==2 and select(5,EchoLedgerHUDValues())==5)
now=now+601
send("SPELL_DAMAGE","temporary",nil,0,"target",nil,0,12,"Bolt",4,50)
assert(f.damage==50)
event("PLAYER_LEAVING_WORLD");event("PLAYER_REGEN_ENABLED")
assert(log.sequence==2 and #log==2 and log[1]=="old fight")
assert(log.meter.total.fights==1)
assert(EchoLedgerHUDHit()==nil and select(5,EchoLedgerHUDValues())==0)
owned=nil;event("PLAYER_ENTERING_WORLD");tick(1)
assert(select(5,EchoLedgerHUDValues())==0)
-- Heal-only recovery when a reload skipped the original combat entry.
function UnitAffectingCombat()return false end
local function heal(n,waste)
 send("SPELL_HEAL","me",nil,0,"ally",nil,0,33,"Wave",8,n,waste)
end
heal(90,20);assert(EchoLedgerCurrentFight()==nil)
function UnitAffectingCombat()return true end
heal(90,20)
local m,s=EchoLedgerMeter,EchoLedgerStats
local db=log.meter
db.page=7;db.overall=false
m.tabs[2].scripts.OnClick(m.tabs[2],"LeftButton")
local function advance()
 now=now+1;driver.scripts.OnUpdate(driver,1)
end
advance()
assert(m.rows[1].data.n==70 and s.tiles[4][2].caption=="70")
advance()
assert(s.tiles[4][2].caption=="35" and m.summary.caption:find("35 HPS"))
heal(40,40);advance()
assert(m.rows[1].data.extra==60 and m.summary.caption:find("60 OH"))
m.quickReset.scripts.OnClick(m.quickReset)
heal(33,3);advance()
assert(m.rows[1].data.n==30 and s.tiles[4][2].caption=="30")
event("PLAYER_REGEN_ENABLED");advance()
assert(log.meter.last.rows[2].HWave.n==30 and log.meter.total.rows[2].HWave.n==30)
assert(s.tiles[4][2].caption=="30" and #log==3)
""")
print("Archive migration, zone cleanup, summon expiry and healer recovery passed")
