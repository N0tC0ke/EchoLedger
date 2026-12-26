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
local combat=true
function InCombatLockdown()return combat end
local selected,reads=0,0
function SetMapToCurrentZone()selected=selected+1 end
local file="Durotar"
function GetMapInfo()return file end
function GetCurrentMapDungeonLevel()return 0 end
function GetNumMapOverlays()return 1 end
function GetMapOverlayInfo()reads=reads+1;return "area",311,99,15,34 end
function GetPlayerMapPosition(unit)if unit=="player" then return .5,.6 end return .4,.4 end
function GetNumPartyMembers()return 1 end
function UnitExists()return true end
function UnitIsUnit(a,b)return a==b end
cmd("map")
local z=EchoLedgerMap
assert(z:IsShown() and z.file==file and z.zoom==1 and #z.tiles==14 and selected==0)
assert(z.pins[1]:IsShown() and z.pins[2]:IsShown())
local count=reads
for i=1,20 do z.scripts.OnUpdate(z,.16) end
assert(reads==count)
click(z.plus);assert(z.zoom==1.5)
function z.canvas:GetLeft()return 0 end
function z.canvas:GetTop()return z.h end
function z.canvas:GetEffectiveScale()return 1 end
function GetCursorPosition()return z.w*.5,z.h*.5 end
function IsShiftKeyDown()return true end
z.canvas.scripts.OnMouseUp(z.canvas,"LeftButton")
assert(z.pinFile==file and math.abs(z.pinX-.5)<.001 and z.pins[3]:IsShown())
z.canvas.scripts.OnMouseUp(z.canvas,"RightButton");assert(not z.pinFile and z.zoom==1.5)
function IsShiftKeyDown()return false end
z.canvas.scripts.OnMouseUp(z.canvas,"LeftButton")
assert(z.zoom==1.5)
function GetCursorPosition()return z.w*.25,z.h*.35 end
local u,v=z.x+.25/z.zoom,z.y+.65/z.zoom
z.canvas.scripts.OnMouseWheel(z.canvas,1)
assert(z.zoom==2 and math.abs(z.x+.25/z.zoom-u)<.00001 and math.abs(z.y+.65/z.zoom-v)<.00001)
z.pins[1].scripts.OnMouseWheel(z.pins[1],-1)
assert(z.zoom==1.5 and math.abs(z.x+.25/z.zoom-u)<.00001)
file="Barrens";z.scripts.OnEvent(z,"WORLD_MAP_UPDATE");z.scripts.OnUpdate(z,.2)
assert(z.file==file and z.zoom==1)
click(z.detail)
assert(z.hd)
for i=1,3 do click(z.plus) end
assert(#z.tiles>16 and #z.tiles<=300)
click(z.reset)
ProjectEbonhold=ProjectEbonhold or {}
ProjectEbonhold.JournalData={dungeons={{name="Wailing Caverns",bosses={{name="Lady Anacondra",pin={1,.45,.52}}}}}}
local pin
for _,b in ipairs(z.pins) do if b.entry and b.entry[4]=="Wailing Caverns" then pin=b end end
assert(pin)
pin.scripts.OnMouseUp(pin)
local book=z.book
assert(book:IsShown() and book.rows[1].boss=="Lady Anacondra")
book.rows[1].scripts.OnEnter(book.rows[1]);book.rows[1].scripts.OnLeave(book.rows[1])
click(book.floor)
assert(z.remote=="WailingCaverns" and z.floor==1 and selected==0)
assert(#z.points==1 and z.points[1][1]=="Lady Anacondra")
book.rows[1].scripts.OnMouseUp(book.rows[1])
assert(not book:IsShown() and z.zoom==2)
click(z.home)
assert(z.file==file and not z.remote and not book:IsShown())
click(z.bosses);click(book.next);assert(book.page==2)
local flat=book.rows[5]
assert(flat.entry[5]=="ZulFarrak")
flat.scripts.OnMouseUp(flat)
click(book.floor)
assert(z.floor==0 and z.file=="ZulFarrak")
click(z.home)

click(z.close);assert(z.hidden)
m.mapTools.scripts.OnClick(m.mapTools,"RightButton")
assert(z:IsShown());click(z.settings);assert(not e.hidden and z.hidden)
click(e.cancel)
click(m.mapMenu.world);assert(z:IsShown() and selected==0)
click(z.close)
combat=false
cmd("map");assert(z:IsShown() and selected==1);cmd("map");assert(z.hidden)
local hud=m.hdMap
assert(hud and hud:IsShown())
file="Durotar"
hud.scripts.OnUpdate(hud,.2)
assert(hud.used>0 and hud.used<=4 and hud.arrow:IsShown())
local tile=hud[1]
hud.scripts.OnUpdate(hud,.2)
assert(tile==hud[1])
hud.scripts.OnClick(hud,"LeftButton")
assert(z:IsShown() and z.hd and z.file==file and z.zoom>=1)
click(z.close)
file="UnknownTerrain"
hud.scripts.OnUpdate(hud,.2)
assert(hud.used==0 and not hud.arrow:IsShown())
cmd("restore")
assert(not hud:IsShown())
for _,f in ipairs(stock) do assert(f.parent==Minimap) end
assert(icon.parent==Minimap)
""")
print("Minimap calendar, mail, tools, live settings and native restoration passed")
