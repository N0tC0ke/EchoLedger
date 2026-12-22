"""Compare steady and changing meter work over 1,000 historical damage sources."""
from test_modules import vm
vm.execute("""
local driver
for _,f in ipairs(frames) do
 if f.scripts.OnUpdate and f.scripts.OnEvent then driver=f end
end
SlashCmdList.ECHOLEDGERPANEL("clean")
local m,s=EchoLedgerMeter,EchoLedgerStats
local db=EchoLedgerArchive().meter
db.mode=1;db.overall=true;db.page=1;db.meter.hidden=false;db.stats.hidden=false
db.total.rows[1]={};db.total.seconds=0;db.meter.rate=true
local live={start=now,roles={},skills={},echoes={},support={},procs={},hits=8}
for i=1,16 do live.roles[i]=0 end
for i=1,8 do live.skills["Sspell"..i]={"icon",123,4,0} end
for i=1,1000 do db.total.rows[1]["Sspell"..i]={n=99,hits=1,extra=0,name="spell"..i} end
function EchoLedgerCurrentFight() return live end
local textures=0
db.meter.icons=true;db.meter.bars=true
local writes,anchors,stats,sorts=0,0,0,0
local function watch(t,key,fn)
 local old=t[key]
 t[key]=function(...)fn(...);return old(...)end
end
for _,row in ipairs(m.rows) do
 watch(row.icon,"SetTexture",function()textures=textures+1 end)
 watch(row.bar,"SetTexture",function()textures=textures+1 end)
 watch(row.name,"SetPoint",function()anchors=anchors+1 end)
 for _,part in ipairs({row.amount,row.name,row.rate,row.value}) do
  watch(part,"SetText",function()writes=writes+1 end)
 end
end
for i=3,10 do
 for j=1,2 do watch(s.tiles[i][j],"SetText",function()stats=stats+1 end) end
end
watch(table,"sort",function(list) if #list>=100 then sorts=sorts+1 end end)
local function run(n,change)
 for i=1,n do
  if change then live.hits=live.hits+1;live.skills.Sspell1[2]=live.skills.Sspell1[2]+10 end
  now=now+.11;driver.scripts.OnUpdate(driver,.11)
 end
end
run(20)
assert(textures>0);textures=0
for _,changing in ipairs({false,true}) do
 writes,anchors,stats,sorts=0,0,0,0
 collectgarbage("collect");collectgarbage("stop")
 local start=collectgarbage("count")
 run(100,changing)
 print(changing and "changing" or "steady",writes,anchors,stats,sorts,math.floor(collectgarbage("count")-start))
 assert(anchors==0 and stats==0 and sorts==0 and textures==0,textures)
 assert(collectgarbage("count")-start<3000)
 if changing then
  assert(m.rows[1].data.n==1222 and db.total.rows[1].Sspell1.n==99)
  assert(writes<600)
 end
 collectgarbage("restart")
end
print("Repeated texture writes",textures)
local previousTexture=GetSpellTexture
function GetSpellTexture(name)return "fresh/"..name end
m.body.scripts.OnMouseWheel(nil,0)
assert(m.rows[1].art=="fresh/spell1" and textures>0)
GetSpellTexture=previousTexture
-- Walk through a sorted historical list with overlapping and new live rows.
live.skills.Snew={"icon",75,1,0};live.hits=live.hits+1
m.body.scripts.OnMouseWheel(nil,-2000)
local last
for _,row in ipairs(m.rows) do if not row.hidden then last=row end end
assert(last.name.caption=="new" and last.data.n==75)
assert(m.footer.caption:find("of 1001"))
m.body.scripts.OnMouseWheel(nil,2000)
assert(m.rows[1].data.n==1222)
live.hits=live.hits+1
live.skills.Snew[2]=1300
run(1)
assert(m.rows[1].data.n==1300 and m.rows[1].name.caption=="new")
assert(m.rows[2].data.n==1222)
local lastRate=m.rows[1].rate.caption
now=now+20;run(1)
assert(lastRate~=m.rows[1].rate.caption)
-- Check every displayed rank against an independent, exhaustive sort.
local expect={}
for key,r in pairs(db.total.rows[1]) do
 local skill=live.skills[key]
 expect[#expect+1]={name=r.name,n=r.n+(skill and skill[2] or 0)}
end
expect[#expect+1]={name="new",n=live.skills.Snew[2]}
table.sort(expect,function(a,b)
 if a.n==b.n then return a.name<b.name end
 return a.n>b.n
end)
local n=0
for _,row in ipairs(m.rows) do if not row.hidden then n=n+1 end end
assert(n>0)
for offset=0,#expect-1,n do
 local first=math.min(offset,#expect-n)
 for i=1,n do
  local shown,want=m.rows[i].data,expect[first+i]
  assert(shown.name==want.name and shown.n==want.n,first+i)
 end
 m.body.scripts.OnMouseWheel(nil,-n)
end
assert(db.total.rows[1].Sspell1.n==99)
live.stop=now
run(10)
writes,anchors,sorts=0,0,0
run(100)
assert(writes==0 and anchors==0 and sorts==0)
for i=1,100 do m.body.scripts.OnMouseWheel(nil,1) end
print("Large sorts during 100 post-combat scrolls",sorts)
assert(sorts==0)
m.body.scripts.OnMouseWheel(nil,2000)
db.total.rows[1].Sspell9.n=9001
db.total.fights=db.total.fights+1
run(6)
assert(sorts==1 and m.rows[1].data.n==9001)
live.stop=nil;live.hits=live.hits+1
run(2)
assert(sorts==1 and m.rows[1].data.n==9001)
db.total.rows[1]={}
run(2)
assert(m.rows[1].data.n==1300)
""")
