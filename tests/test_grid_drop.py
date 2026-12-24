"""Grid intervals, free placement and consistent screen bounds."""
from test_modules import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
local e=EchoLedgerOptions
local function click(b)b.scripts.OnClick(b,"LeftButton") end
cmd("clean");cmd("dock")
local grid=EchoLedgerAlignmentGrid
assert(grid and grid:IsShown() and grid.step==8)
local count=#grid.lines
click(e.rows[6].inc);assert(grid.step==9 and #grid.lines==count)
click(e.rows[4].value);assert(grid.hidden)
click(e.rows[4].value);assert(grid:IsShown())
click(e.apply)
cmd("unlock")
local h=EchoLedgerFights.meter.hud
local f=EchoLedger_player
local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
local x,y=sw/2+13,sh/2-12
function f:StartMoving()end
function f:GetCenter()return x/self.scale,(sh-y)/self.scale-self.h/2 end
local function drag()
    f.handle.scripts.OnDragStart()
    f.handle.scripts.OnDragStop()
    return f.cfg.x*sw,f.cfg.y*sh
end
h.edgeSnap=0
local a,b=drag()
assert(math.abs(a-sw/2-9)<.01 and math.abs(b-sh/2+9)<.01)
h.grid=false
a,b=drag()
assert(math.abs(a-x)<.01 and math.abs(b-y)<.01)
h.grid=true;h.edgeSnap=20;h.freePlacement=true
a,b=drag()
assert(math.abs(a-x)<.01 and math.abs(b-y)<.01 and not h.dockLinks.player)
h.freePlacement=false;h.edgeSnap=0
x=sw-1;y=sh-1
a,b=drag()
assert(a+f.w*f.scale/2<=sw+.01 and b+f.h*f.scale<=sh+.01)
-- Following a parent must keep a separately scaled pin on screen.
local bar=EchoLedger_bar1
local c=bar.cfg
c.flow=false;c.hidden=false;c.x=.5;c.y=.4
local half=c.size*c.scale*1.6/2/sw
c.pins[1]={x=1-half-.01,y=.5,scale=1.6}
h.linkEdges=true;h.dockLinks.bar1={to="stats",side="right",offset=0,ratio=0}
local parent=EchoLedgerStats
function parent:GetEffectiveScale()return 1 end
function parent:GetLeft()return sw*.66 end
function parent:GetBottom()return sh*.55 end
function parent:IsVisible()return true end
local driver
for _,v in ipairs(frames) do if v.scripts.OnEvent and v.scripts.OnUpdate then driver=v end end
driver.scripts.OnUpdate(driver,.6)
assert(c.x>.5 and c.pins[1].x<=1-half+.00001,"scaled pin escaped screen")
assert(math.abs(c.pins[1].x-(1-half-.01)-(c.x-.5))<.00001)
cmd("lock")
""")
