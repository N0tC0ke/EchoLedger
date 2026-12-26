from hud_loader import load_layout
from test_layout import vm,Path
vm.execute("""
local function noop() end
local combat=false
function InCombatLockdown()return combat end
function UnitExists(u)return u~="focus" end
function UnitCastingInfo(u)return "Bolt",nil,nil,nil,(now-.5)*1000,(now+.5)*1000 end
function UnitChannelInfo()end
function UnitGetTotalAbsorbs()return 43 end
function SetPortraitTexture(t,u)t.unit=u end
function UnitBuff(u,i)if i==1 then return "Evasion",nil,"icon",1,nil,15,now+3,nil,nil,nil,5277 end end
function UnitDebuff(u,i)if i==1 then return "Poison",nil,"icon",2,nil,10,now+5,"player",nil,nil,2818 end end
function GetSpellCooldown()return 0,0 end
function GetActionTexture(i)return "ability" end
function GetActionCooldown(i)return now-1,4 end
function GetSpellInfo(id)return "Spell"..id,nil,"testicon" end
function RegisterStateDriver(p,k,v)p.state=v end
function UnregisterStateDriver(p,k)p.state=nil end
local create=CreateFrame
local buttons={}
function CreateFrame(k,n,p,t)
 local f=create(k,n,p)
 if t=="ContainerFrameItemButtonTemplate" then
  f.nativeClick=function(self,mouse)self.lastNativeClick=mouse end
  f:SetScript("OnClick",f.nativeClick)
  function f:RegisterForClicks(...) self.registeredClicks={...} end
 end
 if t=="SecureActionButtonTemplate" then
  table.insert(buttons,f)
  function f:SetAttribute(k,v)assert(not combat);self[k]=v end
 end
 return f
end
local click=function(b)b.scripts.OnClick(b) end
local function open()SlashCmdList.ECHOLEDGERPANEL("ui") end
local log=EchoLedgerFights
local count=#log
local m=EchoLedgerMeter
click(m.settings)
local quick=EchoLedgerMeterSettings
assert(quick:IsShown() and (not EchoLedgerOptions or EchoLedgerOptions.hidden))
local c=log.meter.meter
local before=c.icons
click(quick.rows.icons);assert(c.icons~=before)
click(quick.rows.icons);assert(c.icons==before)
local w=c.width
click(quick.rows.width);assert(m:GetWidth()==w+10)
quick.rows.width.scripts.OnClick(quick.rows.width,"RightButton");assert(m:GetWidth()==w)
click(m.settings);assert(quick.hidden)
click(m.settings);open();assert(quick.hidden)
local e=EchoLedgerOptions
local function nav(name)click(e.nav[name])end
local function inc(n)click(e.rows[n].inc) end
local function press(n)
 local row=e.rows[n];click(row.value)
 if e.picker:IsShown() then
  local index=row.option.index%#row.option.choices+1
  e.picker:scroll(index-1-e.picker.offset);click(e.picker.options[index])
 end
end
assert(not e.hidden and e.identity.caption:find('ROGUE'))
nav("Meter")
assert(e.home.hidden and e.heading.caption:find("Meter"))
click(e.main);assert(not e.home.hidden and e.heading.caption:find("Modules"))
click(e.home.cards[1]);assert(e.home.hidden and not e.nav.Colors.hidden)
assert(log.meter.hud.font==1)
inc(2);assert(log.meter.hud.font==1 and m.rows[1].name.font:find("FRIZQT"))
click(e.undo);assert(m.rows[1].name.font:find("consola"))
click(e.preview)
assert(m.summary.caption:find("Sample"))
nav("Profiles");press(3)
assert(not EchoLedger_player.hidden and not EchoLedger_target.hidden)
assert(EchoLedger_player.values[1].caption:find("3240"))
assert(not EchoLedger_player.absorb.hidden and not EchoLedger_player.incoming.hidden and not EchoLedger_alerts.hidden)
nav("Player");inc(4);assert(EchoLedger_player.w==234)
nav("Meter");press(6);assert(m.rows[1].icon.hidden)
press(8);assert(m.rows[1].amount.hidden)
nav("Stat order");press(2);assert(EchoLedgerStats.tiles[3][1].caption:find("Crit"))
nav("Action bars");press(3);inc(17);assert(not EchoLedger_bar1.hidden and #buttons==0)
press(1);press(3);click(e.rows[1].dec)
nav("Watch list");press(1);e.entry:SetText("1234");e.entry.scripts.OnEnterPressed(e.entry)
nav("Profiles");press(5)
assert(not log.meter.layoutSlots)
click(e.cancel)
assert(e.hidden and #buttons==0 and log.meter.meter.icons and not log.meter.layoutSlots)
assert(log.meter.hud.player.hidden and #log==count)
open()
nav("Profiles");press(3)
nav("Action bars");press(3);inc(17)
nav("Style");inc(1)
nav("Profiles");press(5);click(e.apply)
assert(#buttons==12 and buttons[1].action==2 and buttons[12].action==13)
assert(log.meter.layoutSlots[1].hud.bar1.slot==2)
assert(log.meter.hud.accent==2 and not log.meter.hud.player.hidden)
assert(EchoLedger_player.face.unit=="player" and EchoLedger_player.values[3].caption:find("Bolt"))
assert(not EchoLedger_plates.hidden and not EchoLedger_alerts.hidden)
open();nav("Profiles");press(1);assert(EchoLedger_player.hidden)
press(4);assert(not EchoLedger_player.hidden);click(e.cancel)
open();nav("Style");inc(1)
combat=true
local eventDriver
for _,f in ipairs(frames) do
 if f.scripts.OnEvent and f~=frames[1] then eventDriver=f end
end
eventDriver.scripts.OnEvent(nil,"PLAYER_REGEN_DISABLED")
assert(not e.hidden and log.meter.hud.accent==2)
click(e.cancel)
open();assert(not e.hidden)
nav("Style");inc(1);click(e.apply)
assert(e.hidden and log.meter.hud.accent==2)
combat=false
eventDriver.scripts.OnEvent(nil,"PLAYER_REGEN_ENABLED")
assert(log.meter.hud.accent==3)
assert(buttons[1].action==2)
assert(oldArchive.meter.hud.bar1.hidden and oldArchive.meter.hud.watch[1]==324)
assert(log.meter.hud.watch[1]==5277)
open();nav("Profiles");press(1);click(e.apply)
assert(log.meter.hud.bar1.hidden and #log==count and log.meter.total.rows[1]["SSinister Strike"].n==65)
rogueData=log
EchoLedgerFights=oldArchive
function UnitClass()return "Shaman","SHAMAN" end
function UnitName()return "Cowfaker" end
function UnitPowerType()return 0 end
function UnitPower()return 111 end
function UnitHealthMax()return 888 end
function GetCombatRatingBonus()return 2 end
function GetTotemInfo(i)return i==1,"Earth",now-3,60,"totem" end
function UnitBuff()end
function UnitCanAttack()return true end
function UnitIsUnit(a,b)return a==b end
local plate={IsVisible=function()return true end}
C_NamePlate={GetNamePlateForUnit=function(u)return plate end}
UnitGetTotalAbsorbs=nil
DragonUI={UnitFrameLayersKit={heal={GetHealAmount=function()return 200 end},absorb={Unit_Total=function()return 88 end}}}
""")
load_layout(vm)
vm.execute("""
local d=frames[#frames]
d.scripts.OnEvent()
local events=frames[#frames]
local function click(b)b.scripts.OnClick(b) end
SlashCmdList.ECHOLEDGERPANEL("ui")
local e=EchoLedgerOptions
local function nav(name)click(e.nav[name])end
local function press(i)
 local row=e.rows[i];click(row.value)
 if e.picker:IsShown() then
  local index=row.option.index%#row.option.choices+1
  e.picker:scroll(index-1-e.picker.offset);click(e.picker.options[index])
 end
end
for _,name in ipairs({"Player","Target","Focus","Character","Stat order","Style","Action bars","Timers","Meter","Watch list","Debuffs","Profiles"}) do
 nav(name)
 e.list:scrollTo(e.list.limit);e.list:scrollTo(0)
end
nav("Profiles");press(3)
nav("Debuffs");press(9)
nav("Style");press(4)
nav("Meter");press(9)
click(e.apply)
assert(EchoLedgerFights.meter.hud.plates.nearby and not EchoLedgerFights.meter.meter.rate)
assert(EchoLedger_player.shieldText.caption:find("+88",1,true))
assert(not EchoLedger_player.shieldText.hidden and EchoLedger_player.castSpan<EchoLedger_player.span)
assert(not EchoLedger_player.incoming.hidden and EchoLedger_player.values[2].caption:find("111"))
assert(not EchoLedger_alerts.hidden and EchoLedger_alerts.slots[1].time.caption:find("UP"))
events.scripts.OnEvent(nil,"NAME_PLATE_UNIT_ADDED","nameplate1")
local first=#frames+1
d.scripts.OnUpdate(d,.5)
local extra=frames[first]
assert(extra.token=="nameplate1" and not extra.hidden)
events.scripts.OnEvent(nil,"NAME_PLATE_UNIT_REMOVED","nameplate1")
d.scripts.OnUpdate(d,.5);assert(extra.hidden)
assert(rogueData.meter.meter.rate and rogueData.meter.hud.plates.hidden)
assert(EchoLedgerFights.meter.hud.texture==2)
""")
print("HUD drafts, preview, controls, live units, action slots, combat lockdown, saved layouts and character isolation passed.")

