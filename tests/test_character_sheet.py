from test_modules import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
EchoLedgerFights.meter.customWindows=true
local key,slot,native,angle,linked
local original=CreateFrame
function CreateFrame(kind,...)
 local f=original(kind,...)
 if kind=="PlayerModel" then
  function f:SetUnit(u)self.unit=u end
  function f:GetFacing()return angle or 0 end
  function f:SetFacing(a)angle=a end
 end
 return f
end
function UnitAttackPower()return 100,20,-5 end
function GetInventoryItemLink(u,i)if i<=4 then return "item:"..i end end
function GetInventoryItemTexture(u,i)if i<=4 then return "icon" end end
function GetInventoryItemDurability(i)if i==1 then return 45,90 end end
function GetItemInfo(link)return "Gear",link,2,link=="item:4" and 1 or 90 end
function PickupInventoryItem(i)slot=i end
function ToggleCharacter(tab)native=tab end
function GetBindingKey(k)if k=="TOGGLECHARACTER0" then return "C" end end
function GetBindingAction(k)if k=="C" then return "TOGGLECHARACTER0" end end
function SetOverrideBindingClick(f,_,k,b)if k=="C" then key=b end end
function ClearOverrideBindings(f)if f==EchoLedgerPaperKey then key=nil end end
function InCombatLockdown()return false end
local function click(b,m)b.scripts.OnClick(b,m or "LeftButton")end
cmd("clean")
assert(key=="EchoLedgerPaperKey")
click(EchoLedgerPaperKey)
local f=EchoLedgerCharacterSheet
assert(f:IsShown() and f.model.unit=="player" and f.itemLevel.caption:find("90"))
assert(f.score.caption:find("Est. GS") and f.edges.BOTTOMRIGHT)
assert(f.condition.caption:find("50.0%%") and f.gear[5].icon.hidden)
click(f.left);assert(angle==.4)
click(f.settings)
local settings=EchoLedgerCharacterSettings
assert(settings:IsShown() and EchoLedgerOptions.hidden)
click(settings.rows.statIcons);assert(f.lines[1].icon.hidden)
click(settings.rows.coded);assert(not EchoLedgerFights.meter.hud.paper.coded)
click(settings.rows.width);assert(f:GetWidth()==646)
click(settings.rows.height);assert(f:GetHeight()==478)
GearScoreLite={GetScore=function()return 1234,90,true end}
click(settings.rows.levelTint);assert(f.score.caption:find("GS 1234"))
click(settings.rows.levels);assert(f.gear[1].level.caption=="")
click(settings.rows.model);assert(f.model.hidden and f.vitals:IsShown())
click(f.settings);assert(settings.hidden)
for i=1,4 do click(f.tab) end
assert(f.lines[9][2].caption:find("115"))
function HandleModifiedItemClick(link)linked=link;return true end
click(f.gear[1]);assert(linked=="item:1" and not slot)
function HandleModifiedItemClick()return false end
f.gear[1].scripts.OnDragStart(f.gear[1]);assert(slot==1)
assert(f.lines[9].key=="Power" and f.lines[9].scripts.OnEnter)
local title,oldTip=nil,GameTooltip
GameTooltip={SetOwner=function() end,SetText=function(_,s) title=s end,AddLine=function() end,Show=function()end}
f.lines[9].scripts.OnEnter(f.lines[9]);assert(title:find("Melee") and title:find("Power"))
f.lines[1].scripts.OnEnter(f.lines[1]);assert(title=="Strength")
GameTooltip=oldTip
local item="item:99"
function GetContainerNumSlots(bag)return bag==0 and 1 or 0 end
function GetContainerItemLink()return item end
function GetItemInfo(link)return "Helmet",link,2,100,1,nil,"Mail",nil,"INVTYPE_HEAD","icon" end
click(f.gear[1]);assert(f.picker.rows[1].item.link==item and f.picker.rows[2].hidden)
item="item:100";click(f.picker.rows[1].equip);assert(f.picker.rows[1].item.link==item)
local equipped,held
function GetCursorInfo()end
function GetContainerItemInfo()return nil,1,false end
function PickupContainerItem(b,i)assert(b==0 and i==1);held=true end
function CursorHasItem()return held end
function ClearCursor()held=false end
function EquipCursorItem(s)equipped=s end
click(f.picker.rows[1].equip);assert(equipped==1 and not held)
click(f.original);assert(native=="PaperDollFrame" and f.hidden)
cmd("character");assert(f:IsShown())
cmd("restore");assert(not key and f.hidden)
""")
