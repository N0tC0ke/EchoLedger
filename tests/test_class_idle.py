"""Measure class row API calls and check live updates in the Lua simulator."""
from test_panels import vm

vm.execute("""
local function lookup(fn,seen)
    if not fn or seen[fn] then return end
    seen[fn]=true
    for i=1,100 do
        local n,v=debug.getupvalue(fn,i)
        if not n then break end
        if n=="UI" then return v end
        if type(v)=="function" then
            local result=lookup(v,seen)
            if result then return result end
        end
    end
end
local driver,events
for _,f in ipairs(frames) do
    if f.scripts.OnUpdate and f.scripts.OnEvent then driver=f
    elseif f.scripts.OnEvent then events=f end
end
local ui=assert(lookup(driver.scripts.OnUpdate,{}))
local e=EchoLedgerOptions
local function click(b)b.scripts.OnClick(b,"LeftButton") end
local scans,writes,stacks,expire=0,0,1,GetTime()+8
function UnitBuff(unit,i)
    scans=scans+1
    if i==1 and stacks>0 then return "Shield",nil,"shield",stacks,nil,8,expire,nil,nil,nil,324 end
    if i<=39 then return "Other",nil,"other",1,nil,0,0,nil,nil,nil,999999 end
end
function UnitPowerType(u)return 0 end
local power=200
function UnitPower(u)return power end
function UnitPowerMax(u)return 500 end
SlashCmdList.ECHOLEDGERPANEL("")
click(e.home.links["Class UI"]);click(e.rows[1].value)
local buffs,bar=EchoLedgerClass_SHAMAN_buffs,EchoLedgerClass_SHAMAN_power
for _,f in ipairs({buffs,bar}) do f.scripts.OnMouseWheel(f,1) end
click(e.apply)
local function advance()
    now=now+.21
    ui.classTick(now)
end
advance()
assert(buffs:IsShown() and buffs.cells[1].value.caption=="8")
local function count(o,k)
    local orig=o[k]
    o[k]=function(...)writes=writes+1;return orig(...)end
end
count(bar.fill,"SetTexture");count(bar.fill,"SetWidth")
count(buffs.cells[1],"Show");count(buffs.cells[2],"Hide")
scans=0
for i=1,20 do advance() end
print("Idle class rows, 20 ticks",scans,"buff reads",writes,"redundant writes")
assert(buffs.cells[1].value.caption=="4")
power=145;stacks=3
events.scripts.OnEvent(nil,"UNIT_AURA","player");advance()
assert(buffs.cells[1].value.caption=="x3" and bar.value.caption:find("145"))
stacks=0;events.scripts.OnEvent(nil,"UNIT_AURA","player");advance()
assert(buffs.hidden)
stacks=1;expire=now+.35;events.scripts.OnEvent(nil,"UNIT_AURA","player");advance()
assert(buffs:IsShown())
stacks=0;advance()
assert(buffs.hidden,"expired buff remained visible")
assert(scans<=400 and writes<=4)
-- Repeated updates must not accumulate per-use frames or aura history.
local function cycle(i)
    if i%10==0 then
        stacks=(stacks+1)%5;expire=now+3
        events.scripts.OnEvent(nil,"UNIT_AURA","player")
    end
    power=i%500
    advance()
end
for i=1,200 do cycle(i) end
collectgarbage("collect")
local baseline=collectgarbage("count")
local created=#frames
for i=1,17200 do cycle(i) end
collectgarbage("collect")
local growth=collectgarbage("count")-baseline
print("One hour of class rows",#frames-created,"new frames",math.floor(growth),"KiB net Lua growth")
assert(#frames==created and growth<64)
local version=ui.plateVersion
ui.pending=true;ui.classRefresh=true;ui.refreshBook=true;ui.recheck=.01
ui.tick(.22)
assert(ui.plateVersion==version+1 and not ui.classRefresh and not ui.pending and not ui.refreshBook)
""")
