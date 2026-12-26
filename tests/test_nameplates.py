from test_modules import vm

vm.execute("""
local events,driver
for _,f in ipairs(frames) do
 if f.scripts.OnEvent and f.scripts.OnUpdate then driver=f
 elseif f.scripts.OnEvent then events=f end
end
local function step()
 now=now+.2
 driver.scripts.OnUpdate(driver,.2)
end
local function click(b)b.scripts.OnClick(b) end
local cmd=SlashCmdList.ECHOLEDGERPANEL
local e=EchoLedgerOptions
local function press(i)
 local row=e.rows[i];click(row.value)
 if e.picker:IsShown() then
  local index=row.option.index%#row.option.choices+1
  e.picker:scroll(index-1-e.picker.offset);click(e.picker.options[index])
 end
end
cmd("clean");cmd("plates")
local box=e.plateDemo
assert(box and not box.hidden and box.caption.caption:find("PREVIEW"))
local sample=box.sample
local w=sample.w
local function setting(label)
 for _,row in ipairs(e.items) do if row.label==label then return row end end
 error(label)
end
setting("Overlevel icon").fn()
for _,kind in ipairs({"boss","add","trash","rare","rareelite","elite","minor","danger"}) do
 setting("Sample icon").fn(1)
 assert(sample.rankKind==kind,kind)
end
setting("Sample icon").fn(1)
setting("Overlevel icon").fn()
setting("Rank icons").fn()
assert(not sample.rankKind and sample.rankArt.hidden and sample.rankPad==0)
assert(sample.healthTint==3)
setting("Elite bar color").fn(1)
assert(sample.healthTint==4)
setting("Rank health colors").fn()
assert(not sample.healthTint)
setting("Rank health colors").fn()
setting("Elite bar color").fn(-1)
setting("Rank icons").fn()
setting("Replace rank text").fn()
assert(sample.rankKind=="elite" and not sample.level.caption:find("Elite"))
setting("Replace rank text").fn()
assert(EchoLedgerNextEnemy.macrotext:find("/targetenemy",1,true))
for pass=1,2 do
 for i=2,11 do
  click(box.next);assert(sample.config.style==(i-1)%10+1)
  if i==4 then assert(sample.used>=9 and sample.config.segments==4) end
 end
 if pass==1 then savedCount=#sample.parts else assert(#sample.parts==savedCount) end
end
click(box.prev);assert(sample.config.style==10)
click(e.undo);assert(sample.config.style==1)
click(box.health);click(box.health);assert(sample.goal==.15)
click(box.health)
local aura=box.auras
assert(aura.benefits[1].ey==aura.slots[1].ey and aura.slots[1].time.caption=="")
local config=aura.cfg
config.targetEffects=3
box.health.scripts.OnClick(box.health)
assert(aura.slots[1].hidden and not aura.benefits[1].hidden)
config.targetEffects=1
click(box.health);click(box.health)
press(4);assert(sample.w==w+4)
click(e.undo);assert(sample.w==w)
for i=1,4 do
 assert(sample.config==nil or sample.config.enabled)
 box.scripts.OnUpdate(box,.1)
 if sample.scripts.OnUpdate then sample.scripts.OnUpdate(sample,.04) end
 press(1)
end
press(11);press(21);press(31)
press(36);assert(box.caption.caption:find("Nearby") and sample.edge.hidden)
press(35);assert(sample.full)
press(35);assert(not sample.full and sample.value.hidden)
click(e.cancel)
do
 local invites={}
 function GetNumFriends()return 3 end
 function GetFriendInfo(i)return ({"Away","Zee","Ana"})[i],20,"Mage","City",i>1 end
 function InviteUnit(n) invites[#invites+1]=n end
 cmd("group")
 local g=EchoLedger_group
 click(g.friendTab)
 assert(g.roster[1].friend.name=="Ana" and g.roster[3].label.caption:find("Offline"))
 click(g.roster[1]);click(g.roster[1]);click(g.roster[3])
 assert(#invites==1 and invites[1]=="Ana")
 click(g.friendTab);cmd("group")
end
local plates={}
local function art()
 local a={alpha=.8}
 function a:SetAlpha(v) self.alpha=v end
 function a:GetAlpha()return self.alpha end
 return a
end
for i=1,5 do
 local u="nameplate"..i
 local p={namePlateUnitToken=u,child=art(),region=art()}
 function p:IsVisible()return true end
 function p:GetChildren()return self.child end
 function p:GetRegions()return self.region end
 plates[u]=p
end
function C_NamePlate.GetNamePlateForUnit(u)return plates[u] end
function C_NamePlate.GetNamePlates()return {plates.nameplate1,plates.nameplate2,plates.nameplate3,plates.nameplate4,plates.nameplate5} end
function UnitIsPlayer(u)return u=="nameplate5" or u=="player" end
function UnitReaction(_,u)return u=="nameplate3" and 4 or 2 end
function UnitCanAttack(_,u)return u~="nameplate2" end
function UnitClassification(u)return u=="nameplate4" and "worldboss" or "normal" end
function UnitThreatSituation(_,u)if u=="nameplate1" then return 3 end end
local health=888
function UnitHealth(u)return u=="nameplate2" and health or 555 end
function UnitHealthMax()return 888 end
function UnitName(u)return u end
local oldExists=UnitExists
function UnitExists(u)return plates[u]~=nil or oldExists(u) end
C_QuestLog={GetUnitQuestInfo=function(u)if u=="nameplate1" then return "objective",2 end end}
local shield=false
function UnitCastingInfo(u)
 if u=="nameplate1" then return "Flame",nil,nil,nil,now*1000,(now+2)*1000,nil,1,shield end
end
for u in pairs(plates) do events.scripts.OnEvent(nil,"NAME_PLATE_UNIT_ADDED",u) end
step()
local function find(u)
 for _,f in ipairs(frames) do if f.plate==plates[u] and f.mask then return f end end
end
local a,b,c,d=find("nameplate1"),find("nameplate2"),find("nameplate3"),find("nameplate4")
assert(a and b and c and d and not find("nameplate5"))
assert(a.plate.child.alpha==0 and a.plate.region.alpha==0 and plates.nameplate5.child.alpha==.8)
assert(a.cast.spell.caption:find("KICK") and not a.warning.hidden and not a.flag.hidden)
assert(b.track.hidden and c.h==8 and d.w==224)
assert(not a.full and d.full and not b.scripts.OnUpdate)
assert(d.level.caption:find("Boss"))
assert(d.rankKind=="boss" and d.rankArt:IsShown())
assert(a.rankKind=="trash" and not b.rankKind)
local realFight=EchoLedgerCurrentFight
local stage={boss="boss-guid",seen={[a.guid]=1},active={}}
local fake={start=now,report=stage,roles={0,0,0,0,0,0,0,0,0,0,0,0},damage=0,skills={},echoes={},support={},procs={}}
function EchoLedgerCurrentFight() return fake end
now=now+3;step();assert(a.rankKind=="add" and a.healthTint==8 and d.healthTint==15)
stage.active.defeated=true
now=now+3;step();assert(a.rankKind=="trash" and a.healthTint==7)
EchoLedgerCurrentFight=realFight
local classify=UnitClassification
for rank,label in pairs({elite="Elite",rare="Rare",rareelite="Rare+"}) do
 function UnitClassification(u)if u=="nameplate1" then return rank else return classify(u) end end
 now=now+3;step()
 assert(a.level.caption:find(label,1,true),a.level.caption)
 assert(a.rankKind==rank and a.rankArt:IsShown())
end
UnitClassification=classify
local oldTarget=UnitIsUnit
function UnitIsUnit(u,t)return u=="nameplate1" and t=="target" or oldTarget(u,t) end
step();assert(a.full and not a.edge.hidden and a.warning.caption:find("AGGRO"))
UnitIsUnit=oldTarget
step();assert(not a.full and a.warning.caption:find("!"))
shield=true;health=444;step()
b.scripts.OnUpdate(b,.03)
assert(not b.track.hidden and b.ratio<1 and b.ratio>.5 and not b.lag.hidden)
assert(a.cast.spell.caption:find("LOCK"))
shield=123;step();assert(a.cast.spell.caption=="Flame")
cmd("plates");press(2);assert(plates.nameplate1.child.alpha==.8 and a.hidden)
click(e.cancel);step();assert(plates.nameplate1.child.alpha==0)
cmd("plates");press(4);click(e.apply)
assert(find("nameplate1").w==w+4)
do
 local old=UnitGUID
 local target="nameplate4"
 function UnitGUID(u) if u=="target" then return target end return u end
 local set=EchoLedgerFights.meter.hud.nameplates
 set.priority=2;set.engaged=false
 step();EchoLedgerTargetDied(target);target=nil;step()
 local a,c=find("nameplate1"),find("nameplate3")
 assert(a.nextTag and not a.nextTag.hidden and not c.nextTag)
 target="nameplate3";step();assert(a.nextTag.hidden)
 set.priority=1;UnitGUID=old
end
events.scripts.OnEvent(nil,"NAME_PLATE_UNIT_REMOVED","nameplate1")
assert(plates.nameplate1.region.alpha==.8 and not find("nameplate1"))
local recycled=plates.nameplate1
plates.nameplate1=nil;plates.nameplate6=recycled;recycled.namePlateUnitToken="nameplate6"
events.scripts.OnEvent(nil,"NAME_PLATE_UNIT_ADDED","nameplate6")
step()
assert(find("nameplate6") and recycled.region.alpha==0 and find("nameplate6").cast.hidden)
function UnitHealthMax(u)if u=="nameplate6" then return 0 end return 888 end
step();assert(recycled.child.alpha==.8 and find("nameplate2") and not find("nameplate6"))
cmd("restore");assert(plates.nameplate2.child.alpha==.8 and recycled.child.alpha==.8 and not find("nameplate6"))
""")
print("Nameplate previews, reactions, casts, threat, quest tags, health animation, native fallback and restoration passed.")
