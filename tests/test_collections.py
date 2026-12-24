"""Collections host, run inventory, settings, tab routing and restoration."""
from test_modules import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
EchoLedgerFights.meter.customWindows=true
local create=CreateFrame
function CreateFrame(kind,name,parent,...)
 local f=create(kind,name,parent,...)
 function f:GetParent()return parent end
 function f:HookScript(k,fn) self.scripts[k]=fn end
 function f:GetAlpha()return self.alpha or 1 end
 function f:SetAlpha(a)self.alpha=a end
 function f:IsMouseEnabled()return self.mouse~=false end
 function f:EnableMouse(v)self.mouse=v end
 function f:GetRegions()end
 return f
end
local root=CreateFrame("Frame","CollectionsJournal",UIParent)
root:SetSize(960,586);root:Hide()
root.portrait=CreateFrame("Frame",nil,root)
root.PortraitFrame=CreateFrame("Frame",nil,root)
for i=1,7 do CreateFrame("Button","CollectionsJournalTab"..i,root) end
local opened
for _,section in ipairs({"Dungeons","Raids"}) do
 local b=CreateFrame("Button","EbonholdJournalFrame"..section.."Tab",root)
 function b:Click()opened=section end
end
ProjectEbonhold.PrestigeService={
 GetRank=function()return 2 end,GetGateProgress=function()return 350 end,
 GetGateThreshold=function()return 1000 end,GetPendingEssence=function()return 7,3 end}
function SetCollectionsJournalShown(_,i)
 assert(i~=3)
 root.selectedTab=i;root:Show();root.scripts.OnShow()
end
function CollectionsJournal_SetTab(_,i)
 assert(i~=3)
 root.selectedTab=i
 if i==4 or i==5 then root:SetSize(703,606) else root:SetSize(960,586) end
end
function HideUIPanel(f)f:Hide();f.scripts.OnHide()end
function GetSpellInfo(i)return "Spark "..i,nil,"icon"..i end
ProjectEbonhold.PerkDatabase={}
for i=1,240 do
 ProjectEbonhold.PerkDatabase[i]={quality=i%5,maxStack=3,classMask=2047,families={"Damage"}}
end
ProjectEbonhold.PerkService={GetDiscoveredEchoes=function()return {[4]=true} end}
EbonAPI.State.GetOwned=function()return {perks={{spellId=3,stack=2}}} end
EbonAPI.State.GetLocked=function()return {perks={{spellId=2,stack=1}}} end
local function click(b,m)b.scripts.OnClick(b,m or "LeftButton") end
cmd("echoes")
local h=EchoLedgerCollections
assert(h:IsShown() and h.pane:IsShown() and #h.tabs==7)
assert(root.portrait.hidden and root.PortraitFrame.hidden)
assert(h.run.items[1].locked and h.run.items[2].stack==2 and #h.catalog.items==240)
assert(h.catalog.pages>1 and #h.catalog.pool<80)
click(h.catalog.next);assert(h.catalog.page==2)
h.search:SetText("Spark 240");h.search.scripts.OnTextChanged(h.search)
assert(#h.catalog.items==1 and h.catalog.page==1)
click(h.catalog.pool[1],"RightButton")
assert(EchoLedgerFights.meter.hud.collections.stars[240])
click(h.action);assert(h.pane:IsShown() and root:GetScale()>=1)
click(h.cog);click(h.options.rows[6])
local svc=ProjectEbonhold.PerkService
local slots={{name="One"},{name="Two"}}
local switched,removed,added,spent
svc.GetServerBuildSlots=function()return slots end
svc.GetServerMaxSlots=function()return 2 end
svc.GetMaximumPermanentEchoes=function()return 2 end
svc.ActivateServerBuildSlot=function(i)switched=i end
svc.UnlockPerk=function(i)removed=i end
svc.LockPerk=function(i)added=i end
ProjectEbonhold.OrbService={GetCharges=function()return 21 end,Arm=function()end,SpendOn=function(i)spent=i end}
cmd("echoes")
click(h.load);click(h.builds.rows[2]);assert(not switched);click(h.confirm.ok);assert(switched==2)
click(h.slots[1],"RightButton");click(h.confirm.cancel);assert(not removed)
click(h.slots[1],"RightButton");click(h.confirm.ok);assert(removed==2)
click(h.run.pool[2]);click(h.lock);click(h.confirm.ok);assert(added==3)
click(h.orbs);assert(spent==3)
h.scripts.OnMouseWheel(h,-1);assert(root:GetScale()==.95)
click(h.plus);assert(root:GetScale()==1 and h.pane:IsShown())
Ebonhold={AppearanceFlat={42,50,2,4,0,1,43,50,3,4,1,1}}
ezCollections={Collections={Appearances={[43]=true}}}
function GetItemInfo(id) return "Test helm "..id end
for i=2,7 do
 click(h.tabs[i]);assert(root.selectedTab==(i==3 and 1 or i) and h.pane.hidden and h.tabs[i].w>0)
 if i==3 then
  assert(h.ward:IsShown());h.ward.scripts.OnUpdate(h.ward)
  assert(not h.ward.scripts.OnUpdate)
 end
 if i==6 then
  assert(h.gate.w==336);click(h.action);assert(h.action.label.caption:find("Progress"))
 end
 assert(_G["CollectionsJournalTab"..i].alpha==0)
end
click(h.Raids);assert(opened=="Raids")
click(h.Dungeons);assert(opened=="Dungeons")
click(h.tabs[1]);click(h.cog);click(h.options.rows[3])
assert(EchoLedgerFights.meter.hud.collections.dense)
click(h.minus);assert(root:GetScale()==.95)
click(h.options.rows[7]);assert(h.hidden and root:GetScale()==1 and CollectionsJournalTab4.alpha==1 and CollectionsJournalTab4.mouse)
cmd("echoes");assert(h:IsShown())
click(h.close);assert(root.hidden and CollectionsJournalTab7.alpha==1)
assert(root.portrait:IsShown() and root.PortraitFrame:IsShown())
for i=1,1300 do
 local t=Ebonhold.AppearanceFlat
 for _,n in ipairs({i,50+i,2,4,0,1}) do t[#t+1]=n end
end
cmd("echoes transmog");assert(root.selectedTab==1 and h.ward:IsShown())
h.ward.scripts.OnUpdate(h.ward);assert(h.ward.scripts.OnUpdate)
h.ward.scripts.OnUpdate(h.ward);assert(not h.ward.scripts.OnUpdate)
click(h.tabs[1]);assert(h.pane:IsShown() and h.ward.hidden)
""")
