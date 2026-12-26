from test_modules import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
local e=EchoLedgerOptions
local function click(b)b.scripts.OnClick(b,"LeftButton") end
local function selectTile(i)
 local b=_G["EchoLedgerMenuTile"..i]
 b.scripts.OnMouseDown(b,"LeftButton");b.scripts.OnMouseUp(b,"LeftButton")
end
local function option(name)
 for _,opt in ipairs(e.items) do if opt.label==name then return opt end end
 error(name)
end
cmd("clean")
local h=EchoLedgerFights.meter.hud
local c=h.shortcuts
c.items[1]={width=127,textColor=5,stripe=false,opacity=64}
c.items[12]={width=88,freeSpace=false}
c.offsets[12]={x=.3,y=.33}
h.surfaces.menu1.preset=3
cmd("ui")
selectTile(1);option("Copy style").fn()
selectTile(12);option("Tooltips").fn()
option("Paste style").fn()
click(e.apply);h=EchoLedgerFights.meter.hud;c=h.shortcuts
assert(c.items[12].width==127 and not c.items[12].freeSpace and c.items[12].stripe==false)
assert(h.surfaces.menu12.preset==3 and h.surfaces.menu12~=h.surfaces.menu1)
assert(h.tooltips.menu12 and not h.tooltips.menu1)
assert(c.offsets[12].x==.3)
cmd("ui");selectTile(12);option("Apply to all").fn()
click(e.undo);click(e.apply);h=EchoLedgerFights.meter.hud
assert(not h.shortcuts.items[5] or h.shortcuts.items[5].width~=127)
cmd("ui");selectTile(12);option("Apply to all").fn()
click(e.apply);h=EchoLedgerFights.meter.hud;c=h.shortcuts
for i=1,14 do
 assert(c.items[i].width==127 and c.items[i].textColor==5)
 assert(h.tooltips["menu"..i]==(i==12))
end
cmd("ui");selectTile(1);click(e.looks)
option("Copy look").fn()
selectTile(12);click(e.looks)
option("Preset").fn(1)
option("Paste look").fn()
click(e.apply);h=EchoLedgerFights.meter.hud
assert(h.surfaces.menu12.preset==3 and h.surfaces.menu12~=h.surfaces.menu1)
local owner
GameTooltip={SetOwner=function(_,b) owner=b end,SetText=function()end,Show=function()end,
 IsOwned=function(_,b)return owner==b end,Hide=function()owner=nil end,SetAction=function()end}
local b=EchoLedgerMenuTile12.hit
b.scripts.OnEnter(b);assert(owner==b);b.scripts.OnLeave(b);assert(not owner)
local a=EchoLedgerAction_bar2_1
function HasAction()return true end
h.tooltips.bar2=false;a.scripts.OnEnter(a);assert(not owner)
h.tooltips.bar2=true;a.scripts.OnEnter(a);assert(owner==a);a.scripts.OnLeave(a)
local driver
for _,f in ipairs(frames) do if f.scripts.OnUpdate and f.scripts.OnEvent then driver=f end end
local function tick()now=now+.25;driver.scripts.OnUpdate(driver,.25)end
function UnitPowerMax(u)return u=="target" and 0 or 100 end
function UnitClassification()return "normal" end
function UnitLevel(u)return u=="target" and 12 or 40 end
function UnitResistance()return 0,0 end
tick();tick()
local t=EchoLedger_target
assert(t.noPool and t.mp.hidden and t.values[2].caption=="")
assert(t.badge.caption:find("Lv 12") and not t.badge.caption:find("Normal"))
assert(t.hp.h>t.cfg.hpHeight and EchoLedger_plates.info.hidden and EchoLedger_plates.bg.hidden)
function UnitPowerMax()return 100 end
tick();assert(not t.noPool and t.hp.h==t.cfg.hpHeight and t.values[2].caption~="")
""")
print("Tooltip choices, shortcut style transfer, undo and target transitions passed.")
