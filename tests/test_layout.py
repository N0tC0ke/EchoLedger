from test_live import vm,Path
vm.execute("""
function UIParent:GetWidth()return 1366 end
local function noop()end
local function widget()
 local w={scripts={},scale=1}
 function w:SetScript(k,v)self.scripts[k]=v end
 function w:CreateTexture()return widget()end
 w.CreateFontString=w.CreateTexture
 function w:SetText(t)
  local plain=tostring(t):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
  assert(not plain:find("|",1,true),t)
  self.caption=t
 end
 function w:SetFont(path,size)self.font=path;self.size=size;return true end
 function w:SetScrollChild(child) self.scrollChild=child end
 function w:SetVerticalScroll(y) self.scrollY=y end
 function w:SetSize(x,y)self.w=x;self.h=y end
 function w:SetHeight(y)self.h=y end
 function w:SetWidth(x)self.w=x end
 function w:GetHeight()return self.h end
 function w:GetWidth()return self.w end
 function w:SetScale(s)self.scale=s end
 function w:GetScale()return self.scale end
 function w:GetFrameLevel()return self.level or 1 end
 function w:SetFrameLevel(n)self.level=n end
 function w:GetText()return self.caption end
 function w:SetAttribute(k,v)self[k]=v end
 for k in ("SetAutoFocus SetFontObject SetNumeric SetMaxLetters SetTextInsets ClearFocus SetFocus HighlightText RegisterForClicks"):gmatch("%S+") do w[k]=noop end
 function w:GetCenter()return 400,400 end
 function w:Hide()self.hidden=true end
 function w:IsShown()return not self.hidden end
 function w:Show()self.hidden=false end
 for k in ("SetTexture SetAlpha SetJustifyH SetHighlightTexture SetPoint SetAllPoints SetFrameStrata SetMovable SetClampedToScreen EnableMouse RegisterForDrag EnableMouseWheel ClearAllPoints SetDrawLayer SetResizable SetMinResize SetMaxResize SetNormalTexture RegisterEvent StopMovingOrSizing"):gmatch("%S+") do w[k]=noop end
 function w:SetVertexColor(r,g,b,a)self.tint={r,g,b,a} end
 function w:SetTexCoord(l,r,t,b)self.uv={l,r,t,b} end
 return w
end
function CreateFrame(_,name)
 local f=widget();frames[#frames+1]=f
 if name then _G[name]=f end
 return f
end
GameTooltip={IsOwned=noop}
function UnitAttackPower()return 100,10,-3 end
function UnitHealth()return 555 end
function UnitPowerType()return 0 end
function UnitStat()return 90,100 end
UnitArmor=UnitStat;UnitResistance=UnitStat
UnitPower=UnitHealth;UnitPowerMax=UnitHealth;UnitHealthMax=UnitHealth
GetSpellBonusDamage=UnitHealth;GetSpellBonusHealing=UnitHealth
function UnitName()return "Test" end
""")
vm.execute(Path('EchoLedger/Layout.lua').read_text(encoding="utf-8-sig"))
vm.execute("""
local d=frames[#frames]
d.scripts.OnEvent()
local m,s=EchoLedgerMeter,EchoLedgerStats
local function click(b)b.scripts.OnClick(b) end
assert(s.tiles[1][2].caption=="555 / 555" and s.tiles[1].percent.caption=="100%")
assert(s.tiles[2][1].caption=="Mana" and s.tiles[2].bar.w==262)
UnitPower=function() return 0 end
d.scripts.OnUpdate(d,.5)
assert(s.tiles[2].bar.hidden and s.tiles[2].percent.caption=="0%")
UnitPower=function() return 111 end
d.scripts.OnUpdate(d,.5)
assert(not s.tiles[2].bar.hidden and s.tiles[2].percent.caption=="20%")
assert(math.abs(s.tiles[2].bar.w-52.4)<.001)
for i=1,20 do click(m.down) end
assert(m.scale==.5 and m.size.label.caption:find("50%%"))
click(m.up);assert(m.scale==.55);click(m.size);assert(m.scale==1)
assert(s.page.label.caption:find("Offense") and m.tabs[1].hint:find("Overall"))
m:SetWidth(320);d.scripts.OnUpdate(d,1)
local tabsWidth=0
for _,tab in ipairs(m.tabs) do
 assert(tab.label.w>=#tab.tip*7 and tab.label.caption:find(tab.tip))
 tabsWidth=math.max(tabsWidth,tab.tabX+tab.label.w)
end
assert(#m.tabs==7 and m.wrapTabs and tabsWidth<=m.w-7)
assert(m.tabs[1].tip=="Damage" and m.tabs[1].label.caption:find("Damage") and m.tabs[1].label.font:find("consolab.ttf") and not m.tabs[1].line.hidden)
assert(m.tabs[2].line.hidden and not m.scope and not m.reset and not m.padlock)
assert(s.page.tip=="Offense" and s.toggle.tip=="Minimize")
function InCombatLockdown() return false end
local changes={}
function SetCVar(k,v) changes[k]=v end
function Sound_GameSystem_RestartSoundSystem() changes.restarted=true end
assert(not changes.restarted)
SlashCmdList.ECHOLEDGERPANEL("sound")
assert(changes.restarted and changes.Sound_OutputDriverIndex=="0" and not changes.Sound_MasterVolume and not changes.Sound_EnableMusic)
click(s.page);click(s.page);click(s.page)
local saved=#EchoLedgerFights
now=150;event("PLAYER_REGEN_DISABLED")
function hit(n)send("SPELL_DAMAGE","me",nil,0,"target",nil,0,10,"Lightning Bolt",4,n)end
hit(500)
send("SPELL_HEAL","me",nil,0,"me",nil,0,11,"Wave",4,90,20)
send("SPELL_DAMAGE","target",nil,0,"me",nil,0,11,"Fire",4,32)
send("SPELL_DAMAGE","me",nil,0,"target",nil,0,200404,"Fire Brand",4,10)
now=152;tick(.2);d.scripts.OnUpdate(d,.2)
assert(m.summary.caption:find("255 DPS"),m.summary.caption)
assert(m.rows[1].data.n==500 and m.rows[2].data.n==10)
assert(m.rows[2].data.kind=="Echo" and m.rows[2].elementMask==4 and m.rows[2].data.schools[4]==10)
assert(m.rows[1].amount.caption=="500" and m.rows[1].rate.caption=="250" and m.rows[1].value.caption:find("98.0%%"))
click(m.tabs[2]);assert(m.rows[1].data.n==70)
assert(m.rows[1].elementCount==0 and m.rows[2].elements[1].hidden)
assert(m.summary.caption:find("70 healed  20 OH",1,true))
send("SPELL_PERIODIC_HEAL","me",nil,0,"me",nil,0,12,"Surplus",4,50,50)
d.scripts.OnUpdate(d,.2)
assert(m.rows[2].data.n==0 and m.rows[2].data.extra==50)
assert(m.summary.caption:find("70 healed  70 OH",1,true))
assert(m.rows[2].value.caption:find("0.0%%"))
click(m.tabs[3]);assert(m.rows[1].data.n==32)
click(m.tabs[4]);assert(m.rows[1].data.n==1)
click(m.tabs[5]);assert(m.summary.caption:find("Threat") and m.rows[1].rate.hidden)
event("PLAYER_REGEN_ENABLED")
click(m.tabs[1]);m.tabs[1].scripts.OnClick(m.tabs[1],"RightButton");assert(m.rows[1].data.n==500)
m.tabs[1].scripts.OnClick(m.tabs[1],"RightButton");now=155;event("PLAYER_REGEN_DISABLED");hit(20)
SlashCmdList.ECHOLEDGERPANEL("reset");assert(m.rows[1].data.n==520);SlashCmdList.ECHOLEDGERPANEL("reset")
hit(7);d.scripts.OnUpdate(d,.2);assert(m.rows[1].data.n==7 and m.quickReset.glyph.uv[1]==.75)
click(m.quickReset);assert(m.rows[1].hidden and #EchoLedgerFights==saved+1)
hit(14);now=156;event("PLAYER_REGEN_ENABLED");d.scripts.OnUpdate(d,1)
assert(m.rows[1].data.n==14 and #EchoLedgerFights==saved+2)
click(m.toggle);assert(m.h==28 and m.body.hidden);click(m.toggle)
m.head.scripts.OnMouseWheel(nil,1);assert(m.scale>1)
SlashCmdList.ECHOLEDGERPANEL("stats");assert(s.hidden)
SlashCmdList.ECHOLEDGERPANEL("home");assert(not s.hidden and m.scale==1)
-- Fresh character, same client. Do not copy the other character's meter.
oldArchive=EchoLedgerFights
EchoLedgerFights={meter={saveCombat=true}}
function UnitClass()return "Rogue","ROGUE" end
function UnitName()return "Voododge" end
function UnitPowerType()return 3 end
function UnitPower()return 72 end
function GetComboPoints(unit,target)assert(unit=="player" and target=="target");return 4 end
function GetCombatRatingBonus(i)assert(i==18 or i==6);return 3 end
function GetDodgeChance()return 21 end
function GetParryChance()return 7 end
""")
vm.execute(Path('EchoLedger/Layout.lua').read_text(encoding="utf-8-sig"))
vm.execute("""
local d=frames[#frames]
d.scripts.OnEvent()
local m,s=EchoLedgerMeter,EchoLedgerStats
assert(m.summary.caption:find("0 total") and s.title.caption:find("Voododge"))
assert(s.tiles[2][1].caption:find("Energy") and s.tiles[2][2].caption=="72 / 555")
assert(s.tiles[5][2].caption=="4" and s.tiles[7][2].caption=="21.0%")
now=200;event("PLAYER_REGEN_DISABLED")
send("SWING_DAMAGE","me",nil,0,"mob",nil,0,45,0,1,0,0,0,true)
send("SPELL_DAMAGE","me",nil,0,"mob",nil,0,1752,"Sinister Strike",1,65)
send("SPELL_PERIODIC_DAMAGE","me",nil,0,"mob",nil,0,2818,"Deadly Poison",8,10)
send("SWING_MISSED","mob",nil,0,"me",nil,0,"DODGE")
send("SWING_MISSED","mob",nil,0,"me",nil,0,"PARRY")
send("SPELL_DAMAGE","me",nil,0,"mob",nil,0,104872,"Counter-strike",1,30)
send("SPELL_DAMAGE","other",nil,0,"mob",nil,0,104872,"Counter-strike",1,30)
send("SPELL_DAMAGE","me",nil,0,"mob",nil,0,51677,"Unfair Advantage",1,20)
send("SPELL_DAMAGE","me",nil,0,"mob",nil,0,104875,"Echo of Steel",1,30)
send("SPELL_ENERGIZE","me",nil,0,"me",nil,0,35548,"Combat Potency",1,15)
now=202;tick(.2);d.scripts.OnUpdate(d,.2)
assert(m.summary.caption:find("100 DPS") and m.summary.caption:find("200 total"),m.summary.caption)
assert(m.rows[1].data.name=="Sinister Strike" and m.rows[2].data.extra==1)
m.tabs[4].scripts.OnClick()
assert(m.summary.caption:find("4 total"),m.summary.caption)
event("PLAYER_REGEN_ENABLED")
local total=EchoLedgerFights.meter.total
assert(total.roles[5]==1 and total.roles[6]==1 and total.rows[4]["Counter-strike"].n==1)
assert(#EchoLedgerFights==1 and oldArchive.meter.total.rows[1]["SLightning Bolt"].n==14)
for i=1,32 do total.rows[1]["S"..i]={n=i,name="Spell "..i,hits=1,extra=0,kind="Skill"} end
local function click(b)b.scripts.OnClick(b) end
click(m.tabs[1])
assert(m.step==15 and not m.rows[10].hidden and m.rows[11].hidden)
click(m.density)
assert(m.step==23 and not m.rows[6].hidden and m.rows[7].hidden)
click(m.density)
m:SetHeight(530);d.scripts.OnUpdate(d,1)
assert(not m.rows[29].hidden)
m.body.scripts.OnMouseWheel(nil,-100)
assert(m.rows[29].data.n==1)
""")
print("Native stats, all meter tabs, combat resets, archive and panel controls passed.")
