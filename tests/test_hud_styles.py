from test_modules import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
local e=EchoLedgerOptions
local function click(b)b.scripts.OnClick(b,"LeftButton")end
local function opt(label,d)
 for _,item in ipairs(e.items) do if item.label==label then item.fn(d or 1);return end end
 error(label)
end
local driver,events
for _,f in ipairs(frames) do
 if f.scripts.OnEvent and f.scripts.OnUpdate then driver=f
 elseif f.scripts.OnEvent then events=f end
end
local function step()
 now=now+.2;driver.scripts.OnUpdate(driver,.2)
end
cmd("clean")
local h=EchoLedgerFights.meter.hud
h.inventory.autoSort=false;h.inventory.itemStyle=1;h.inventory.view=1
h.chat.enabled=true;h.chat.tabs=true;h.chat.height=220
function GetContainerNumSlots(i)return i==0 and 1 or 0 end
function GetContainerItemInfo()return "icon",1,false,3,nil,nil,"item:12345" end
function GetItemInfo(l)return "Opal",l,3,44,nil,"Gem","Red",nil,"","icon" end
local bag=EchoLedgerInventory
if bag:IsShown() then cmd("bags") end
cmd("bags");cmd("ui");click(e.nav.Inventory)
local tile=bag.tiles[1]
local slot=bag.itemFrame.items[1];local handler=slot.scripts.OnClick
opt("Layout",2)
assert(tile.meta:IsShown() and tile.meta.caption:find("Pack #1"))
for i=2,6 do
 opt("Item style")
 assert(tile.itemEdges[1]:IsShown()==(i~=6) and tile.stripe.hidden)
 assert(bag.itemFrame.items[1]==slot and slot.scripts.OnClick==handler)
end
opt("Item style");opt("Layout")
assert(tile.stripe:IsShown() and tile.meta.hidden and tile.label.hidden)
click(e.nav.Chat)
local chat=EchoLedger_chat
chat.filter=1;click(e.preview)
local line,link=chat.rows[1][1],chat.rows[2][2]
assert(link and link.link.id:find("6948"))
for i=2,5 do
 opt("Messages")
 assert(line.band:IsShown() and chat.filters[1].tabFill:IsShown())
end
for i=2,6 do
 opt("Linked items")
 assert(link.itemEdges[1]:IsShown()==(i~=6))
end
opt("Background",5)
opt("Messages");assert(line.band.hidden and chat.filters[1].tabFill.hidden)
click(e.cancel)
assert(EchoLedgerFights.meter.hud.chat.itemStyle==1)
local t=EchoLedger_target
local edge=100
function t:GetRight()return edge end
function t:GetEffectiveScale()return UIParent:GetEffectiveScale() end
function t.side:SetPoint(point,parent,relative)self.sideAnchor=point;self.relative=relative end
local rank,level,hostile="rare",42,true
function UnitClassification()return rank end
function UnitIsPlayer()return false end
function UnitCanAttack()return hostile end
function UnitLevel(u)return u=="player" and 40 or level end
function UnitDebuff(u,i)
 if u=="target" and i<7 then
  return "Curse "..i,nil,"icon",i,nil,21,now+15,i==2 and "player" or "party1",nil,nil,i
 end
end
local function update()
 events.scripts.OnEvent(nil,"UNIT_AURA","target");step()
end
update()
assert(t.side.count==4 and t.side.slots[2].note.caption=="2")
local normal=UnitDebuff
function UnitDebuff(u,i)
 if i==6 then return "Frostbrand Attack",nil,"frost",1,nil,8,now+4,nil,nil,nil,8034 end
 return normal(u,i)
