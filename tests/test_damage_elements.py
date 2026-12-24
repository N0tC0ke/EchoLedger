from test_modules import vm

vm.execute("""
local m=EchoLedgerMeter
local db=EchoLedgerArchive().meter
local function click(b) b.scripts.OnClick(b,"LeftButton") end
db.mode=1;db.overall=true;db.meter.hidden=false;db.meter.elements=true
local f={start=now,roles={},skills={},echoes={},support={},procs={},hits=0}
for i=1,16 do f.roles[i]=0 end
function EchoLedgerCurrentFight() return f end
click(m.quickReset)
local spell={"art",100,1,0,schools={[8]=100}}
local echo={200404,50,1,0,0,0,schools={[4]=50}}
f.skills.SBolt=spell;f.echoes[200404]=echo
click(m.tabs[1])
assert(m.rows[1].elementMask==8 and m.rows[2].elementMask==4)
click(m.quickReset)
spell[2]=130;spell.schools[20]=30
echo[2]=65;echo.schools[4]=65
click(m.tabs[1])
assert(m.rows[1].elementMask==20 and m.rows[1].elementCount==2)
assert(m.rows[1].data.n==30 and m.rows[2].data.n==15)
now=now+1;f.stop=now;EchoLedgerRecordMeter(f)
assert(db.total.rows[1].SBolt.schools[20]==30 and not db.total.rows[1].SBolt.schools[8])
assert(db.total.rows[1].E200404.schools[4]==15)
f={start=now,roles=f.roles,skills={SBolt={"art",70,1,0,schools={[8]=70}}},echoes={},support={},procs={},hits=1}
click(m.tabs[1])
assert(m.rows[1].data.n==100 and m.rows[1].elementMask==28)
assert(not db.total.rows[1].SBolt.schools[8])
click(m.settings)
local toggle=EchoLedgerMeterSettings.rows.elements
click(toggle);assert(m.rows[1].elementCount==0 and m.rows[1].elements[1].hidden)
click(toggle);assert(m.rows[1].elementCount==3)
click(m.settings)
local function selectRow(i,mouse)
 local r=m.rows[i]
 r.scripts.OnMouseDown(r,mouse or "LeftButton")
 r.scripts.OnMouseUp(r,mouse or "LeftButton")
end
db.meter.amount=false;db.meter.share=false;db.meter.elements=false
f.skills.SBolt[2]=75;f.skills.SBolt.schools[8]=75
f.skills.SBurn={"art",40,1,0,schools={[4]=40}}
f.echoes[200404]={200404,15,1,0,0,0,schools={[4]=15}}
f.skills.SLegacy={"art",15,1,0}
click(m.tabs[6])
assert(m.rendered.total==190 and m.rows[1].data.n==75)
assert(m.rows[2].data.name=="Fire" and m.rows[2].value.caption:find("36.8%%"))
assert(m.rows[3].data.name=="Fire + Frost" and m.rows[3].data.n==30)
assert(m.rows[4].data.name=="Unclassified" and m.rows[4].data.n==15)
assert(not m.rows[2].amount.hidden and not m.rows[2].value.hidden)
function InCombatLockdown()return true end
selectRow(2)
assert(m.schoolView==4 and not m.back.hidden and m.report.hidden)
assert(m.rendered.total==70 and m.rows[1].data.name=="Burn")
assert(m.rows[1].value.caption:find("57.1%%"))
assert(m.rows[2].data.kind=="Echo" and m.rows[2].data.n==30 and m.rows[2].name.caption:find("Echo"))
m.tabs[6].scripts.OnClick(m.tabs[6],"RightButton")
assert(m.rendered.total==55 and m.rows[2].data.n==15)
click(m.back);assert(not m.schoolView and not m.report.hidden and m.rendered.total==145)
selectRow(3);assert(m.schoolView==0 and m.rows[1].data.name=="Legacy")
selectRow(1,"RightButton");assert(not m.schoolView)
function InCombatLockdown()return false end
click(m.tabs[1]);assert(m.rows[1].amount.hidden and m.rows[1].value.hidden)
""")
