"""Live Echo and threat refresh budgets, including reset and archived totals."""
from test_modules import vm

vm.execute("""
local driver
for _,frame in ipairs(frames) do
 if frame.scripts.OnUpdate and frame.scripts.OnEvent then driver=frame end
end
local m=EchoLedgerMeter
local cfg=EchoLedgerArchive().meter
cfg.meter.hidden=false;cfg.meter.mini=false;cfg.overall=true
local function click(b)b.scripts.OnClick(b,"LeftButton")end
local function step() now=now+.11;driver.scripts.OnUpdate(driver,.11)end
local f
function EchoLedgerCurrentFight()return f end
click(m.quickReset)
f={start=now,hits=501,damage=5500,procCount=1,skills={},roles={},procs={},support={},
   echoes={[41]={41,500,1,1,0,0,links={Bolt={damage=500,casts=1}}}}}
for i=1,16 do f.roles[i]=0 end
for i=1,500 do f.skills["Sspell"..i]={"art",10,1,0,schools={[4]=10}} end
local scans=0
local oldPairs=pairs
function pairs(t)
 if t==f.skills then scans=scans+1 end
 return oldPairs(t)
end
local headers=0
local original=m.tabs[1].selected.Hide
m.tabs[1].selected.Hide=function(self) headers=headers+1;return original(self) end
click(m.tabs[7])
assert(m.rendered.total==500 and m.rendered.allDamage==5500)
local function hit()
 f.damage=f.damage+20;f.hits=f.hits+2;f.procCount=f.procCount+1
 f.skills.Sspell1[2]=f.skills.Sspell1[2]+10
 local row=f.echoes[41]
 row[2]=row[2]+10;row[3]=row[3]+1;row[4]=row[4]+1
 row.links.Bolt.damage=row[2];row.links.Bolt.casts=row[4]
 step()
end
local function measure()
 scans=0;headers=0
 collectgarbage("collect");collectgarbage("stop")
 local start=collectgarbage("count")
 for i=1,50 do hit() end
 print("50 Echo updates",scans,"skill scans",headers,"header writes",math.floor(collectgarbage("count")-start),"KiB")
 collectgarbage("restart")
 assert(scans==0 and headers==0)
end
measure()
assert(m.rendered.total==1000 and m.rendered.allDamage==6500)
click(m.quickReset);measure()
assert(m.rendered.total==500 and m.rendered.allDamage==1000)
local row=m.rows[1]
row.scripts.OnMouseDown(row,"LeftButton");row.scripts.OnMouseUp(row,"LeftButton")
assert(row.data.name=="Bolt" and row.data.n==500 and row.data.triggers==50)
click(m.back)
f.stop=now;EchoLedgerRecordMeter(f);step()
assert(m.rendered.total==500 and m.rendered.allDamage==1000)
assert(cfg.total.rows[1].Sspell1.n==500 and cfg.total.rows[1].E41.n==500)
f={start=now,hits=0,damage=0,roles=f.roles,procCount=0,skills={},support={},echoes={},procs={}}
click(m.tabs[5]);headers=0
local first=m.summary.caption
for i=1,20 do step() end
assert(m.summary.caption~=first and headers==0,headers)
f.roles[13]=2;f.roles[14]=555;f.roles[15]=123;f.roles[16]=1
step()
assert(m.summary.caption:find("55.5%%") and m.rows[1].value.caption:find("Tanking"))
assert(m.rows[2].value.caption:find("123"))
f.roles[13]=0;step()
assert(m.summary.caption:find("No live threat"))
pairs=oldPairs
""")
