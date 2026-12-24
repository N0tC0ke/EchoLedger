"""Inventory binding, merchant guard and exact-ID favorites in simulated bags."""
from test_modules import vm

vm.execute("""
local events,driver
for _,f in ipairs(frames) do
 if f.scripts.OnEvent and f.scripts.OnUpdate then driver=f
 elseif f.scripts.OnEvent then events=f end
end
local function event(...)events.scripts.OnEvent(nil,...) end
local function step() now=now+.25;driver.scripts.OnUpdate(driver,.25) end
local cmd=SlashCmdList.ECHOLEDGERPANEL
local bag=EchoLedgerInventory
if bag:IsShown() then cmd("bags") end
local c=EchoLedgerFights.meter.hud.inventory
c.autoSort=false;c.itemMenu=true;c.grid=true
local ids={7701,7701,7702,7703,7704,7705,7705,7706}
local binding={"Binds when equipped","Soulbound","Binds when picked up","Account Bound","Armor","Food","Food","Food"}
function GetContainerNumSlots(b)return b==0 and #ids or 0 end
function GetContainerItemLink(_,i)return "item:"..ids[i] end
function GetContainerItemInfo(b,i)return "icon",2,false,3,nil,nil,GetContainerItemLink(b,i) end
function GetItemInfo(l)
 if tonumber(l:sub(6))>7704 then return "Snack",l,1,1,nil,"Consumable","Food",20,"" end
 return "Mantle",l,3,40,nil,"Armor","Cloth",1,"INVTYPE_SHOULDER"
end
local scans=0
local function mock(f)
 function f:SetOwner()end
 function f:ClearLines()end
 function f:NumLines()return 2 end
 function f:SetBagItem(_,i)
    scans=scans+1
    EchoLedgerBindingScanTextLeft2={GetText=function() return binding[i] end}
 end
end
if EchoLedgerBindingScan then mock(EchoLedgerBindingScan) end
local create=CreateFrame
function CreateFrame(k,n,...)
 local f=create(k,n,...)
 if n=="EchoLedgerBindingScan" then mock(f) end
 return f
end
local function click(b)b.scripts.OnClick(b,"LeftButton") end
local function menu(b)b.scripts.OnMouseUp(b,"MiddleButton");return bag.itemMenu end
cmd("bags")
local s=bag.itemFrame.items
assert(s[1].binding=="boe" and s[2].binding=="soul" and s[3].binding=="bop")
assert(s[1].bindingTag.label.caption:find("BoE") and s[2].bindingTag.label.caption:find("SB"))
local before=scans
click(bag.tabs[10])
assert(scans==before and s[1]:IsShown() and s[5]:IsShown() and s[2].hidden and s[3].hidden and s[4].hidden)
click(bag.settings)
local opts=EchoLedgerBagSettings.rows
click(opts.ahMode);assert(s[5].hidden)
click(opts.boe);assert(s[1].bindingTag.hidden)
click(opts.ahTab);assert(bag.filter==1 and bag.tabs[10].hidden)
click(bag.settings)
event("MERCHANT_SHOW")
assert(s[1].guard:IsShown() and s[2].guard.hidden and not s[1].context)
binding[1],binding[2]=binding[2],binding[1]
event("BAG_UPDATE",0)
assert(s[1].guard.hidden and s[2].guard:IsShown())
click(bag.settings);click(opts.protectBoe);assert(s[2].guard.hidden);click(bag.settings)
event("MERCHANT_CLOSED")
-- A normal right-click must reach the native template without a menu.
local slot=s[6]
assert(slot.context)
assert(slot.registeredClicks[1]=="LeftButtonUp" and slot.registeredClicks[2]=="RightButtonUp")
assert(slot.scripts.OnClick==slot.nativeClick) -- the native XML owns the actual click
slot.scripts.OnMouseUp(slot,"RightButton")
assert(not bag.itemMenu or not bag.itemMenu:IsShown())
local p=menu(slot)
assert(p:IsShown() and p.note.caption:find("x4"))
click(p.favorite)
assert(s[6].favorite and s[7].favorite and not s[8].favorite and s[6].hidden)
click(bag.tabs[7]);assert(s[6]:IsShown())
menu(s[7]);assert(p.delete.hidden);click(p.favorite)
assert(not s[6].favorite and not s[7].favorite)
click(bag.tabs[1])
local picked,deleted=false,false
function GetCursorInfo() if picked then return "item",7706,"item:7706" end end
function PickupContainerItem(b,i)assert(b==0 and i==8);picked=true end
function ClearCursor()picked=false end
function DeleteCursorItem()deleted=true end
menu(s[8]);click(p.delete);assert(not picked and p.confirm);click(p.cancel);assert(not deleted)
menu(s[8]);click(p.delete);ids[8]=7707;click(p.delete);assert(not picked and not deleted)
ids[8]=7706;menu(s[8]);click(p.delete);click(p.delete);assert(deleted)
""")
