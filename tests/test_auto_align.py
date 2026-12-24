from test_modules import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
local e=EchoLedgerOptions
local function click(b)b.scripts.OnClick(b,"LeftButton") end
cmd("clean")
local h=EchoLedgerFights.meter.hud
local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
local player,target=EchoLedger_player,EchoLedger_target
h.freePlacement=true;h.linkEdges=false;h.grid=true;h.edgeSnap=12
local function configure(k,x,y,width,scale)
 local c=h[k];c.x=(x+width*scale/2)/sw;c.y=y/sh;c.width=width;c.scale=scale
 c.hidden=false;c.combat=false;h.dockLinks[k]=nil;h.dockOff[k]=nil
 local f=_G["EchoLedger_"..k]
 function f:GetLeft()return self.cfg.x*sw/self.scale-self.w/2 end
 function f:GetBottom()return (1-self.cfg.y)*sh/self.scale-self.h end
 function f:IsVisible()return true end
 function f:GetEffectiveScale()return self.scale*UIParent:GetEffectiveScale() end
end
configure("player",620,200,250,1)
configure("target",879,206,210,.85)
h.dockOff.player=true
local function check(x,y)
 assert(math.abs(target:GetLeft()*target.scale-x)<.01,target:GetLeft()*target.scale)
 assert(math.abs(target.cfg.y*sh-y)<.01,target.cfg.y*sh)
end
function target:StartMoving() end
local x,y=879,206
function target:GetCenter()
 return x/self.scale+self.w/2,(sh-y)/self.scale-self.h/2
end
local function drop()
 target.handle.scripts.OnDragStart()
 target.handle.scripts.OnDragStop()
 assert(math.abs(player:GetLeft()*player.scale-620)<.01)
 assert(math.abs(player.cfg.y*sh-200)<.01)
end
cmd("ui");check(879,206)
drop();check(879,206)
click(e.autoAlign);check(879,206)
drop();check(873,200)
assert(not target.cfg.dock)
click(e.undo);check(879,206)
function IsAltKeyDown()return true end
drop();check(879,206)
IsAltKeyDown=nil
click(e.cancel);check(879,206)
assert(h.freePlacement and not h.dockLinks.target)
""")
print("Opt-in drag alignment, spacing, neighbor isolation, Alt and Undo passed.")
