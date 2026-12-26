from test_modules import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
local driver,events
for _,f in ipairs(frames) do
 if f.scripts.OnUpdate and f.scripts.OnEvent then driver=f
 elseif f.scripts.OnEvent then events=f end
end
local all={}
for _,prefix in ipairs({"BuffButton","DebuffButton","TempEnchant"}) do
 for i=1,prefix=="TempEnchant" and 3 or 40 do
  local key=prefix..i
  local b=_G[key] or CreateFrame("Button",key)
  b.GetPoint=BuffButton1.GetPoint;b.GetNumPoints=BuffButton1.GetNumPoints;b.SetPoint=BuffButton1.SetPoint
  b:SetSize(30,30);b:Show()
  function b:GetEffectiveScale()return self.scale*1.25*UIParent:GetEffectiveScale() end
  all[#all+1]=b
 end
end
cmd("clean")
local function root(name)
 local obj=_G[name] or CreateFrame("Frame",name)
 obj.parent=UIParent
 function obj:GetParent()return self.parent end
 function obj:SetParent(p)self.parent=p end
 return obj
end
local auraParents={root("BuffFrame"),root("TemporaryEnchantFrame"),root("EbonholdEditModeDebuffs")}
cmd("beta")
for _,obj in ipairs(auraParents) do assert(obj.parent==UIParent,"Beta hid an aura parent") end
cmd("beta")
local h=EchoLedgerFights.meter.hud.auraStyle
local post
DragonUI.BuffFrameModule={UpdateLayoutPreview=function()end}
local old=hooksecurefunc
function hooksecurefunc(obj,k,fn)
 if obj==DragonUI.BuffFrameModule then assert(k=="UpdateLayoutPreview");post=fn
 else old(obj,k,fn) end
end
events.scripts.OnEvent(nil,"PLAYER_ENTERING_WORLD")
assert(post)
h.width=200;h.height=94;h.scale=.85
local function check()
 local cells={}
 for _,b in ipairs(all) do
  if b:IsShown() then
   local s=b.scale*1.25
   local x,y=-b.pt[4]*s,-b.pt[5]*s
   assert(x>=-.001 and y>=-.001 and x+30*s<=170.001 and y+30*s<=79.901)
   for _,r in ipairs(cells) do
    assert(x+30*s<=r[1]+.001 or r[1]+r[3]<=x+.001 or y+30*s<=r[2]+.001 or r[2]+r[3]<=y+.001)
   end
   cells[#cells+1]={x,y,30*s}
  end
 end
end
for n=1,16 do
 h.buffFlow=n%2+1;h.debuffFlow=3-h.buffFlow
 for i,b in ipairs(all) do
  if i%7==n%8 then b:Hide() else b:Show();b:SetScale(1);b:SetPoint("TOP",UIParent,"TOP",0,0) end
 end
 post();check()
end
BuffButton3.consolidated=true
BuffButton3:SetPoint("TOPLEFT",UIParent,"TOPLEFT",5,0)
post();assert(BuffButton3.pt[4]==5)
BuffButton3.consolidated=nil
-- The client can leave unused weapon or aura frames shown for a pass.
for _,b in ipairs(all) do b:Show() end
local prior=GetWeaponEnchantInfo
function GetWeaponEnchantInfo()return true,180000,1,nil,nil,nil end
function BuffButton2:IsVisible()return false end
BUFF_ACTUAL_DISPLAY=7;DEBUFF_ACTUAL_DISPLAY=0
h.buffFlow=1;h.width=248;h.height=88;h.scale=1;h.iconSize=30;h.gap=4
post()
local function left(b)return (-b.pt[4]+30)*1.25*b.scale end
assert(math.abs(left(TempEnchant1)-248)<.01)
assert(math.abs(left(BuffButton1)-214)<.01)
assert(math.abs(left(BuffButton3)-180)<.01)
assert(BuffButton7.pt[5]==0)
-- DragonUI ignores requested offsets for the gold consolidated button.
local saved=ConsolidatedBuffs
local g=CreateFrame("Button","ConsolidatedBuffs")
g:SetSize(30,30);g.GetPoint=BuffButton1.GetPoint;g.GetNumPoints=BuffButton1.GetNumPoints
function g:SetPoint()self.pt={"TOPRIGHT",DragonUI_Buff,"TOPRIGHT",0,0} end
function g:GetEffectiveScale()return self.scale*1.25*UIParent:GetEffectiveScale() end
g:SetPoint();g:Show()
post()
assert(math.abs(left(BuffButton1)-214)<.01 and math.abs(left(BuffButton6)-78)<.01)
assert(math.abs(left(g)-30)<.01 and BuffButton7.pt[5]<0)
h.buffFlow=2;post()
assert(math.abs(left(TempEnchant1)-64)<.01 and math.abs(left(BuffButton1)-98)<.01)
assert(BuffButton7.pt[5]<0)
g:Hide();post();assert(BuffButton7.pt[5]==0)
ConsolidatedBuffs=saved
BuffButton2.IsVisible=nil;GetWeaponEnchantInfo=prior
BUFF_ACTUAL_DISPLAY=nil;DEBUFF_ACTUAL_DISPLAY=nil
h.width=200;h.height=94;h.scale=.85
local pinned=BuffButton1
pinned:Show();post()
local previous=GetWeaponEnchantInfo
local scans=0
function GetWeaponEnchantInfo()scans=scans+1;return true,180000,1,nil,nil,nil end
function InCombatLockdown()return true end
for i=1,40 do post() end
assert(scans==0)
driver.scripts.OnUpdate(driver,.001)
assert(scans==1)
GetWeaponEnchantInfo=previous
function pinned:IsProtected()return true end
function InCombatLockdown()return true end
local pt=BuffButton2.pt
TempEnchant1:Hide();post();assert(BuffButton2.pt==pt)
function InCombatLockdown()return false end
events.scripts.OnEvent(nil,"PLAYER_REGEN_ENABLED")
post();check()
local owner
GameTooltip={IsOwned=function(_,b)return owner==b end,SetOwner=function(_,b)owner=b end,
 SetText=function()end,AddLine=function()end,Show=function()end,Hide=function()owner=nil end}
local over=EchoLedger_progress
function MouseIsOver(b)return b==over end
function UnitXP()return 123 end
function UnitXPMax()return 500 end
function over:IsVisible()return true end
driver.scripts.OnUpdate(driver,.15);assert(owner==over and owner)
over=nil;driver.scripts.OnUpdate(driver,.15);assert(not owner)
local function click(b,mouse) b.scripts.OnClick(b,mouse or "LeftButton") end
local live=EchoLedgerFights.meter.hud
local before=UnitBuff
local function playerBuffs(u,i)
 if i==1 then return "Stone Armor",nil,"armor",1,nil,40,now+15,"player",nil,nil,7001 end
 if i==2 then return "Storm Ward",nil,"ward",1,nil,30,now+9,"player",nil,nil,7002 end
end
UnitBuff=playerBuffs
function BuffButton1:GetID()return 1 end
function BuffButton2:GetID()return 2 end
function GetNumSpellTabs()return 1 end
function GetSpellTabInfo()return "Storm",nil,0,1 end
function GetSpellName()return "Stormstrike" end
function GetSpellTexture()return "book" end
function GetSpellLink()return "|Hspell:12345|h[Stormstrike]|h" end
function InCombatLockdown()return true end
cmd("buffprio")
local panel=EchoLedgerDebuffPriority
assert(panel.buff and panel.live[2].id==7002)
panel.input:SetText("storm")
panel.input.scripts.OnTabPressed()
assert(panel.input:GetText()=="Storm Ward" and panel.live[2].id==12345)
click(panel.live[1])
local r=live.buffPriority.rules[1]
assert(r.name=="storm ward" and panel.sample:IsShown())
click(panel.styleButtons[1]);click(panel.styleButtons[2]);click(panel.styleButtons[3]);click(panel.styleButtons[4])
assert(r.size==42 and r.tint==2 and r.glow==3 and r.timer==2)
panel.scripts.OnUpdate(panel,.3)
assert(panel.sample.ledgerAuraFX:IsShown() and panel.time.caption)
function InCombatLockdown()return false end
panel:Hide()
for _,b in ipairs(all) do b:Hide() end
BuffButton1:Show();BuffButton2:Show()
h.buffFlow=1;post()
assert(BuffButton2.scale>BuffButton1.scale)
assert(BuffButton2.pt[4]*BuffButton2.scale<BuffButton1.pt[4]*BuffButton1.scale)
check()
h.buffFlow=2;post();check()
assert(BuffButton2.pt[4]==0)
live.buffPriority.enabled=false;post()
assert(math.abs(BuffButton2.scale-BuffButton1.scale)<.001)
UnitBuff=before
""")
print("Crowded aura grids, deferred native layout, protected icons and passive hover passed.")
