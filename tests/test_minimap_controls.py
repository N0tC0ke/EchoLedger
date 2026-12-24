from test_modules import vm

vm.execute("""
local driver
for _,f in ipairs(frames) do
 if f.scripts.OnEvent and f.scripts.OnUpdate then driver=f end
end
local function native(name)
 local f=CreateFrame("Frame",name)
 f.parent=Minimap
 function f:SetParent(p)self.parent=p end
 function f:GetParent()return self.parent end
 function f:GetName()return name end
 return f
end
local function click(b)b.scripts.OnClick(b,"LeftButton") end
local cmd=SlashCmdList.ECHOLEDGERPANEL
local e,m=EchoLedgerOptions,EchoLedger_map
local function toggle(label)
 for _,item in ipairs(e.items) do if item.label==label then item.fn(1);return end end
 error(label)
end
local stock={}
for _,name in ipairs({"MiniMapMailFrame","GameTimeFrame","MiniMapTracking","MinimapZoomIn",
 "MinimapZoomOut","MiniMapWorldMapButton","DragonUI_MinimapSettingsButton"}) do
 stock[#stock+1]=native(name)
end
local icon=native("LibDBIcon10_Test")
local raid=native("ProjectEbonholdRaidFinderStatus")
local loot=native("EbonholdLootCardsBag")
local pin=native("QuestMapPOI1")
function Minimap:GetChildren()return icon,raid,loot,pin end
local calendar,world,track,mail=false,false,false,true
function CalendarGetDate()return 3,12,22,2026 end
function HasNewMail()return mail end
function ToggleCalendar()calendar=true end
function ToggleWorldMap()world=true end
MiniMapTrackingDropDown={}
function ToggleDropDownMenu(_,_,menu)track=menu==MiniMapTrackingDropDown end
cmd("clean")
for _,f in ipairs(stock) do assert(f.parent.hidden) end
assert(icon.parent.hidden and raid.parent==Minimap and loot.parent==Minimap and pin.parent==Minimap)
assert(m.day.caption:find("22") and m.mail:IsShown())
click(m.day);assert(calendar)
click(m.mapTools);assert(m.mapMenu:IsShown())
click(m.mapMenu.world);assert(world and not m.mapMenu:IsShown())
click(m.mapTools);click(m.mapMenu.track);assert(track)
mail=false;now=now+3;driver.scripts.OnUpdate(driver,3);assert(not m.mail:IsShown())
cmd("ui");click(e.nav.Minimap)
toggle("Calendar date");toggle("New mail alert");toggle("Map tools")
assert(m.day.hidden and m.mail.hidden and m.mapTools.hidden)
toggle("Clean buttons");toggle("Hide addon icons")
for _,f in ipairs(stock) do assert(f.parent==Minimap) end
assert(icon.parent==Minimap)
click(e.cancel);assert(m.day:IsShown() and icon.parent.hidden)
cmd("restore")
for _,f in ipairs(stock) do assert(f.parent==Minimap) end
assert(icon.parent==Minimap)
""")
print("Minimap calendar, mail, tools, live settings and native restoration passed")
