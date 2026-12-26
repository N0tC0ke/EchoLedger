"""Marks follow each copy, including late data and higher ranks learned elsewhere."""
from test_modules import vm

vm.execute("""
local events,driver
for _,f in ipairs(frames) do
 if f.scripts.OnEvent and f.scripts.OnUpdate then driver=f
 elseif f.scripts.OnEvent then events=f end
end
local function step()
 now=now+.25;driver.scripts.OnUpdate(driver,.25)
end
local cmd=SlashCmdList.ECHOLEDGERPANEL
local bag=EchoLedgerInventory
if bag:IsShown() then cmd("bags") end
local cfg=EchoLedgerFights.meter.hud.inventory
cfg.autoSort=false
local props={201,202,203,777,-201,0}
function GetContainerNumSlots(b)return b==0 and #props or 0 end
function GetContainerItemLink(_,i)
 return "|cff0070dd|Hitem:991:201:0:0:0:0:"..props[i]..":145:45|h[Mantle]|h|r"
end
function GetContainerItemInfo(b,i)return "icon",1,false,3,nil,nil,GetContainerItemLink(b,i) end
function GetItemInfo(l)return "Mantle",l,3,40,nil,"Armor","Cloth",1,"INVTYPE_SHOULDER" end
local learned=false
function IsSpellKnown(id)return id==101 and learned end
ExtractionService={affixByEnchant={}}
cmd("bags")
local slots=bag.itemFrame.items
assert(not slots[1].affixState)
ExtractionService.affixByEnchant={
 [201]={id=101,familyId=0,rank=1,name="Evasive I"},
 [202]={id=102,familyId=1,rank=2,name="Strong II"},
 [203]={id=103,familyId=1,rank=1,name="Strong I",learned=true}}
step()
assert(slots[1].affixTag.label.caption=="!" and slots[1].search:find("evasive i"))
assert(slots[2].affixTag.label.caption=="+" and slots[2].search:find("upgrade"))
assert(slots[3].affixTag.label.caption=="A")
local function tab(i)bag.tabs[i].scripts.OnClick(bag.tabs[i],"LeftButton") end
tab(1)
assert(slots[1].hidden and slots[2].hidden and slots[3].hidden and slots[4]:IsShown())
tab(8)
assert(slots[1]:IsShown() and slots[3]:IsShown() and slots[4].hidden)
tab(2);assert(slots[1]:IsShown())
tab(1)
for i=1,3 do
 local tag=slots[i].affixTag
 assert(tag.tint and #tag.edge==4 and tag:IsShown())
end
local outline=slots[1].affixTag.edge
for i=4,6 do assert(not slots[i].affixState) end
learned=true;events.scripts.OnEvent(nil,"SPELLS_CHANGED");step()
assert(slots[1].affixState=="known")
assert(slots[1].affixTag.edge==outline and slots[1].affixTag.state=="known")
props[1],props[6]=0,201
events.scripts.OnEvent(nil,"BAG_UPDATE");step()
assert(slots[1].affixTag.hidden and slots[6].affixTag:IsShown())
cfg.affixMarks=false;events.scripts.OnEvent(nil,"BAG_UPDATE");step()
assert(slots[6].affixTag.hidden and slots[6].search:find("affix"))
assert(slots[6].hidden and slots[1]:IsShown())
cfg.grid=false;tab(8)
assert(bag.tabs[8]:IsShown() and slots[6]:IsShown() and slots[1].hidden)
""")
