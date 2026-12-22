from test_compact_quests import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
local function click(b)b.scripts.OnClick(b,"LeftButton") end
local d
for _,f in ipairs(frames) do if f.scripts.OnUpdate and f.scripts.OnEvent then d=f end end
local function tick()
 now=now+31
 d.scripts.OnUpdate(d,.6)
end
local calls=0
local combat=false
function UnitAffectingCombat()return combat end
function UpdateAddOnMemoryUsage()calls=calls+1 end
function GetNumAddOns()return 3 end
function GetAddOnInfo(i)return ({"EchoLedger","First","Second"})[i] end
function GetAddOnMemoryUsage(i)
 if i==1 or i=="EchoLedger" then return calls*1024 end
 return i==2 and 2048 or calls*2048
end
cmd("memory")
local panel=EchoLedgerMemory
assert(panel:IsShown() and calls==1)
tick()
assert(panel.rows[1].delta.caption:find("+1.00",1,true))
assert(panel.rows[3].name.caption=="Second")
assert(panel.chart[2].h>panel.chart[1].h)
combat=true;tick();assert(calls==2)
combat=false;tick();assert(calls==3)
for i=1,61 do tick() end
local log=EchoLedgerArchive()
assert(#log.memoryTrend==60)
click(panel.reset);assert(#log.previousMemory==60 and #log.memoryTrend==1)
cmd("mem");local last=calls;tick();assert(last==calls)
cmd("targets")
local q=EchoLedger_quests
local n=0
function GetQuestLogLeaderBoard(i)return "Raider slain: "..n.."/10","monster",false end
tick()
assert(not q.cfg.gradient and q.amounts[1].caption:sub(1,10)==q.lines[2].caption:sub(1,10))
cmd("ui")
local e=EchoLedgerOptions
click(e.nav.Quests)
local function set(label)
 for i=1,5 do
  for _,row in ipairs(e.rows) do
   if not row.hidden and row.name.caption==label then click(row.inc);return end
  end
  if e.next.hidden then break end
  click(e.next)
 end
 error("missing "..label)
end
set("Count gradient")
click(e.apply)
assert(q.cfg.gradient)
for _,pair in ipairs({{0,"ff856e"},{5,"ffe985"},{10,"50e497"}}) do
 n=pair[1];tick()
 assert(q.amounts[1].caption:sub(5,10)==pair[2],q.amounts[1].caption)
end
n=3;tick();local tint=q.amounts[1].caption:sub(1,10)
assert(tint~="|cffff856e" and tint~="|cffffe985")
cmd("targets");tick()
assert(q.lines[3].caption:find(tint.."3/10",1,true),q.lines[3].caption)
""")
print("Memory monitor sampling, bounds, combat pause, chart and optional quest gradients passed")
