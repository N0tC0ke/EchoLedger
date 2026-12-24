from test_modules import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
local function click(b)b.scripts.OnClick(b,"LeftButton") end
local e=EchoLedgerOptions
cmd("clean");cmd("dock")
assert(e.rows[1].name.caption=="Auto dock")
if e.rows[1].option.on then click(e.rows[1].value) end;click(e.apply)
assert(not EchoLedgerFights.meter.hud.linkEdges)
cmd("dock");click(e.rows[1].value);click(e.apply)
cmd("unlock")
local h=EchoLedgerFights.meter.hud
local a,b=EchoLedger_player,EchoLedgerStats
local x,y=910,300
function b:GetLeft()return x end
function b:GetBottom()return 1092-y-self.h end
function b:GetEffectiveScale()return 1 end
function b:IsVisible()return true end
function a:StartMoving()end
function a:GetCenter()return (x+self.w*self.scale/2)/self.scale,(1092-y-b.h-4)/self.scale-self.h/2 end
local function drag() a.handle.scripts.OnDragStart();a.handle.scripts.OnDragStop() end
drag()
assert(h.dockLinks.player and h.dockLinks.player.to=="stats" and h.dockLinks.player.side=="below")
local ox,oy=a.cfg.x,a.cfg.y
x=x+30;y=y+20
local d
for _,f in ipairs(frames) do if f.scripts.OnEvent and f.scripts.OnUpdate then d=f end end
d.scripts.OnUpdate(d,.6)
assert(math.abs((a.cfg.x-ox)*1904-30)<.01 and math.abs((a.cfg.y-oy)*1092-20)<.01)
function IsAltKeyDown()return true end
drag();assert(not h.dockLinks.player)
cmd("lock")
local mode,opens,active=nil,0,nil
function GetNumPartyMembers()return 0 end
function GetNumRaidMembers()return 0 end
function GetLFGMode()return active end
function ToggleLFDParentFrame()opens=opens+1 end
EbonAPI={Actions={SetFinderMode=function(i) mode=i;return {sent=true} end}}
cmd("dungeons");local f=EchoLedgerDungeons
click(f.solo);assert(mode==1 and opens==1)
click(f.partyMode);assert(mode==0 and opens==2)
active="queued";click(f.solo);assert(mode==0 and opens==2)
active=nil;function GetNumPartyMembers()return 2 end
click(f.solo);assert(mode==0 and opens==2)
""")
print("Panel docking, following, toggle, Alt detach and solo/group requests passed")
