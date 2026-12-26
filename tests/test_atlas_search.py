"""Map key, live directory, waystone gates, travel and navigation."""
from test_modules import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
local overrides={}
function GetBindingKey(k) return k end
function ClearOverrideBindings(owner) for k,v in pairs(overrides) do if v==owner then overrides[k]=nil end end end
function SetOverrideBindingClick(owner,_,k) overrides[k]=owner end
local current="Durotar"
function GetMapInfo()return current end
function GetPlayerFacing() return 0 end
function GetCurrentMapDungeonLevel()return 0 end
local px,py=.45,.4
function GetPlayerMapPosition()return px,py end
function UnitExists()return true end
function UnitIsPlayer()return false end
function UnitName()return "Test Innkeeper" end
function GetMapNameByID(i) if i==5 then return "Durotar" end end
local travel
local row={id=23,name="Orgrimmar, Durotar",mapId=5,x=.44,y=.03,unlocked=false}
ProjectEbonhold={CallboardMapAreas={[4]={name="Durotar"}},
 PortalData={[5]={map=1,left=100,right=0,top=200,bottom=0}},
 CheckpointService={GetCheckpoints=function()return {row} end,UseCheckpoint=function(id) travel=id end}}
DragonUI={WorldMap={FlightPoints={Barrens={{name="Crossroads",x=.51,y=.31,faction="Horde"}}}}}
EbonAPI={Portals={Open=function()return {{id=47,map=1,area=5,x=130,y=35}},1 end}}
if EchoLedgerMapKey then EchoLedgerMapKey.stamp=nil end
cmd("clean")
local function click(b) b.scripts.OnClick(b,"LeftButton") end
assert(overrides.M and overrides.M==EchoLedgerMapKey)
click(overrides.M)
local m=EchoLedgerMap
assert(m:IsShown() and m.hd and m.zoom==1)
do
 local world=DragonUI.WorldMap
 world.FlightPoints.Durotar={{name="New flight",x=px,y=py}}
 world.Entrances={Durotar={{name="New dungeon",x=px+.001,y=py}}}
 m.scripts.OnUpdate(m,.2)
 local layer=EchoLedger_map.bossLayer
 layer.scripts.OnUpdate(layer,.2)
 for _,list in ipairs({m.pins,layer.icons}) do
  local found={}
  for _,b in ipairs(list) do
   local p=b.sourcePoint or b.point
   if p and p.travel and b:IsShown() then found[p.travel.kind]=true end
  end
  assert(found.Flight and found.Entrance)
 end
 world.Entrances.Dalaran1={{name="Violet Hold",x=px,y=py}}
 current="Dalaran"
 layer.scripts.OnUpdate(layer,.2)
 assert(layer.floor==1 and layer.icons[1].point.travel.name=="Violet Hold")
 function GetCurrentMapDungeonLevel()return 2 end
 layer.scripts.OnUpdate(layer,.2)
 assert(layer.icons[1].hidden)
 function GetCurrentMapDungeonLevel()return 0 end
 current="Durotar"
end
local function search(q)
 m.search:SetText(q);m.search.scripts.OnTextChanged(m.search)
 assert(m.directory:IsShown(),q)
 assert(m.directory.rows[1].record,q)
 click(m.directory.rows[1])
end
local function active()
 local g=assert(EchoLedgerWaypoint)
 assert(g:IsShown() and g.trail and g.trail:IsShown())
 assert(Minimap.ledgerTrail and Minimap.ledgerTrail.used>0)
 return g
end
m.scripts.OnEvent(m,"PLAYER_TARGET_CHANGED")
px=.48
search("NPC Innkeeper")
assert(m.pinX==.45 and m.file=="Durotar")
local g=active()
assert(g.trail.dx<0 and m.canvas.ledgerTrail.used>0)
search("flight masters Crossroads")
assert(active().title:GetText():find("Crossroads"))
assert(m.canvas.ledgerTrail.used>0)
current="Elwynn"
g.scripts.OnUpdate(g,1)
assert(not g.trail:IsShown() and Minimap.ledgerTrail.used==0)
current="Durotar"
g.scripts.OnUpdate(g,1)
active()
assert(m.file=="Barrens" and m.pinY==.31)
click(m.back);assert(m.file=="Durotar")
search("teleport Orgrimmar")
assert(m.travel:IsShown() and not travel)
assert(active().title:GetText():find("Orgrimmar"))
px,py=.44,.03
g.scripts.OnUpdate(g,1)
assert(not g.trail:IsShown() and g.note:GetText():find("At destination"))
px,py=.45,.4
g.scripts.OnUpdate(g,1)
active()
click(m.travel);assert(not travel)
row.unlocked=true
search("waystone Orgrimmar")
assert(not travel)
click(m.travel);assert(travel==23)
search("dungeon entrances Wailing")
assert(active().title:GetText():find("Wailing Caverns"))
assert(m.file=="Barrens")
DragonUI.WorldMap.Entrances={Dragonblight={{name="Naxxramas",x=.873,y=.509}}}
search("entrance Naxxramas")
assert(m.file=="Dragonblight" and m.pinX==.873)
assert(not g.trail:IsShown())
search("dungeon Wailing")
assert(m.file=="WailingCaverns" and active().title:GetText():find("entrance"))
current="WailingCaverns"
g.scripts.OnUpdate(g,1)
assert(not g:IsShown() and Minimap.ledgerTrail.used==0)
current="Durotar"
search("portal 47")
assert(EchoLedgerWaypoint:IsShown() and m.pinX==.65)
click(m.world)
assert(m.file=="World" and m.globes:IsShown())
search("world kalimdor")
assert(m.file=="Kalimdor")
search("dungeon Deadmines")
assert(m.file=="TheDeadmines" and m.detail:IsShown())
click(m.home);assert(m.file=="Durotar")
click(overrides.M);assert(not m:IsShown())
""")
print("Map search and navigation passed")
