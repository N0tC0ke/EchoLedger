"""Astral never spends resources, respects missing data and stale quotes."""
from test_modules import vm
vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
cmd("clean")
local tile=assert(EchoLedgerMenuTile14)
assert(tile:IsShown() and tile.title:GetText():find("Astral"))
tile.hit.scripts.OnClick(tile.hit,"LeftButton")
assert(EchoLedgerAstral:IsShown())
tile.hit.scripts.OnClick(tile.hit,"LeftButton")
assert(not EchoLedgerAstral:IsShown())
cmd("astral")
local f=EchoLedgerAstral
assert(f and f:IsShown())
local events,receive,calls={},{},{}
local link="item:99:0:0:0:0:0:123"
function GetContainerItemLink(b,s) if b==0 and s==1 then return link end end
function GetContainerNumSlots(b) return b==0 and 1 or 0 end
function GetItemInfo(l) return "Test gear",l,5 end
function GetCurrentMapAreaID() return 7 end
ProjectEbonhold={PortalData={[7]={left=100,right=0,top=200,bottom=0,map=1}}}
EbonAPI={
 On=function(_,k,fn) events[k]=fn end,
 Decoders={subscribe=function(k,fn) receive[k]=function(v) fn(v,k) end;return true end},
 Portals={Open=function()return {{id=1,map=1,area=7,x=150,y=25}},1 end},
 Ebonhold={PlayerPosition=function()return {north=150,west=28,serverMap=1} end},
 Affixes={GetFromLink=function()return {enchantId=123,spellId=32,name="Test"}end,
 IsLearnedReceived=function()return false end,IsLearned=function()return true end,
 ServerPosition=function(b,s) return 255,22+s end},
 State={GetRun=function()return {acceptedRezs=1,acceptedRezsMax=3}end,
 GetActiveWishlist=function()return {echoes={{spellId=88,stacks=3}}} end,
 GetOwned=function()return {perks={{spellId=88,stack=2}}} end,
 GetLocked=function()return {perks={}} end},
 Actions=setmetatable({},{__index=function(_,k)return function(...) calls[#calls+1]={k,...};return {sent=true} end end})}
cmd("portals")
assert(f.rows[1].entry.x==.75 and f.rows[1].entry.y==.25)
local portals={}
for i=1,130 do portals[i]={id=i,map=1,area=7,x=150,y=130-i} end
local pos={north=150,west=0,serverMap=1}
EbonAPI.Portals.Open=function()return portals,1 end
EbonAPI.Ebonhold.PlayerPosition=function()return pos end
cmd("portals")
local cached=f.rows[1].entry
assert(cached.portal.id==130)
f.scripts.OnMouseWheel(nil,-12)
assert(f.rows[1].entry.portal.id==106)
f.scripts.OnMouseWheel(nil,12)
pos.west=91
f.scripts.OnUpdate(nil,2.1)
assert(f.rows[1].entry.portal.id==39)
pos.west=0
f.scripts.OnUpdate(nil,2.1)
assert(f.rows[1].entry==cached)
table.remove(portals)
events.SERVER_PORTALS("SERVER_PORTALS")
f.scripts.OnUpdate(nil,.3)
assert(#f.data==129 and f.rows[1].entry.portal.id==129)
WorldMapFrame=CreateFrame("Frame",nil,UIParent)
WorldMapFrame:Show()
WorldMapButton=CreateFrame("Frame",nil,WorldMapFrame)
function WorldMapButton:GetWidth() return 600 end
function WorldMapButton:GetHeight() return 400 end
Minimap=Minimap or CreateFrame("Frame",nil,UIParent)
function Minimap:GetWidth() return 180 end
function Minimap:GetZoom() return 2 end
local angle=0
function GetPlayerFacing() return angle end
pos.west=95
f.rows[1].scripts.OnClick(f.rows[1])
local g=EchoLedgerWaypoint
local function tick() g.scripts.OnUpdate(g,2) end
local mini,world=Minimap.ledgerTrail,WorldMapButton.ledgerTrail
assert(mini.used>0 and world.used>0)
local trail=assert(g.trail)
assert(trail:IsShown() and trail.dx>.99 and math.abs(trail.dy)<.01)
angle=math.pi/2
g.scripts.OnUpdate(g,.06)
assert(trail.dy<-.99)
angle=math.pi*1.5
g.scripts.OnUpdate(g,.06)
assert(trail.dy>.99)
local first=mini[1]
local placements=0
local set=first.SetPoint
function first:SetPoint(...) placements=placements+1;return set(self,...) end
for i=1,100 do tick() end
assert(placements==0)
pos.serverMap=2
tick()
assert(not trail:IsShown() and mini.used==0 and world.used==0)
pos.serverMap=1
pos.west=1
tick()
assert(not trail:IsShown() and mini.used==0 and world.used==0)
pos.west=95
tick()
assert(trail:IsShown() and mini.used>0 and mini[1]==first and world.used>0)
f.actions[5].scripts.OnClick()
assert(mini.used==0 and world.used==0 and not g:IsShown() and not trail:IsShown())
WorldMapDetailFrame=WorldMapButton
local button={x=594}
function button:GetPoint() return "CENTER",WorldMapDetailFrame,"TOPLEFT",self.x,-100 end
function button:GetScript() return self.click end
function button:HookScript(_,fn) self.click=fn end
function button:IsObjectType(k) return k=="Button" end
ProjectEbonholdPortalTooltip={
 HookScript=function(self,k,fn) self[k]=fn end,
 GetOwner=function() return button end,AddLine=function() end}
cmd("portals")
ProjectEbonholdPortalTooltip:OnShow()
button.click(button,"LeftButton")
assert(g:IsShown() and mini.used>0 and world.used>0)
button.x=588
button.click(button,"LeftButton")
assert(g:IsShown())
button.click(button,"LeftButton")
assert(not g:IsShown() and mini.used==0)
cmd("wishlist")
tile.hit.scripts.OnClick(tile.hit,"RightButton")
assert(f:IsShown() and f.tab=="portals")
cmd("wishlist")
assert(f.rows[1].entry.value:find("2/3"))
cmd("survival")
assert(f.rows[1].entry.value:find("2/3"))
cmd("anvil")
assert(f.rows[1].entry.value:find("Review"))
f.rows[1].scripts.OnClick(f.rows[1])
f.actions[1].scripts.OnClick()
assert(calls[#calls][1]=="QueryExtractionCost" and calls[#calls][2]==255 and calls[#calls][3]==23)
link="item:100"
receive[511]({cost=12345})
f.scripts.OnUpdate(f,.3)
assert(f.message:find("discarded"))
cmd("specs")
f.actions[2].scripts.OnClick()
receive[1300]({specIndex=1,ranks={[9001]=2}})
assert(not f.rows[1].entry)
receive[1300]({specIndex=2,ranks={[9001]=2}})
f.scripts.OnUpdate(f,.3)
assert(f.rows[1].entry)
for _,c in ipairs(calls)do assert(c[1]=="QueryExtractionCost" or c[1]=="PreviewSpecTalents" or c[1]=="RequestPortals")end
for _,tab in ipairs({"farm","impact","diagnostics","wishlist","survival","portals"}) do cmd(tab) end
""")
print("Astral tabs, portal conversion, status, item identity and preview routing passed")
