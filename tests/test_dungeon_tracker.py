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
