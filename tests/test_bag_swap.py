from test_modules import vm

vm.execute("""
local events,driver
for _,f in ipairs(frames) do
 if f.scripts.OnEvent and f.scripts.OnUpdate then driver=f
 elseif f.scripts.OnEvent then events=f end
end
local cmd=SlashCmdList.ECHOLEDGERPANEL
local bag=EchoLedgerInventory
local cfg=EchoLedgerFights.meter.hud.inventory
if bag:IsShown() then cmd("bags") end
cfg.autoSort=false;cfg.width=520
local cursor,combat,placed,picked,capacity=nil,false,{},nil,0
function InCombatLockdown()return combat end
function GetCursorInfo()return cursor end
function CursorHasItem()return cursor=="item" end
function ContainerIDToInventoryID(n)return 19+n end
function GetInventoryItemTexture(unit,id)if id==21 and capacity>0 then return "bagIcon" end end
function GetContainerNumSlots(n)return n==2 and capacity or 0 end
function GetContainerItemInfo()end
function PutItemInBag(id)placed[#placed+1]=id;cursor=nil end
function PickupBagFromSlot(id)picked=id end
cmd("bags")
local b=bag.filters[4]
assert(b.empty:IsShown() and not b.art:IsShown())
assert(not bag.filters[1].bagIndex and not bag.filters[2].bagIndex and not bag.filters[7].bagIndex)
for i=1,4 do
 local button=bag.filters[i+2]
 cursor="item";button.scripts.OnReceiveDrag(button)
 assert(placed[i]==19+i and bag.bag==-1)
end
b.scripts.OnDragStart(b);assert(not picked)
capacity=22;events.scripts.OnEvent(nil,"PLAYER_EQUIPMENT_CHANGED",21)
now=now+.2;driver.scripts.OnUpdate(driver,.2)
assert(b.art:IsShown() and not b.empty:IsShown() and b.caption:find("22"))
assert(bag.itemFrame.items[2022])
local hovered,owner,line
function GameTooltip:SetOwner(b)owner=b end
function GameTooltip:IsOwned(b)return owner==b end
function GameTooltip:AddLine(s)line=line or s end
function GameTooltip:Show()end
function GameTooltip:Hide()owner=nil end
function GameTooltip:SetInventoryItem(unit,id)hovered=id end
EchoLedgerFights.meter.hud.tooltips.inventory=true
b.scripts.OnEnter(b);assert(hovered==21 and line:find("22"))
b.scripts.OnLeave(b);assert(not owner)
b.scripts.OnClick(b,"LeftButton");assert(bag.bag==2)
b.scripts.OnDragStart(b);assert(picked==21)
cursor="item";combat=true;b.scripts.OnReceiveDrag(b);b.scripts.OnClick(b,"LeftButton")
assert(#placed==4 and cursor=="item")
combat=false;ContainerIDToInventoryID=nil
CharacterBag1Slot={GetID=function()return 21 end}
b.scripts.OnClick(b,"LeftButton");assert(placed[5]==21)
cursor="spell";b.scripts.OnReceiveDrag(b);assert(#placed==5)
capacity=12;cfg.width=396;events.scripts.OnEvent(nil,"BAG_UPDATE",2)
now=now+.2;driver.scripts.OnUpdate(driver,.2)
assert(b:GetWidth()==34 and b.caption=="2")
assert(bag.itemFrame.items[2012] and not bag.itemFrame.items[2013] and not bag.itemFrame.items[2022])
""")
print("Equipped bag filters, drop targets, combat guard and compact sizing passed")
