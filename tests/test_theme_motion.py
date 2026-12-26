"""Verify atlas bounds, live theme controls, motion budgets and long-session reuse."""
from pathlib import Path
from struct import unpack_from
from test_full_themes import vm

data = Path("EchoLedger/Motion.tga").read_bytes()
assert unpack_from("<HHBB", data, 12) == (512, 256, 32, 8)
for i in range(20):
    x, y = 64*(i%8), 64*(3-i//8)
    rows = [data[21+4*(512*j+x):21+4*(512*j+x+64):4] for j in range(y, y+64)]
    assert max(map(max, rows)) > 180 and rows[0][0] == 0

vm.execute("""
local e=EchoLedgerOptions
local driver,ui
for _,f in ipairs(frames) do
    if f.scripts.OnUpdate and f.scripts.OnEvent then driver=f end
end
for i=1,30 do
    local name,v=debug.getupvalue(driver.scripts.OnUpdate,i)
    if name=="UI" then ui=v end
end
assert(ui)
local tick=ui.themeTick
local function opt(name,delta)
    for _,v in ipairs(e.items) do
        if v.label==name then v.fn(delta or 1);return end
    end
    error(name)
end
local function click(b)b.scripts.OnClick(b,"LeftButton")end
local fps,combat=90,false
function UnitAffectingCombat() return combat end
function GetFramerate() return fps end
local function start()
    SlashCmdList.ECHOLEDGERPANEL("")
    click(e.home.themes)
    opt("Animation settings")
end
start()
local host=e.ledgerMotion
tick(.5);assert(host.count==0)
for i=1,10 do
    opt("Live theme")
    tick(.01)
    assert(host.count==3 and host[1].sprite==2*i-2 and host[2].sprite==2*i-1,i)
    for j=1,150 do tick(.05) end
end
opt("Live theme",-3)
opt("Speed",2)
opt("Effect size",3)
opt("Effect color",3)
opt("Effects per panel",2)
tick(.1)
assert(host.count==5)
local drop=host[1]
local neck,fall=false,false
for i=1,600 do
    tick(.0167)
    if drop.detached then fall=true else neck=true end
end
assert(neck and fall)
opt("Dripping slime");tick(.05);assert(host[1].sprite==13)
opt("Rising bubbles");tick(.05);assert(host.count==0)
opt("Dripping slime");opt("Rising bubbles")
opt("Menus and inventory");tick(.05);assert(host.count==0)
opt("Menus and inventory");tick(.05);assert(host.count==5)
opt("Animate this theme");tick(.05);assert(host.count==0)
opt("Animate this theme")
opt("All theme motion");tick(.05);assert(host.count==0)
opt("All theme motion")
opt("During combat")
combat=true;tick(.4);assert(host.count==0)
combat=false;tick(.4);assert(host.count==5)
fps=17;tick(.4);assert(host.count==0)
fps=90;tick(.7);assert(host.count==5)
opt("Live theme",-3);tick(.05);assert(host.count==3)
click(e.apply)
local hud=EchoLedgerFights.meter.hud
assert(hud.themeMotion[7].speed==120 and hud.themeMotion[4].speed==100)
tick(.5);assert(host.count==0)
start()
opt("Reset this theme");opt("All theme motion")
click(e.cancel)
assert(EchoLedgerFights.meter.hud.animateThemes)
-- Force the scheduler to saturate. Simulate several hours with reusable
-- native texture stand-ins, excluding allocations in the test UI's SetPoint.
local hits,allocs=0,0
local function noop()end
local function move(t,k,f,anchor,x,y)
    assert(x>=0 and y<=0 and x+t.w<=f.w+.01 and -y+t.h<=f.h+.01)
    hits=hits+1
end
local function size(t,w,h)t.w=w;t.h=h end
local function make()
    allocs=allocs+1
    return {SetTexture=noop,SetSize=size,SetPoint=move,Hide=noop,Show=noop,
            SetAlpha=noop,SetVertexColor=noop,SetTexCoord=noop}
end
local function controllers()
    for i=1,40 do
        local n,v=debug.getupvalue(tick,i)
        if n=="collect" then
            for j=1,40 do
                local key,val=debug.getupvalue(v,j)
                if key=="hosts" then return val end
            end
        end
    end
end
local hosts=assert(controllers())
for _,entry in ipairs(hosts) do entry.frame:Hide() end
-- Compare the same animation phase at different sizes. Use an actual
-- registered panel so both the options and the pooled texture path run.
local draw
for i=1,40 do
    local name,v=debug.getupvalue(tick,i)
    if name=="draw" then draw=v end
end
assert(draw)
local probe=CreateFrame("Frame",nil,UIParent)
probe.CreateTexture=make;probe:Show()
ui.motionHost(probe,"windows")
local sample=probe.ledgerMotion
local function checkBounds()
    for i=1,sample.count do
        local t=sample[i]
        assert(t.w>0 and t.w==t.h,"atlas aspect changed for sprite "..t.sprite)
        assert(t.motionX>=0 and t.motionY>=0)
        assert(t.motionX+t.w<=probe.w+.01 and t.motionY+t.h<=probe.h+.01)
    end
end
local selected=hud.fullTheme
for id=1,10 do
    hud.fullTheme=id
    local c=hud.themeMotion[id]
    local savedSize=c.size
    probe:SetSize(320,80)
    ui.configureMotion(hud);tick(.4)
    assert(sample.count>=2)
    for _,dims in ipairs({{100,24},{440,36},{36,440},{300,80},{680,500},{64,18}}) do
        probe:SetSize(dims[1],dims[2])
        for _,scale in ipairs({.55,1,1.65}) do
            probe:SetScale(scale)
            c.size=100;draw(sample);checkBounds()
            local w1,w2=sample[1].w,sample[2].w
            assert(sample.count>=2)
            for _,percent in ipairs({40,80,150,200}) do
                c.size=percent;draw(sample);checkBounds()
                assert(math.abs(sample[1].w/w1-percent/100)<.001)
                assert(math.abs(sample[2].w/w2-percent/100)<.001)
            end
        end
        local low,high=math.huge,0
        for j=1,120 do
            tick(.05);checkBounds()
            local y=sample[1].motionY
            low=math.min(low,y);high=math.max(high,y)
        end
        if id==2 and probe.h==440 then assert(high-low>300) end
    end
    c.size=100
    probe:SetSize(240,60);draw(sample)
    local half=sample[1].w
    probe:SetSize(480,120);draw(sample)
    assert(math.abs(sample[1].w/half-2)<.05)
    c.size=savedSize
end
probe:Hide()
hud.fullTheme=selected
for i=1,24 do
    local f=CreateFrame("Frame",nil,UIParent);f:SetSize(400,52);f.CreateTexture=make;f:Show()
    ui.motionHost(f,"windows")
end
local function count()
    local n=0
    for _,entry in ipairs(hosts) do n=n+entry.count end
    return n
end
hud.motionCombat=2
ui.configureMotion(hud)
tick(.4);assert(count()==24,count())
fps=32;tick(.4);assert(count()==12)
-- Don't flip quality on each sample near a boundary.
for j=1,5 do
    fps=41;tick(.4);assert(count()==12,"quality oscillation")
    fps=39;tick(.4);assert(count()==12)
end
fps=21;tick(.4);assert(count()==0)
fps=23;tick(.7);assert(count()==0,"pause oscillation")
fps=27;tick(.7);assert(count()==12)
fps=45;tick(.4);assert(count()==24)
fps=0;tick(.4);assert(count()==24)
local read=GetFramerate
GetFramerate=nil;tick(.4);assert(count()==24)
GetFramerate=read
fps=60;combat=true;tick(.4);assert(count()==12)
combat=false;tick(.4);assert(count()==24)
for i=1,120 do tick(1/60) end
local monitored=hosts[#hosts-23].frame
local reads=0
function monitored:GetWidth() reads=reads+1;return self.w end
function monitored:GetHeight() reads=reads+1;return self.h end
for i=1,600 do tick(1/60) end
assert(reads>=390 and reads<=470,reads)
print("Dimension reads per visible panel per 10s",reads)
local initial=allocs
hits=0
collectgarbage("collect")
local mem=collectgarbage("count")
local t=os.clock()
for i=1,432000 do tick(1/60) end
local elapsed=os.clock()-t
collectgarbage("collect")
local growth=collectgarbage("count")-mem
print("Motion: 2 simulated hours",elapsed,"s CPU",growth,"KiB retained",hits,"moves")
assert(allocs==initial and growth<20)
assert(hits<=24*20*7201 and hits>24*18*7200)
hud.animateThemes=false
ui.configureMotion(hud)
assert(count()==0)
local final=hits
for i=1,600 do tick(.1) end
assert(hits==final)
-- A missing texture must not consume per-frame work or the sprite budget.
for _,entry in ipairs(hosts) do entry.frame:Hide() end
local failed=CreateFrame("Frame",nil,UIParent)
failed:SetSize(400,60);failed:Show()
local tries=0
function failed:CreateTexture()
    tries=tries+1
    local t=make()
    t.SetTexture=function()return false end
    return t
end
ui.motionHost(failed,"windows")
hud.animateThemes=true;ui.configureMotion(hud)
for i=1,120 do tick(.05) end
assert(count()==0 and hits==final and tries==1)

""")
