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
local c=EchoLedgerFights.meter.hud.inventory
local old=EbonAPI
local state={discovered=false}
EbonAPI={EchoCatalog={TomeEcho=function(id) if id==98765 then return 42 end end},
 State={GetEchoDiscovery=function(id)assert(id==42);return state end}}
loaded=true
local function tab(i,mouse) bag.tabs[i].scripts.OnClick(bag.tabs[i],mouse or "LeftButton") end
cmd("bags");assert(slot.hidden and slot.tome==3)
tab(10);assert(slot:IsShown())
tab(10,"RightButton");assert(c.tomeFilter==2 and slot.hidden)
state.discovered=true;tab(10);assert(slot:IsShown())
state=nil;tab(10);assert(slot.hidden)
tab(10,"RightButton");tab(10,"RightButton");assert(slot:IsShown() and slot.tome==4)
c.tabHidden[10]=true;tab(1);assert(slot:IsShown() and bag.tabs[10].hidden)
c.tabHidden[10]=nil;c.tabFirst=10
cmd("bags")
local other=CreateFrame("Frame","DragonUI_BagsterFrame1")
other.itemFrame={};other:Hide()
local hook
function other:HookScript(event,fn) assert(event=="OnShow" and not hook);hook=fn end
event("MERCHANT_SHOW");assert(hook)
other:Show();hook(other);assert(other.hidden and bag:IsShown() and bag.filter==10)
other.isBank=true;other:Show();hook(other);assert(other:IsShown())
EbonAPI=old
""")
print("Bounded item retries, merchant guards, late data and money refresh passed")