end
SlashCmdList.ECHOLEDGERPANEL("priority")
local p=EchoLedgerDebuffPriority
local pr=EchoLedgerArchive().meter.hud.debuffPriority
assert(p:IsShown() and p.live[6].id==8034)
p.live[6].scripts.OnClick(p.live[6],"RightButton")
assert(pr.enabled and pr.rules[1].id==8034)
update()
assert(t.side.slots[1].tipIndex==6 and t.side.slots[1].tipName=="Frostbrand Attack")
p.live[3].scripts.OnClick(p.live[3],"LeftButton")
p.rules[2].up.scripts.OnClick(p.rules[2].up)
p.switches.only.scripts.OnClick(p.switches.only)
update();assert(t.side.count==2 and t.side.slots[1].tipIndex==3 and t.side.slots[2].tipIndex==6)
p.switches.only.scripts.OnClick(p.switches.only)
pr.enabled=false;p:Hide();UnitDebuff=normal;update()
assert(t.side.sideAnchor=="TOPLEFT" and t.side.relative=="BOTTOMLEFT")
local style=EchoLedgerFights.meter.hud.auraStyle
assert(t.side.slots[2].x==t.cfg.sideSize+style.gap and t.side.slots[2].y==0)
assert(t.side.slots[1].progress:IsShown() and t.side.slots[1].plate:IsShown())
local oldSize,oldCount,oldWidth=t.cfg.sideSize,t.cfg.sideCount,t:GetWidth()
t.cfg.sideSize=36;t.cfg.sideCount=6;t:SetWidth(160);update()
assert(t.side.slots[5].x==0 and t.side.slots[5].y==-(36+style.gap))
t.cfg.sideSize=oldSize;t.cfg.sideCount=oldCount;t:SetWidth(oldWidth);update()
edge=UIParent:GetWidth()-2;update()
assert(t.side.relative=="BOTTOMLEFT")
style.debuffFlow=2;update();assert(t.side.relative=="BOTTOMRIGHT" and t.side.slots[2].x<0)
style.debuffFlow=1;t.cfg.debuffBelow=false;update()
assert(t.side.sideAnchor=="TOPRIGHT" and t.side.relative=="TOPLEFT")
t.cfg.debuffBelow=true;update()
assert(t.rankBG:IsShown() and not t.lastDanger and t.badge.caption:find("Rare"))
assert(t.rankKind=="rare" or t.rankKind=="rareelite")
rank="elite";level=43;t.cfg.sideMine=true;update()
assert(t.side.count==1 and t.side.slots[1].tipIndex==2 and t.side.slots[2].hidden)
assert(t.lastDanger and t.badge.caption:find("!") and t.badge.caption:find("+3",1,true))
rank="worldboss";level=40;step();assert(t.lastDanger and t.badge.caption:find("Boss") and t.side.relative=="BOTTOMLEFT")
assert(t.rankKind=="boss" and t.rankArt:IsShown())
rank="normal";level=-1;step();assert(t.lastDanger and not t.badge.caption:find("Boss"))
rank="normal";level=40;step();assert(not t.lastDanger and t.rankBG.hidden)
level=43;t.cfg.dangerGap=5;step();assert(not t.lastDanger)
level=45;step();assert(t.lastDanger)
local sources={"party1","pet","party2","party3","player","vehicle"}
function UnitDebuff(u,i)
 if u=="target" and sources[i] then
  return "Curse "..i,nil,"icon",i,nil,21,i==1 and now-1 or now+15,sources[i],nil,nil,i
 end
end
t.cfg.sideMine=false;update()
local slots=t.side.slots
assert(t.side.count==4 and slots[1].tipIndex==2 and slots[2].tipIndex==3)
assert(slots[3].tipIndex==5 and slots[4].tipIndex==6 and slots[4].note.caption=="6")
t.cfg.sidePriority=false;update()
assert(slots[3].tipIndex==4 and slots[4].tipIndex==5)
t.cfg.sidePriority=true;t.cfg.sideCount=1;sources[2]="party2";update()
assert(t.side.count==1 and slots[1].tipIndex==5 and slots[2].hidden)
sources={};update();assert(t.side.count==0 and t.side.hidden)
hostile=false;step();assert(t.side.hidden and t.badge.hidden)
assert(t.rankArt.hidden and not t.rankKind and t.rankPad==0)
do
 local prev=InCombatLockdown
 function InCombatLockdown()return true end
 local e=EchoLedgerOptions
 cmd("ui")
 for name,b in pairs(e.nav) do b.scripts.OnClick(b);assert(not e.hidden,name) end
 e.cancel.scripts.OnClick(e.cancel)
 InCombatLockdown=prev
end
""")
print("Chat rows, linked items, inventory layouts, target effects and warnings passed")
