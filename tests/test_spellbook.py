from test_modules import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
EchoLedgerFights.meter.customWindows=true
local key,slot,kind,link,combat,shift,native
function GetBindingKey(k)if k=="TOGGLESPELLBOOK" then return "P" end end
function GetBindingAction(k)if k=="P" then return "TOGGLESPELLBOOK" end end
function SetOverrideBindingClick(f,_,k,b)if k=="P" then key=b end end
function ClearOverrideBindings(f)if f==EchoLedgerBookKey then key=nil end end
function InCombatLockdown()return combat end
function ToggleSpellBook(k)native=k end
function GetNumSpellTabs()return 2 end
function GetSpellTabInfo(i)
 if i==1 then return "General",nil,0,1 end
 return "Elemental Combat",nil,1,80
end
function HasPetSpells()return 1 end
function IsPassiveSpell(i,k)return i==1 and k~="pet" end
function GetSpellName(i,k)
 if k=="pet" then return "Bite","Rank 1" end
 if i==1 then return "Training","" end
 if i<=3 then return "Flame Shock","Rank "..(i-1) end
 return "Skill "..i,""
end
function GetSpellTexture()return "icon" end
function GetSpellCooldown()return GetTime()-3,10,1 end
function PickupSpell(i,k)slot=i;kind=k end
function GetSpellLink(i)return "spell:"..i end
function ChatEdit_InsertLink(v)link=v end
function IsShiftKeyDown()return shift end
local function click(b,m)b.scripts.OnClick(b,m or "LeftButton")end
local create=CreateFrame
function CreateFrame(kind,name,...)
 local t=create(kind,name,...)
 if name=="EchoLedgerBookScan" then
  function t:SetOwner()end
  function t:ClearLines()end
  function t:NumLines()return 2 end
  function t:SetSpell(i,k)
   EchoLedgerBookScanTextLeft2=self:CreateFontString()
   EchoLedgerBookScanTextLeft2:SetText("Description "..i.." Physical damage and Fire damage from Flame Shock. Bonfire.")
  end
 end
 return t
end
cmd("clean")
assert(key=="EchoLedgerBookKey")
click(EchoLedgerBookKey)
local f=EchoLedgerSpellbook
assert(f:IsShown() and f.pages>1 and f.cells[1].type1==nil)
assert(f.cells[2].spell=="Flame Shock(Rank 2)" and f.cells[2].type1=="spell")
assert(f.cells[2].timer.caption=="7")
assert(f.nav[4]:IsShown() and f.counts[4]==79 and f.details)
click(f.nav[4]);assert(f.cells[1].spell=="Flame Shock(Rank 2)")
assert(f.info.body.caption:find("Description 3"))
local refs=f.info.refs
assert(refs.refs[1].name=="Physical damage" and refs.refs[2].name=="Fire damage")
assert(refs.refs[3].id==3 and #refs.refs==3 and refs.msg:find("|cffffd482|Hechoinfo:1"))
local tip=GameTooltip
local shown,spell
GameTooltip={SetOwner=function()end,SetText=function()end,Show=function()end,IsOwned=function()return true end,
 AddLine=function(_,s)shown=s end,SetSpell=function(_,i)spell=i end,Hide=function()shown=nil end}
refs.scripts.OnHyperlinkEnter(refs,"echoinfo:1");assert(shown:find("Armor"))
refs.scripts.OnHyperlinkLeave(refs);assert(not shown)
refs.scripts.OnHyperlinkClick(refs,"echoinfo:3");assert(spell==3 and refs.pin)
refs.scripts.OnHyperlinkClick(refs,"echoinfo:3");assert(not refs.pin)
GameTooltip=tip
assert(f.nav[4].label.caption:find("Elemental Combat") and not f.nav[4].label.hidden)
click(f.info.compare);assert(f.visible==2 and f.cells[1].spell=="Flame Shock(Rank 1)")
click(f.ranks);assert(f.visible>2 and f.cells[1].spell=="Flame Shock(Rank 2)")
click(f.nav[1]);click(f.filters[3]);assert(f.visible==1 and f.cells[1].spell=="Training")
click(f.filters[2]);assert(f.cells[1].spell=="Flame Shock(Rank 2)")
click(f.mode);assert(f.cells[1].type1==nil)
click(f.mode);assert(f.cells[1].type1=="spell")
click(f.filters[1])
f.cells[2].scripts.PostClick(f.cells[2],"MiddleButton")
assert(f.pinned and f.chosen.name=="Flame Shock")
f.cells[2].scripts.PostClick(f.cells[2],"MiddleButton");assert(not f.pinned)
local config=EchoLedgerFights.meter.hud.spellbook
config.width=840;click(f.view);assert(f.info:GetWidth()==230)
config.width=454;config.height=320;click(f.view);assert(f.info.hidden and f.nav[1]:IsShown())
config.width=620;config.height=466;click(f.view);assert(f.info:IsShown())
click(f.next);assert(f.page==2);click(f.prev)
local function search(s)f.search:SetText(s);f.search.scripts.OnTextChanged(f.search)end
search("flame");assert(f.visible==1)
local b=f.cells[1];b.scripts.OnDragStart(b);assert(slot==3 and kind=="spell")
shift=true;b.scripts.PostClick(b,"LeftButton");assert(link=="spell:3");shift=false
b.scripts.PostClick(b,"RightButton");assert(not b.star.hidden)
click(f.settings)
local p=EchoLedgerSpellSettings
assert(p:IsShown() and EchoLedgerOptions.hidden)
click(p.rows.highest);assert(f.visible==2 and f.cells[1].spell=="Flame Shock(Rank 1)")
click(p.rows.style);click(p.rows.style);assert(b.title.hidden)
click(p.rows.timers);assert(b.timer.caption=="")
click(p.rows.width);assert(f:GetWidth()==630)
click(p.rows.columns);assert(EchoLedgerFights.meter.hud.spellbook.columns==1)
click(f.settings);search("");click(f.category);assert(f.visible==2)
click(f.category,"RightButton");search("bite");assert(f.visible==1)
b.scripts.OnDragStart(b);assert(slot==1 and kind=="pet")
click(f.original);assert(native=="spell" and f.hidden)
native=nil;combat=true;cmd("book");assert(native=="spell" and f.hidden)
combat=false;cmd("book");assert(f:IsShown())
cmd("restore");assert(not key and f.hidden)
""")
