from test_modules import vm

vm.execute("""
local events,driver
for _,f in ipairs(frames) do
 if f.scripts.OnEvent and f.scripts.OnUpdate then driver=f
 elseif f.scripts.OnEvent then events=f end
end
local function refresh()
 events.scripts.OnEvent(nil,"BAG_UPDATE",0)
 now=now+.25;driver.scripts.OnUpdate(driver,.25)
end
local bag=EchoLedgerInventory
local cmd=SlashCmdList.ECHOLEDGERPANEL
if bag:IsShown() then cmd("bags") end
local c=EchoLedgerFights.meter.hud.inventory
c.autoSort=false;c.grid=true;c.view=3;c.order=4;c.width=800;c.height=460
local count,reads,subtype,amount=100,0,"Food",2
function GetContainerNumSlots(b) return b==0 and count or 0 end
function GetContainerItemLink(_,i) return i<=50 and "item:777:0" or "item:777:1" end
function GetContainerItemInfo(b,i) return "icon",amount,false,1,nil,nil,GetContainerItemLink(b,i) end
function GetItemInfo(link)
 reads=reads+1
 return "Snack",link,1,1,nil,"Consumable",subtype
end
cmd("bags")
local first=bag.itemFrame.items[1]
assert(bag:IsShown() and first:IsShown())
local resized=0
local scale=first.SetScale
function first:SetScale(s) resized=resized+1;scale(self,s) end
local checks=0
EbonAPI=EbonAPI or {}
EbonAPI.Affixes={GetFromLink=function(link) checks=checks+1 end}
reads=0;amount=7;refresh()
assert(checks==2,checks)
assert(reads==2,reads)
assert(first.stack.caption=="7" and resized==0)
subtype="Drink";refresh()
assert(first.subtype=="Drink" and resized==1)
for i=1,20 do refresh() end
assert(reads==44 and resized==1)
count=1;refresh()
assert(bag.pages==1 and not bag.itemFrame.items[2])
c.width=195;refresh()
assert(bag:IsShown() and not first:IsShown() and not bag.tabs:IsShown())
c.width=800;refresh()
assert(bag:IsShown() and first:IsShown() and bag.tabs:IsShown())
""")
print("Duplicate links, layout reuse, changed subtype, bag shrink and resize recovery passed")
