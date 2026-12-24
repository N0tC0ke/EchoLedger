from test_modules import vm

vm.execute("""
local function click(b,mouse)b.scripts.OnClick(b,mouse or "LeftButton")end
local key,native,ash
function GetBindingKey(k)if k=="TOGGLETALENTS" then return "N" end end
function GetBindingAction(k)if k=="N" then return "TOGGLETALENTS" end end
function SetOverrideBindingClick(f,_,k,b)if k=="N" then key=b end end
function ClearOverrideBindings(f)if f==EchoLedgerTalentKey then key=nil end end
function InCombatLockdown()return false end
function GetNumTalentTabs()return 3 end
function GetTalentTabInfo(i)return ({"Elemental","Enhancement","Restoration"})[i],"icon",i==2 and 5 or 0 end
function GetNumTalents()return 2 end
local rank=5
function GetTalentInfo(i,j)return "Talent "..i.." "..j,"icon",j,2,j==1 and rank or 0,5 end
function GetTalentPrereqs(i,j)if j==2 then return 1,2 end end
function GetUnspentTalentPoints()return 3 end
function LearnTalent()error("Spent talent points") end
function UnitClass()return "Shaman","SHAMAN" end
function GetSpellInfo(id)return "Spell "..id,nil,"icon" end
function SetCollectionsJournalShown(open,tab)ash=open and tab end
ProjectEbonhold.TalentFrame={Toggle=function()native=true end}
ProjectEbonhold.ClassTree={owned={[3]=true},loaded=true}
local load={nodes={[1]=1}}
EbonAPI.State.GetLoadout=function()return load end
EbonAPI.State.GetAsh=function()return {spendable=321} end
TalentDatabase={[0]={classHubs={[7]={token="SHAMAN",x=3000,y=-1000,name="Shaman"}},
 nodes={{id=1,x=-30,y=60,spells={12,13},soulPointsCosts={10,20}},
 {id=2,x=30,y=0,spells={14},infinite=true,title="Test Endless"},
 {id=3,x=3000,y=-1000,classId=7,spells={15}}},links={{1,2}}}}
local cmd=SlashCmdList.ECHOLEDGERPANEL
EchoLedgerFights.meter.customWindows=true
cmd("clean")
assert(key=="EchoLedgerTalentKey")
EchoLedgerCharacterSheet=CreateFrame("Frame",nil,UIParent);EchoLedgerCharacterSheet:Show()
EchoLedgerSpellbook=CreateFrame("Frame",nil,UIParent);EchoLedgerSpellbook:Show()
click(EchoLedgerTalentKey)
assert(EchoLedgerCharacterSheet.hidden and EchoLedgerSpellbook.hidden)
local t=EchoLedgerTalentTree
assert(t:IsShown() and t.tab==2 and t.used==2 and #t.lines>0 and t.points==3)
assert(t.title.caption:find("ENHANCEMENT") and t.tabsUI[2].spent.caption:find("5"))
assert(t.tabsUI[2].emblem and t.tabsUI[1].line.hidden and t.tabsUI[2].line:IsShown())
assert(t.buttons[1].check:IsShown() and t.buttons[2].check.hidden and #t.buttons[1].pips==5)
assert(t.buttons[1].rank.caption:find("5/5") and t.tabs[2].maxed==1)
assert(t.tabs[2].open==2 and t.buttons[2].node.unlocked and t.rail.label.caption:find("All tiers open"))
assert(t.buttons[1].w>t.buttons[1].h and not t.buttons[1].name.hidden)
local writes,draw=0,t.buttons[2].icon.SetTexture
t.buttons[2].icon.SetTexture=function(...)writes=writes+1;return draw(...)end
click(t.buttons[1]);assert(t.selected.rank==5)
assert(writes==0)
rank=4;t.scripts.OnEvent(t,"PLAYER_TALENT_UPDATE");t.scripts.OnUpdate(t,.1)
assert(t.selected.rank==4)
assert(t.buttons[1].check.hidden and t.buttons[1].rank.caption:find("4/5") and t.tabs[2].maxed==0)
assert(t.detail.lines[4].caption:find("1 more to max"))
assert(t.tabs[2].open==1 and t.tabs[2].nextGap==1 and t.buttons[2].node.needs)
assert(not t.buttons[2].node.unlocked and t.rail.label.caption:find("1 to tier 2"))
click(t.buttons[2]);assert(t.detail.lines[3].caption:find("1 more above"))
click(t.view);assert(t.rail.hidden);click(t.view);assert(t.rail:IsShown())
click(t.tabsUI[3]);assert(t.buttons[1].node.tab==3)
click(t.settings)
local ts=EchoLedgerTalentSettings
assert(ts:IsShown() and EchoLedgerOptions.hidden)
click(ts.rows.width);assert(t:GetWidth()==720)
click(ts.rows.cards);assert(t.buttons[1].w==t.buttons[1].h)
click(ts.rows.cards);assert(t.buttons[1].w>t.buttons[1].h)
click(ts.rows.links);assert(t.lines[1].hidden)
click(t.buttons[1],"RightButton");assert(not native)
click(t.switch)
local p=EchoLedgerPassiveTree
assert(t.hidden and p:IsShown() and p.used==2 and p.points==321)
click(p.settings)
local ps=EchoLedgerPassiveSettings
assert(ps:IsShown() and not ts:IsShown())
click(ps.rows.height);assert(p:GetHeight()==636 and t:GetHeight()==626)
click(ps.rows.ranks);assert(p.buttons[1].rank.hidden and not t.buttons[1].rank.hidden)
click(p.settings);click(p.visible[1]);assert(p.selected.rank==1 and p.detail.lines[3].caption:find("20"))
local indexed=p.all
load.nodes[1]=2;p.scripts.OnUpdate(p,.7)
assert(p.selected.rank==2 and p.all==indexed)
click(p.tabsUI[2]);assert(p.visible[3] and p.visible[3].node.rank==1)
p.search:SetText("Endless");p.search.scripts.OnTextChanged(p.search)
assert(p.list and p.used==1 and p.buttons[1].node.id==2)
click(p.buttons[1]);click(p.detail.locate);assert(p.visible[2] and not p.list)
click(p.visible[2],"RightButton");assert(not ash and not load.nodes[2])
function UnitCastingInfo()end
function UnitChannelInfo()end
function UnitAffectingCombat()return false end
local sent,price,draft=0,30,0
local b={id=2,state="ready"}
function b:GetScript()return function(_,button)draft=button=="LeftButton" and 1 or 0 end end
local br={
 NodeButton=function(id)if id==2 then return b end end,ValidatedRanks=function()return load.nodes end,
 Rank=function(id)return id==2 and draft or load.nodes[id] or 0 end,
 Currency=function()return "ash" end,Pool=function()return 321 end,Cost=function()return price end}
ProjectEbonhold.SkillTree={RefreshTree=function()end,RebuildBridge=br}
function IsControlKeyDown()return false end
function IsShiftKeyDown()return false end
function IsAltKeyDown()return false end
function ValidateAndSendLoadout()sent=sent+1;return true end
skillTreeFrame={IsVisible=function()return false end,GetScript=function()return function()skillTreeBottomBar={} end end}
click(p.detail.game);assert(skillTreeBottomBar and not p.quote)
p.scripts.OnUpdate(p,.7);assert(p.quote.price==30 and draft==0)
click(p.dialog.cancel);assert(not p.quote and draft==0)
click(p.detail.game);price=40;click(p.dialog.accept);assert(sent==0 and draft==0)
click(p.detail.game);b.state="locked";click(p.dialog.accept);assert(sent==0 and draft==0)
b.state="ready";draft=1;click(p.detail.game);assert(not p.quote)
draft=0
local submit=ValidateAndSendLoadout
function ValidateAndSendLoadout()return false end
click(p.detail.game);click(p.dialog.accept);assert(draft==0)
ValidateAndSendLoadout=submit
click(p.detail.game);click(p.dialog.accept);click(p.dialog.accept)
assert(sent==1 and draft==1 and not ash and p:IsShown())
load.nodes[2]=1;p.scripts.OnUpdate(p,.7);assert(p.selected.rank==1)
local ct=ProjectEbonhold.ClassTree
ct.owned={};ct.pending={}
ct.Has=function(id)return ct.owned[id] or ct.pending[id] end
ct.HasPending=function()return next(ct.pending)~=nil end
local cb={id=3,classId=7,state="ready"}
function cb:GetScript()return function()ct.pending[3]=true end end
br.NodeButton=function(id)if id==3 then return cb end end
p.waitUntil=nil;p.scripts.OnUpdate(p,.7);click(p.tabsUI[2]);click(p.visible[3])
click(p.detail.game);assert(p.quote and not ct.pending[3])
click(p.dialog.accept);assert(sent==2 and ct.pending[3] and not ash)
click(p.original);assert(ash==2 and p.hidden)
local pending,learned=0,0
function GetGroupPreviewTalentPointsSpent()return pending end
function ResetGroupPreviewTalentPoints()pending=0 end
function AddPreviewTalentPoints(_,_,delta)pending=pending+delta end
function LearnPreviewTalents()learned=learned+pending;pending=0 end
local original=GetTalentInfo
function GetTalentInfo(i,j)
 local name,icon,tier,col,r,cap=original(i,j)
 return name,icon,tier,col,r,cap,nil,nil,r+pending
end
cmd("talents")
function IsShiftKeyDown()return true end
click(t.buttons[1]);assert(learned==0 and not t.quote)
function IsShiftKeyDown()return false end
click(t.detail.game);assert(t.quote and pending==0)
function InCombatLockdown()return true end
click(t.dialog.accept);assert(learned==0)
function InCombatLockdown()return false end
pending=1;click(t.detail.game);assert(not t.quote and pending==1)
pending=0;t.scripts.OnUpdate(t,.1)
click(t.buttons[1]);assert(learned==1 and not t.quote and t.dialog.hidden)
click(t.buttons[1]);assert(learned==1)
rank=5;t.scripts.OnEvent(t,"PLAYER_TALENT_UPDATE");t.scripts.OnUpdate(t,.1)
assert(not t.waitUntil and t.selected.rank==5)
click(t.buttons[1])
assert(learned==1 and not native and t:IsShown())
cmd("talents")
ProjectEbonhold.SkillTree=nil
cmd("talents");click(t.original);assert(native)
cmd("passives");cmd("restore");assert(not key and p.hidden)
function GetNumTalents()return 12 end
function GetTalentPrereqs(tab,i)if i==9 then return 8,2 end end
function GetTalentInfo(tab,i)
 local y=math.min(i,11)
 local r=tab==1 and (i<=7 and 5 or i==8 and 2 or 0) or 0
 return "Talent "..i,"icon",y,i==12 and 4 or 2,r,5
end
t.scripts.OnEvent(t,"PLAYER_TALENT_UPDATE");cmd("talents");click(t.tabsUI[1])
assert(t.tabs[1].open==8 and t.tabs[1].nextGap==3)
assert(t.rail.label.caption:find("37 spent") and t.rail.label.caption:find("3 to tier 9"))
assert(t.buttons[8].node.unlocked and not t.buttons[9].node.unlocked)
local config=EchoLedgerFights.meter.hud.talents
config.height=420;config.width=560;click(t.tabsUI[1])
for _,b in pairs(t.visible) do
 assert(b.y-b.h/2>=27 and b.y+b.h/2<=260 and b.x-b.w/2>=28 and b.x+b.w/2<=342)
end
t.waitUntil=nil;t.dirty=nil
local change
function GetTalentLink()return "talent:444:3" end
ProjectEbonhold.CS={REQUEST_APPLY_TALENT_PLAN=123}
ProjectEbonhold.sendToServer=function(op,data)assert(op==123);change=data end
click(t.buttons[1],"RightButton");assert(not change)
click(t.buttons[8],"RightButton");assert(change=="444:1",tostring(change))
click(t.tabsUI[2]);assert(t.tabs[2].open==1 and t.tabs[2].nextGap==5)
""")
