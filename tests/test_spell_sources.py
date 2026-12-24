"""Exercise both directions with actual Ebonhold spell, talent and node IDs."""
from pathlib import Path
from test_modules import vm

vm.execute(Path("EchoLedger/Catalog.lua").read_text(encoding="utf-8-sig"))
vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
EchoLedgerFights.meter.customWindows=true
local function click(b)b.scripts.OnClick(b,"LeftButton")end
local combat=false
function InCombatLockdown()return combat end
function CastSpell()error("navigation cast a spell")end
function GetNumTalentTabs()return 1 end
function GetTalentTabInfo()return "Elemental","icon",3 end
function GetNumTalents()return 2 end
function GetTalentInfo(_,i)return i==1 and "Concussion" or "Lightning Overload","icon",1,i,3,5 end
function GetTalentLink(_,i)return "talent:"..(i==1 and 563 or 1685)..":2" end
function GetNumSpellTabs()return 1 end
function GetSpellTabInfo()return "Elemental Combat","icon",0,3 end
function HasPetSpells()return 0 end
function GetSpellName(i)return i==3 and "Chain Lightning" or "Lightning Bolt","Rank "..i end
function GetSpellTexture()return "texture" end
function GetSpellInfo(id)return id==403 and "Lightning Bolt" or "Improved Lightning Bolt",nil,"icon" end
function GetSpellLink(i)return "spell:"..({403,49238,421})[i] end
function IsPassiveSpell()return false end
local create=CreateFrame
function CreateFrame(kind,name,...)
 local t=create(kind,name,...)
 if name=="EchoLedgerTreeScan" then
  function t:SetOwner()end
  function t:ClearLines()end
  function t:NumLines()return 2 end
  function t:SetTalent()
   EchoLedgerTreeScanTextLeft2=self:CreateFontString()
   function EchoLedgerTreeScanTextLeft2:GetText()return self.caption end
   EchoLedgerTreeScanTextLeft2.caption="Increases Lightning Bolt damage. |Hspell:403|h[Lightning Bolt]|h"
  end
 end
 return t
end
ProjectEbonhold.ClassTree={owned={[31615]=true},loaded=true}
TalentDatabase={[0]={nodes={{id=31615,x=0,y=0,classId=7,spells={120755}}}}}
cmd("talents")
local t=EchoLedgerTalentTree
click(t.buttons[1])
local refs=t.detail.refs
assert(refs.refs[1].kind and refs.refs[2].spell==403)
local function jump(i)refs.scripts.OnHyperlinkClick(refs,"echoinfo:"..i)end
jump(1)
local f=EchoLedgerSpellbook
assert(t.hidden and f:IsShown() and f.visible==1 and f.chosen.id==2)
local m=f.mods
assert(m:IsShown() and #m.items==3)
assert(m.items[1].name=="Concussion" and m.items[1].rank==3)
assert(m.items[2].id==31615 and m.items[2].rank==1)
assert(m.items[3].effect=="Mention")
assert(m.totals["Power%"]==5 and m.items[1].amount=="Direct +3%" and m.items[2].amount=="Direct +2%")
local held={{spellId=1066008,stack=2},{spellId=1060012,stack=1}}
EbonAPI.State.GetOwned=function()return {perks=held} end
EbonAPI.State.GetLocked=function()return {perks={{spellId=1066008,stack=1}}} end
click(m.total)
assert(#m.items==5 and m.totals["Power%"]==5 and m.synced)
local found={}
for _,row in ipairs(m.items) do found[row.id]=row.amount end
assert(found[1066008]=="Conditional  14%" and found[1060012]=="7 PPM")
held[1].stack=3
m.scripts.OnEvent(m,"PLAYER_TALENT_UPDATE");m.scripts.OnUpdate(m,.1)
for _,row in ipairs(m.items) do if row.id==1066008 then assert(row.amount=="Conditional  21%") end end
local old=GetSpellLink
function GetSpellLink()return "spell:1064" end
held={{spellId=1066018,stack=2}}
click(m.total);assert(m.totals.Targets==4)
function GetSpellLink()return "spell:2894" end
held={{spellId=200302,stack=2}}
click(m.total);assert(m.totals["Cooldown%"]==-16)
GetSpellLink=old;held={}
click(m.total)
click(m.back);assert(m.hidden and f.cells[1].spellData.name=="Lightning Bolt")
click(f.buffs);click(m.rows[1]);assert(t:IsShown() and t.selected.name=="Concussion" and f.hidden)
jump(2);assert(f.chosen.id==1 and m:IsShown())
click(m.rows[2]);assert(EchoLedgerPassiveTree.selected.id==31615 and f.hidden)
cmd("talents");jump(1);click(m.back);click(f.nav[1])
assert(f.visible==2 and not f.jump)
""")
