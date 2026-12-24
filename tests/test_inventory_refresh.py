from test_modules import vm

vm.execute("""
local events,driver
for _,f in ipairs(frames) do
 if f.scripts.OnEvent and f.scripts.OnUpdate then driver=f
 elseif f.scripts.OnEvent then events=f end
end
local function event(...)events.scripts.OnEvent(nil,...) end
local function step(n)
 for i=1,n do now=now+.25;driver.scripts.OnUpdate(driver,.25) end
end
local cmd=SlashCmdList.ECHOLEDGERPANEL
local bag=EchoLedgerInventory
if bag:IsShown() then cmd("bags") end
EchoLedgerFights.meter.hud.inventory.autoSort=false
local reads,loaded,cash=0,false,100
function GetMoney()return cash end
function GetContainerNumSlots(b)return b==0 and 1 or 0 end
function GetContainerItemLink()return "item:98765" end
function GetContainerItemInfo()return "icon",1,false,1,nil,nil,GetContainerItemLink() end
function GetItemInfo(l)
 if l=="item:98765" then
  reads=reads+1
  if loaded then return "Snack",l,1,1,nil,"Consumable","Food & Drink" end
 end
end
cmd("bags");event("MERCHANT_SHOW")
local slot=bag.itemFrame.items[1]
assert(slot.guard:IsShown())
reads=0;step(80)
assert(reads==5,reads)
local original=bag.money.caption
for i=1,50 do cash=cash+10000;event("PLAYER_MONEY");step(1) end
assert(reads==5 and original~=bag.money.caption,reads)
event("GET_ITEM_INFO_RECEIVED",1,true);event("GET_ITEM_INFO_RECEIVED",98765,false);step(2)
assert(reads==5)
loaded=true;event("GET_ITEM_INFO_RECEIVED",98765,true);step(2)
assert(reads==6 and slot.itemName=="Snack" and slot.guard.hidden and not slot.favorite,reads)
loaded=false;event("BAG_UPDATE");cmd("bags");reads=0;step(80)
assert(reads==0)
""")
print("Bounded item retries, merchant guards, late data and money refresh passed")
