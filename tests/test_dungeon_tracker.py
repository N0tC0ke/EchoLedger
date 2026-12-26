from test_modules import vm

vm.execute("""
local driver
for _,f in ipairs(frames) do
 if f.scripts.OnEvent and f.scripts.OnUpdate then driver=f end
end
local function tick()
 now=now+1;driver.scripts.OnUpdate(driver,1)
end
local cmd=SlashCmdList.ECHOLEDGERPANEL
local function click(b)b.scripts.OnClick(b,"LeftButton") end
local function native(name)
 local f=CreateFrame("Frame",name)
 f.parent=UIParent
 function f:SetParent(p)self.parent=p end
 function f:GetParent()return self.parent end
 function f:GetName()return name end
 return f
end
local eye=native("MiniMapLFGFrame")
eye.point={"TOP",UIParent,"TOP",2,-8}
function eye:GetNumPoints()return 1 end
function eye:GetPoint()return unpack(self.point) end
function eye:SetPoint(...)self.point={...} end
function eye:GetFrameStrata()return "LOW" end
local function menu()end
eye:SetScript("OnClick",menu)
local tracker=native("EbonProgress")
ProjectEbonhold.InstanceTracker={GetFrame=function()return tracker end}
local other=native("Other")
local receive,requests=nil,0
EbonAPI.Decoders={subscribe=function(n,cb)assert(n==1293 and not receive);receive=cb;return true end}
EbonAPI.Actions=EbonAPI.Actions or {}
EbonAPI.Actions.RequestInstanceTracker=function()requests=requests+1 end
function IsInInstance()return true,"party" end
cmd("clean");tick();tick()
assert(eye.parent==EchoLedger_map and eye.point[2]==Minimap and eye.scripts.OnClick==menu)
assert(receive and requests==1)
cmd("ui");local e=EchoLedgerOptions;click(e.nav.Dungeons)
local f=EchoLedgerDungeonProgress
assert(f.previewBadge:IsShown() and tracker.parent==UIParent)
local hit=f.rows[2].hit
hit.scripts.OnEnter(hit)
local tip=f.dropPreview
assert(tip:IsShown() and #tip.items==5 and tip.title.caption:find("Viscous Fallout"))
assert(tip.rows[1].label.caption:find("Hydrocane") and tip.rows[1].chance.caption:find("33.33%",1,true))
assert(not tip.rows[4].stripe.hidden and tip.rows[6].stripe.hidden)
hit.scripts.OnLeave(hit);assert(tip.hidden and not tip.owner)
local original,zone=hit.boss,hit.instance
ProjectEbonhold.RaidFinder={GetRelease=function()return 3 end}
ProjectEbonhold.JournalData={dungeons={{name=zone,bosses={{name=original,loot={
 {1,{false,20,30},"3:2"},{2,"x2-6","!0:2"},{2,50,"4:1"},{2,"x2-6","0:2"},{2,99}
}}}}},items={{"Hydrocane",3},{"Bonus",2}}}
hit.torment=2;hit.scripts.OnEnter(hit)
assert(tip.source=="Journal  T2" and #tip.items==2 and tip.items[1].chance=="30%" and tip.items[2].chance=="x2-6")
hit.torment=nil;hit.scripts.OnEnter(hit);assert(#tip.items==1 and tip.items[1].name=="Bonus" and tip.rows[2].stripe.hidden)
local events
for _,obj in ipairs(frames) do
 if obj.scripts.OnEvent and not obj.scripts.OnUpdate then events=obj end
end
local oldShift=IsShiftKeyDown
function IsShiftKeyDown()return true end
local function shift() events.scripts.OnEvent(nil,"MODIFIER_STATE_CHANGED","LSHIFT") end
shift();assert(tip.source=="Ebonhold DB" and #tip.items==5)
local j=ProjectEbonhold.JournalData
local boss=j.dungeons[1].bosses[1]
boss.loot={}
for i=1,28 do boss.loot[i]={i,10};j.items[i]={"Drop "..i,2} end
local oldIcon,reads=GetItemIcon,0
function GetItemIcon(id)reads=reads+1;return "icon"..id end
function IsShiftKeyDown()return false end
shift();assert(tip.pages==3 and reads==10 and tip.items[1].texture=="icon1")
hit.scripts.OnMouseWheel(hit,-1);assert(reads==20 and tip.page==2)
shift();assert(tip.page==2 and reads==20)
hit.scripts.OnMouseWheel(hit,1);assert(reads==20)
hit.scripts.OnLeave(hit);shift();assert(tip.hidden and not tip.owner)
GetItemIcon=oldIcon
IsShiftKeyDown=oldShift
ProjectEbonhold.JournalData=nil
ProjectEbonhold.RaidFinder=nil
local total,count,empty=0,0,0
for k in pairs(EchoLedgerBossDrops) do
 local name,instance=k:match("^([^:]+):(.+)$")
 hit.boss=name or k;hit.instance=instance or "test"
 hit.scripts.OnEnter(hit)
 assert(tip==f.dropPreview and tip.page==1)
 count=count+1
 if #tip.items==0 then empty=empty+1;assert(tip.footer.caption:find("No drops")) end
 total=total+#tip.items
 for page=1,tip.pages do
  assert(tip.page==page)
  for i,r in ipairs(tip.rows) do
   local item=tip.items[(page-1)*10+i]
   if item then assert(not r.label.hidden and r.label.caption:find(item.name,1,true))
   else assert(r.label.hidden and r.icon.hidden) end
  end
  hit.scripts.OnMouseWheel(hit,-1)
 end
 assert(tip.page==tip.pages)
 hit.scripts.OnMouseWheel(hit,1);assert(tip.page==math.max(1,tip.pages-1))
 hit.scripts.OnLeave(hit)
end
assert(total==7891 and count==426 and empty==11)
hit.boss="Anub'arak";hit.instance="Unknown"
hit.scripts.OnEnter(hit);assert(#tip.items==0)
hit.boss=original;hit.instance=zone
hit.scripts.OnEnter(hit);click(f.mini);assert(tip.hidden and hit.hidden);click(f.mini)
click(e.cancel);assert(f.hidden)
local v={name="Gnomeregan",bosses={{name="Grubbis "},{name="Viscous Fallout"}},soulShards=8,orbs=3}
function UnitName(u)return u=="target" and "Grubbis" or "Test" end
function UnitClassification()return "elite" end
function UnitCanAttack()return true end
function UnitIsPlayer()return false end
function UnitLevel()return 20 end
local q=EchoLedger_quests
local anchor
function f:SetPoint(...)anchor={...} end
function f.shards.icon:SetTexture(t)self.path=t end
function f.orbs.icon:SetTexture(t)self.path=t end
function f.cache.icon:SetTexture(t)self.path=t end
receive(v);tick();tick();tick()
local journalBackup=ProjectEbonhold.JournalData
ProjectEbonhold.JournalData={dungeons={{name="Gnomeregan",file="Gnomeregan",bosses={
 {name="Grubbis",pin={2,.15,.05}},{name="Viscous Fallout",pin={1,.5,.5}},
 {name="Extra",pin={2,.33,.2}}}}}}
local oldLog={GetNumQuestLogEntries,GetQuestLogTitle,GetNumQuestLeaderBoards,GetQuestLogLeaderBoard}
local complete,scans=false,0
function GetNumQuestLogEntries() scans=scans+1;return 1 end
function GetQuestLogTitle() return "An extra task" end
function GetNumQuestLeaderBoards() return 1 end
function GetQuestLogLeaderBoard() return "Extra slain: 0/1","monster",complete end
local oldLock=InCombatLockdown
function InCombatLockdown()return true end
local link=f.rows[1].hit
link.scripts.OnMouseUp(link,"LeftButton")
local m=EchoLedgerMap
assert(m:IsShown() and m.file=="Gnomeregan" and m.floor==2 and m.zoom==2)
assert(m.points[1].required and m.points[2].quest:find("An extra task"))
local layer=EchoLedger_map.bossLayer
local arrow=layer.arrow
local oldIndoor=IsIndoors
local oldMap,oldFloor,oldPosition,oldFacing,oldCvar=GetMapInfo,GetCurrentMapDungeonLevel,GetPlayerMapPosition,GetPlayerFacing,GetCVar
local oldWidth,oldZoom=Minimap.GetWidth,Minimap.GetZoom
local floor,face,rot,zoom,x=1,0,"0",0,.1
function GetMapInfo()return "Gnomeregan" end
function GetCurrentMapDungeonLevel()return floor end
function GetPlayerMapPosition()return x,.05 end
function GetPlayerFacing()return face end
function Minimap:GetWidth()return 180 end
function Minimap:GetZoom()return zoom end
function GetCVar(k)if k=="rotateMinimap" then return rot end end
function IsIndoors()return true end
local function move()layer.scripts.OnUpdate(layer,.2)end
move()
assert(arrow:IsShown() and arrow.icon.hidden and arrow.range.caption=="Floor 2")
floor=2;move()
assert(arrow.range.caption=="Direct  38 yd" and math.abs(arrow.angle+math.pi/2)<.01)
local icon=layer.icons[1]
assert(icon.focus and icon.x==23 and icon.y==0)
face=math.pi/2;rot="1";move()
assert(icon.x==0 and icon.y==-23 and math.abs(arrow.angle+math.pi)<.01)
zoom=5;move();assert(icon.y==-80)
x=.15;move();assert(arrow.icon.hidden and arrow.range.caption=="At marker")
arrow.scripts.OnMouseUp(arrow,"RightButton");move();assert(arrow.hidden)
icon.scripts.OnMouseUp(icon,"LeftButton");move();assert(arrow:IsShown())
-- A death should beat a late instance packet and survive a stale one.
do
 local originalGUID,originalDead=UnitGUID,UnitIsDeadOrGhost
 function UnitGUID(unit) if unit=="target" then return "boss-guid" end return originalGUID(unit) end
 local corpse=false
 function UnitIsDeadOrGhost(unit) if unit=="target" then return corpse end return originalDead(unit) end
 send("UNIT_DIED",nil,nil,0,"trash","Trogg",0)
 assert(arrow:IsShown())
 send("UNIT_DIED",nil,nil,0,"boss-guid","Grubbis",0)
 assert(arrow.hidden,"combat death must clear the arrow immediately")
 receive(v);move();m.scripts.OnUpdate(m,.2)
 assert(f.rows[1].strike:IsShown() and icon.hidden)
 for _,pin in ipairs(m.pins) do
  assert(pin.hidden or not pin.sourcePoint or not pin.sourcePoint[4])
 end
 assert(arrow:IsShown() and arrow.target.name=="Viscous Fallout" and not v.bosses[1].dead)
 link.scripts.OnMouseUp(link,"LeftButton");move()
 assert(arrow.target.name=="Viscous Fallout","stale tracker click reselected corpse")
 send("UNIT_DIED",nil,nil,0,"boss-two","Viscous Fallout",0)
 move();assert(arrow.hidden,"no living bosses remain")
 events.scripts.OnEvent(nil,"PLAYER_ENTERING_WORLD");receive(v)
 link.scripts.OnMouseUp(link,"LeftButton");move();assert(arrow:IsShown())
 corpse=true;move()
 assert(arrow.hidden or arrow.target.name~="Grubbis","target corpse still selected")
 move();assert(arrow.target.name=="Viscous Fallout")
 corpse=false
 events.scripts.OnEvent(nil,"PLAYER_ENTERING_WORLD");receive(v)
 local cfg=EchoLedgerArchive().meter.hud.map
 cfg.autoBoss=false
 link.scripts.OnMouseUp(link,"LeftButton");move()
 events.scripts.OnEvent(nil,"PLAYER_TARGET_CHANGED")
 send("UNIT_DIED",nil,nil,0,"boss-guid",nil,0);move()
 assert(arrow.hidden and not arrow.target and f.rows[1].state.caption:find("Down"))
 cfg.autoBoss=true
 events.scripts.OnEvent(nil,"PLAYER_ENTERING_WORLD");receive(v)
 m.search:SetText("Grubbis");m.search.scripts.OnTextChanged(m.search)
 click(m.directory.rows[1])
 assert(EchoLedgerWaypoint:IsShown())
 send("UNIT_DIED",nil,nil,0,"boss-guid","Grubbis",0)
 assert(not EchoLedgerWaypoint:IsShown())
 move();assert(arrow.target.name=="Viscous Fallout")
 UnitGUID,UnitIsDeadOrGhost=originalGUID,originalDead
 events.scripts.OnEvent(nil,"PLAYER_ENTERING_WORLD");receive(v)
 link.scripts.OnMouseUp(link,"LeftButton");move();assert(arrow:IsShown())
end
-- A kill advances to a live objective without another click.
v.bosses[1].dead=true;receive(v);move()
assert(arrow.target.name=="Viscous Fallout" and arrow.range.caption=="Floor 1")
v.bosses[1].dead=false
local fake=ProjectEbonhold.JournalData
local function boss(name,level,u,w)return {name=name,pin={level,u/501,w/334}} end
local dm={file="TheDeadmines",name="Deadmines",bosses={
    boss("First",1,189,204),boss("Last",2,304,153),boss("Near",1,247,291)}}
ProjectEbonhold.JournalData={dungeons={dm}}
local y
function GetMapInfo()return dm.file end
function GetPlayerMapPosition()return x,y end
function travel(l,u,w)
 floor=l;x=u/501;y=w/334;now=now+.2;move()
end
receive(dm);travel(1,189,204)
local function follow(i)
 local b=f.rows[i].hit
 b.scripts.OnMouseUp(b,"LeftButton");move()
end
follow(1);dm.bosses[1].dead=true;receive(dm);move()
assert(arrow.target.name=="Near" and arrow.range.caption:find("Turn"))
m.scripts.OnUpdate(m,.2)
local function lines(obj)
 local r=obj.routeLine
 assert(r and r.used>0 and r.used<=r.limit)
 return r.used
end
lines(m);lines(layer)
local count=#layer.routeLine
for i=1,20 do move() end
assert(count==#layer.routeLine)
zoom=0;rot="1";face=1.2;move();lines(layer)
click(m.plus);lines(m)

follow(2)
assert(arrow.range.caption:find("Turn"))
m.scripts.OnUpdate(m,.2)
assert(m.floor==2 and layer.floor==1)
lines(m);lines(layer)
travel(1,302,191);now=now+3;move()
assert(arrow.range.caption=="Go to floor 2",arrow.range.caption)
travel(2,62,253)
assert(arrow.range.caption:find("Turn"),arrow.range.caption)
dm.bosses[2].dead=true;dm.bosses[3].dead=true;receive(dm);move()
assert(arrow.hidden and layer.routeLine.used==0 and m.routeLine.used==0)
-- Trace an L on an uncharted part of the floor, then walk it backwards.
dm.bosses={boss("Corner",2,400,240)}
receive(dm)
for u=400,440,5 do travel(2,u,240) end
for w=235,200,-5 do travel(2,440,w) end
face=0;follow(1)
assert(arrow.range.caption:find("Turn") and math.abs(math.abs(arrow.angle)-math.pi)<.01)
travel(1,400,210);travel(1,405,210);follow(1)
assert(arrow.range.caption=="Go to floor 2" or arrow.range.caption:find("Turn"))
arrow.scripts.OnMouseUp(arrow,"RightButton")
assert(layer.routeLine.used==0 and m.routeLine.used==0)
-- A displaced raid pin uses the same estimated room on both views.
local raidZone={name="Black Temple",file="BlackTemple",raid=true,bosses={
 {name="Supremus",enc=602,pin={2,.15,.50}},{name="Shade of Akama",enc=603,pin={1,.70,.18}}}}
ProjectEbonhold.JournalData={raids={raidZone}}
local oldTerrain= DungeonUsesTerrainMap
local oldJournal,oldLockout=ProjectEbonhold.Journal,ProjectEbonhold.RaidLockout
function DungeonUsesTerrainMap()return 0 end
local portraits=0
raidZone.bosses[2].icon="test"
ProjectEbonhold.Journal={SetBossIcon=function(tex,b) portraits=portraits+1;tex:SetTexture(b.icon) end}
ProjectEbonhold.RaidLockout={IsLooted=function(id)return id==603 end}

function GetMapInfo()return "BlackTemple" end
function GetPlayerMapPosition()return 78/300,35/200 end
floor=2;now=now+3;receive(raidZone);follow(1);m.scripts.OnUpdate(m,.2)
assert(m.floor==2 and #m.points==2 and layer.arrow.target.name=="Supremus")
assert(m.points[2].lockout and not m.points[2][4] and m.points[2].tip:find("already claimed"))
click(m.reset)
assert(portraits>0)
local cross=false
for _,pin in ipairs(m.pins) do if pin.cross and pin.cross:IsShown() then cross=true end end
assert(cross)
-- Server lockouts can change without another tracker packet or map redraw.
ProjectEbonhold.RaidLockout.IsLooted=function()return false end
now=now+3;move();m.scripts.OnUpdate(m,.2)
assert(not layer.points[2].lockout and not m.points[2].lockout and not m.points[2][4])
ProjectEbonhold.RaidLockout.IsLooted=function()return true end
now=now+3;move();m.scripts.OnUpdate(m,.2)
assert(layer.points[1].lockout and m.points[1].lockout and not m.points[1][4])
function DungeonUsesTerrainMap()return 1 end
floor=3;move();assert(layer.floor==2)
floor=2;DungeonUsesTerrainMap=oldTerrain
ProjectEbonhold.Journal,ProjectEbonhold.RaidLockout=oldJournal,oldLockout
lines(m);lines(layer)
raidZone.bosses[1].dead=true;receive(raidZone);move()
assert(layer.arrow.target.name=="Shade of Akama" and layer.arrow.target.level==2)
follow(1)
assert(layer.arrow.target.name=="Shade of Akama" and arrow:IsShown())
assert(raidZone.bosses[2].pin[1]==1 and m.points[1][4])
lines(layer)
receive({hidden=true})
assert(arrow.hidden)
click(m.bosses);click(m.book.raids)
for _,row in ipairs(m.book.rows) do assert(row.entry[7]) end
click(m.bosses);click(m.bosses)
m.book.rows[1].scripts.OnMouseUp(m.book.rows[1]);move()
assert(arrow:IsShown() and arrow.target.name=="Supremus")
arrow.scripts.OnMouseUp(arrow,"RightButton")
ProjectEbonhold.JournalData=fake;receive(v);link.scripts.OnMouseUp(link,"LeftButton")
GetMapInfo,GetCurrentMapDungeonLevel,GetPlayerMapPosition,GetPlayerFacing,GetCVar=oldMap,oldFloor,oldPosition,oldFacing,oldCvar
IsIndoors=oldIndoor
Minimap.GetWidth,Minimap.GetZoom=oldWidth,oldZoom

local before=scans
for i=1,10 do m.scripts.OnUpdate(m,.16) end
assert(scans==before)
complete=true;m.scripts.OnEvent(m,"QUEST_LOG_UPDATE");m.scripts.OnUpdate(m,.2)
assert(not m.points[2].quest)
v.bosses[1].dead=true;receive(v)
assert(m.points[1][4] and not m.points[1].required and arrow.hidden)
v.bosses[1].dead=false;receive(v)
assert(f.rows[1].strike.hidden)
m:Hide()
InCombatLockdown=oldLock
GetNumQuestLogEntries,GetQuestLogTitle,GetNumQuestLeaderBoards,GetQuestLogLeaderBoard=unpack(oldLog,1,4)
ProjectEbonhold.JournalData=journalBackup

assert(f.shards.icon.path:find("soulcage_frost") and f.orbs.icon.path:find("inv_112_arcane_orb"))
for _,b in ipairs({f.shards,f.orbs}) do
 b.scripts.OnEnter(b)
 assert(f.rewardTip:IsShown() and f.rewardTip.title.caption:find(b==f.shards and "Soul Shards" or "Orbs of Lost Memories"))
 b.scripts.OnLeave(b);assert(f.rewardTip.hidden)
end
assert(q.hidden and f.linked and anchor[2]==q and anchor[1]=="TOPRIGHT" and f.w==q.cfg.width)
assert(EchoLedger_target.badge.caption:find("Boss"),EchoLedger_target.badge.caption)
assert(f:IsShown() and f.previewBadge.hidden and tracker.parent.hidden and other.parent==UIParent)
assert(f.count.caption:find("0/2") and f.shards.label.caption:find("8") and f.orbs.label.caption:find("3"))
v.bosses[1].dead=true;receive(v)
assert(f.count.caption:find("1/2") and f.rows[1].state.caption:find("Down") and f.progress.w==f.w/2)
click(f.mini);assert(f.h==55 and not f.orbs.hidden and f.rows[1].name.hidden)
local loaded,link=false,nil
local prev=GetItemInfo
function GetItemInfo(id)
 if id==123 then
  if loaded then return "Hero cache",nil,nil,nil,nil,nil,nil,nil,nil,"realChest" end
 elseif prev then return prev(id) end
end
v.cacheItem=123;v.cacheItemLevel=45;receive(v)
loaded=true;tick()
assert(f.cache.icon.path=="realChest")
local old=GameTooltip
GameTooltip={IsOwned=function()return false end,SetOwner=function()end,Show=function()end,SetHyperlink=function(_,s) link=s end}
f.cache.scripts.OnEnter(f.cache);assert(link=="item:123")
GameTooltip=old;GetItemInfo=prev
assert(f.h==80 and not f.cache.hidden and f.cache.label.caption:find("i45"))
local exits=0
function IsInLFGDungeon()return true end
function LFGTeleport(out)assert(out);exits=exits+1 end
function LeaveParty()error("must keep the group")end
tick()
assert(f.leaveDungeon:IsShown() and f.h==106 and f.cache:IsShown())
click(f.leaveDungeon);assert(exits==1)
local combat=InCombatLockdown
function InCombatLockdown()return true end
click(f.leaveDungeon);assert(exits==1)
InCombatLockdown=combat
function MiniMapLFGFrame_TeleportOut()exits=exits+1 end
cmd("dungeons")
local browser=EchoLedgerDungeons
assert(browser.leaveDungeon:IsShown() and browser.solo.hidden and browser.partyMode.hidden)
click(browser.leaveDungeon);assert(exits==2)
function IsInLFGDungeon()return false end
click(browser.leaveDungeon);assert(exits==2)
browser.scripts.OnUpdate(browser,1);tick()
assert(browser.leaveDungeon.hidden and browser.solo:IsShown() and browser.partyMode:IsShown())
assert(f.leaveDungeon.hidden and f.h==80)
cmd("dungeons")
click(f.mini)
v.alreadyPaid=true;v.bosses[1].looted=true;receive(v)
assert(f.orbs.hidden and f.shards.hidden and f.loot.caption:find("claimed") and f.rows[1].state.caption:find("Looted"))
cmd("restore");assert(tracker.parent==UIParent and f.hidden and eye.parent==UIParent and eye.point[4]==2)
cmd("clean");tick();assert(tracker.parent.hidden)
hit.scripts.OnEnter(hit);assert(tip:IsShown())
receive({hidden=true});assert(tip.hidden and f.hidden and tracker.parent==UIParent and not q.hidden and not q.runSlot)
for rank,label in pairs({elite="Elite",rare="Rare",rareelite="Rare elite",worldboss="Boss"}) do
 function UnitClassification()return rank end
 tick();assert(EchoLedger_target.badge.caption:find(label),EchoLedger_target.badge.caption)
end
function UnitLevel()return -1 end
function UnitClassification()return "normal" end
tick();assert(not EchoLedger_target.badge.caption:find("Boss"))
assert(requests==1)
local function zoning()events.scripts.OnEvent(nil,"PLAYER_ENTERING_WORLD");tick() end
local action=EbonAPI.Actions.RequestInstanceTracker
EbonAPI.Actions.RequestInstanceTracker=nil
zoning();assert(requests==1)
EbonAPI.Actions.RequestInstanceTracker=action
tick();assert(requests==2)
for i=1,22 do tick() end
assert(requests==4)
receive(v);tick();assert(f:IsShown() and tracker.parent.hidden)
function IsInInstance()return false,"none" end
zoning();receive(v);tick()
assert(f.hidden and tracker.parent==UIParent and not q.hidden and requests==4)
function IsInInstance()return true,"party" end
zoning();receive({hidden=true})
for i=1,10 do tick() end
assert(requests==5 and f.hidden)
""")
print("Dungeon progress, rank labels, native finder and restoration passed")
