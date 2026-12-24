from test_modules import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
local h=EchoLedgerFights.meter.hud
local c=h.shortcuts
local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
c.gap=5;c.scale=1;c.width=82;c.textHeight=25;c.style=3
c.align=true;h.edgeSnap=12;h.animations=true;h.hoverFade=110
for i,x in ipairs({500,583,661,748,830}) do
 local n=({12,5,13,6,10})[i]
 c.offsets[n]={x=x/sw,y=(70+i%3)/sh}
 c.items[n]={scale=n==10 and .9 or 1}
 h.dockLinks["menu"..n]=nil
end
QuestLogMicroButton=QuestLogMicroButton or CreateFrame("Button")
SocialsMicroButton=SocialsMicroButton or CreateFrame("Button")
cmd("clean")
local last,bottom
for _,i in ipairs({12,5,13,6,10}) do
 local tile=assert(_G["EchoLedgerMenuTile"..i])
 local x=tile.cfg.x*sw
 local y=tile.cfg.y*sh+tile.h*tile.scale
 if last then assert(math.abs(x-tile.w*tile.scale/2-last-5)<.01 and math.abs(y-bottom)<.01) end
 last=x+tile.w*tile.scale/2;bottom=y
 assert(tile.hit.cfg.x==tile.cfg.x and tile.hit.cfg.y==tile.cfg.y)
end
local driver
for _,f in ipairs(frames) do if f.scripts.OnUpdate and f.scripts.OnEvent then driver=f end end
local function tick(dt)now=now+dt;driver.scripts.OnUpdate(driver,dt) end
local shift,opens,hides,owner=false,0,0,nil
function IsShiftKeyDown()return shift end
GameTooltip={SetOwner=function(_,b) owner=b;opens=opens+1 end,SetText=function() end,AddLine=function() end,
 IsOwned=function(_,b)return owner==b end,Show=function()end,Hide=function()owner=nil;hides=hides+1 end}
local action=EchoLedgerAction_bar2_1
function HasAction()return true end
function GameTooltip:SetAction()end
action.scripts.OnEnter(action);assert(owner==action);action.scripts.OnLeave(action)
assert(opens==1 and hides==1)
local f=EchoLedgerMenuTile5
local writes=0
function f.edge:SetAlpha(n)self.alpha=n;writes=writes+1 end
local b=f.hit
b.scripts.OnEnter(b);tick(.055)
assert(f.edge.alpha>.37 and f.edge.alpha<1)
tick(.06);assert(f.edge.alpha==1)
b.scripts.OnLeave(b);tick(.16)
assert(f.edge.alpha==.37)
local done=writes
for i=1,20 do tick(.02) end
assert(writes==done and opens==1 and hides==1)
shift=true
b.scripts.OnEnter(b);assert(not owner);b.scripts.OnLeave(b)
action.scripts.OnEnter(action);assert(owner==action);action.scripts.OnLeave(action)
assert(opens==2 and hides==2)
shift=false
cmd("")
local control=EchoLedgerOptions.home.links.Quests
control.scripts.OnEnter(control);tick(.04)
assert(control.hoverValue>0 and control.hoverValue<1 and opens==2)
control.scripts.OnLeave(control);tick(.16);assert(control.hoverValue==0)
local events
for _,frame in ipairs(frames) do
 if frame.scripts.OnEvent and not frame.scripts.OnUpdate then events=frame end
end
local function modifier(value)
 shift=value;events.scripts.OnEvent(nil,"MODIFIER_STATE_CHANGED","LSHIFT")
end
for _,btn in ipairs({b,control}) do
 btn.scripts.OnEnter(btn);assert(not owner)
 modifier(true);assert(not owner)
 modifier(false);btn.scripts.OnLeave(btn)
end
for _,btn in ipairs({action,EchoLedgerMeter.settings}) do
 local n=opens
 btn.scripts.OnEnter(btn);assert(owner==btn)
 modifier(true);modifier(false);assert(owner==btn and opens==n+1)
 owner=UIParent;btn.scripts.OnLeave(btn);assert(owner==UIParent);owner=nil
end
""")
print("Mixed-scale menu spacing, underline alignment, hit zones, transitions and idle writes passed")
