from test_modules import vm
vm.execute("""
local d
for _,f in ipairs(frames) do if f.scripts.OnUpdate and f.scripts.OnEvent then d=f end end
SlashCmdList.ECHOLEDGERPANEL("clean")
local m=EchoLedgerFights.meter
m.mode=1;m.overall=true;m.page=1;m.meter.hidden=false
local live={start=now,roles={},skills={},echoes={},support={},procs={}}
for i=1,16 do live.roles[i]=0 end
for i=1,8 do live.skills["Sspell"..i]={"icon",123,4,0} end
function EchoLedgerCurrentFight() return live end
for j=1,4 do for i=1,100 do m.total.rows[j]["Sspell"..i]={n=99,hits=1,extra=0,name="spell"..i} end end
local function run(n) for i=1,n do now=now+.11;d.scripts.OnUpdate(d,.11) end end
run(20);collectgarbage("collect");collectgarbage("stop")
local start=collectgarbage("count")
local t=os.clock()
run(100)
print("100 cycles",os.clock()-t,"allocated KiB",collectgarbage("count")-start)
assert(collectgarbage("count")-start<6000)
collectgarbage("restart")
assert(m.total.rows[1].Sspell1.n==99)
""")
