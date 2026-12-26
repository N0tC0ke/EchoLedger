from test_panels import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
local e=EchoLedgerOptions
local function click(b)b.scripts.OnClick(b) end
local function tab(name)click(e.nav[name])end
local function press(n)
 local row=e.rows[n];click(row.value)
 if e.picker:IsShown() then
  local index=row.option.index%#row.option.choices+1
  e.picker:scroll(index-1-e.picker.offset);click(e.picker.options[index])
 end
end
local events,driver
for _,f in ipairs(frames) do
 if f.scripts.OnEvent and f.scripts.OnUpdate then driver=f
 elseif f.scripts.OnEvent then events=f end
end
local function step()driver.scripts.OnUpdate(driver,.2)end
local function event(t)events.scripts.OnEvent(nil,t,"player");step() end
local p,r=0,0
function GetNumPartyMembers()return p end
function GetNumRaidMembers()return r end
function GetRaidRosterInfo(i)return "Hunter",i==1 and 2 or 0,math.ceil(i/5) end
function UnitIsConnected(u)return u~="raid3" end
function UnitIsDeadOrGhost(u)return u=="raid4" end
function UnitIsUnit(a,b)return a=="raid2" end
cmd("clean")
local party,raid,group=EchoLedger_party,EchoLedger_raid,EchoLedger_group
assert(party.hidden and raid.hidden and group.hidden)
click(EchoLedgerMenuTile13.hit);assert(not group.hidden and not group.hint.hidden and group.leave.hidden)
cmd("group");assert(group.hidden)
cmd("");assert(not e.home.hidden)
click(e.home.cards[2]);tab("Party & raid")
assert(not party.hidden and not party.previewBadge.hidden)
local first=party.cells[1]
assert(first.mp.h==14 and first.hp.h==25 and first.powerText.caption:find("Mana"))
assert(first.value.caption:find("813") and first.value.caption:find("81%%"))
assert(first.effects[1].bad and not first.effects[2].bad and first.effects[2].note.caption=="3")
assert(first.effects[1].w==18 and first.limit==4)
press(1);assert(party.hidden and not raid.hidden and not raid.cells[40].hidden)
press(1);assert(not group.hidden and not group.previewBadge.hidden)
tab("Colors");press(10);assert(EchoLedgerMeter.tabs[1].label.caption:find("|cff76ebce") and EchoLedgerMenuTile12.title.caption:find("|cff76ebce"))
press(2);press(6);assert(e.rows[1].value.label.caption:find("Custom"))
click(e.cancel);assert(EchoLedgerFights.meter.hud.grade==1)
cmd("ui")
local bag=EchoLedgerMenuTile12
bag.scripts.OnMouseDown(bag);bag.scripts.OnMouseUp(bag,"LeftButton")
assert(e.rows[1].value.label.caption:find("Inventory"))
local old=bag.scale
press(2);press(4);assert(bag.scale>old and not bag.icon.hidden and EchoLedgerMenuTile1.icon.hidden)
click(e.looks);press(2);assert(bag.lookLayer and not bag.lookLayer.hidden)
click(e.cancel);assert(bag.scale==old)
p=2;step()
local leaves=0
function LeaveParty()leaves=leaves+1 end
cmd("party");assert(group.leave:IsShown())
click(group.leave);assert(leaves==1 and group.hidden)
cmd("party");p=0;click(group.leave);assert(leaves==1)
cmd("party");p=2;step()
assert(party.leave:IsShown() and group.hidden)
click(party.leave);assert(leaves==2 and group.hidden)
r=3;click(party.leave);assert(leaves==2);r=0
cmd("ui");click(party.leave);assert(leaves==2);click(e.cancel)
assert(not party.hidden and party.cells[4].hidden and not party.cells[3].hidden)
assert(party.cells[2].hit.unit=="party1" and party.cells[2].hit.type1=="target")
do
 local buff,debuff=UnitBuff,UnitDebuff
 function UnitBuff(u,i)if u=="party1" and i==1 then return "Ward",nil,"ward",2,nil,30,now+15 end end
 function UnitDebuff(u,i)if u=="party1" and i==1 then return "Curse",nil,"curse",1,nil,10,now+5 end end
 events.scripts.OnEvent(nil,"UNIT_AURA","party1");step()
 local effects=party.cells[2].effects
 assert(effects[1].title=="Curse" and effects[2].title=="Ward" and effects[2].note.caption=="2")
 UnitBuff,UnitDebuff=buff,debuff
 events.scripts.OnEvent(nil,"UNIT_AURA","party1");step()
 assert(effects[1].title~="Curse" and effects[2].title~="Ward")
end
assert(party.cells[2].hit.state:find("group:party,@party1,exists",1,true))
local prevCombat=InCombatLockdown
function InCombatLockdown()return true end
r=12;step()
assert(not raid.hidden and party.hidden and raid.cells[13].hidden)
assert(raid.cells[3].value.caption=="Offline" and raid.cells[4].value.caption=="Dead")
assert(not raid.cells[2].mark.hidden and raid.cells[1].mark.hidden)
InCombatLockdown=prevCombat
cmd("raid");assert(group.pages.caption=="1 / 3");click(group.controls[12]);assert(group.pages.caption=="2 / 3")
click(group.leave);assert(leaves==3 and group.hidden)
LeaveParty=nil;p=0;r=0;step()
assert(raid.hidden)
function GetContainerNumSlots(b)return b==0 and 3 or 0 end
function GetContainerItemInfo(b,i)return "icon",1,false,1,nil,nil,i==1 and "item:99" or "item:88" end
function GetContainerItemLink(b,i)return i==1 and "item:99" or "item:88" end
function GetItemInfo(l)return l,l,1,1,nil,"Consumable",l=="item:99" and "Food & Drink" or "Potion" end
local bag=EchoLedgerInventory
if not bag:IsShown() then cmd("bags") end
event("BAG_UPDATE")
do
 local m=EchoLedgerMeter
 click(bag.help)
 local g=bag.guide
 assert(g.page==1 and not g.hidden and g.rows[2][2].caption:find("Remove this item"))
 click(g.tabs[2]);assert(g.page==2 and g.rows[2][2].caption:find("newest"))
 assert(not m.help and not e.help);click(g.tabs[3]);assert(g.page==3)
 click(g.tabs[4]);assert(g.page==4 and g.rows[1][1].caption:find("/ledger"))
 click(g.close);assert(g.hidden)

 for _,b in ipairs({bag.help,bag.clear,bag.close,bag.zoomIn,bag.zoomOut,m.down,m.up}) do
  assert(b.glyph and b.glyph.uv and b.glyph.tint)
 end
end
local slots=bag.itemFrame.items
function IsShiftKeyDown()return false end
do
 local m=EchoLedgerMeter
 local function right(b)b.scripts.OnClick(b,"RightButton") end
 local oldScale=bag.scale
 right(bag.reset)
 local slider=assert(EchoLedgerScaleSlider)
 assert(slider.owner==bag.reset and not slider.hidden)
 click(slider.plus);assert(bag.scale>oldScale)
 click(slider.minus);assert(bag.scale==oldScale)
 right(m.size);assert(slider.owner==m.size)
 click(slider.close)
 cmd("ui")
 for _,f in ipairs({EchoLedger_player,EchoLedger_target,EchoLedgerStats,EchoLedger_chat,EchoLedger_quests,EchoLedger_bar1,EchoLedger_totem1,EchoLedgerMenuTile12,EchoLedger_raid,EchoLedger_progress,EchoLedger_map,EchoLedger_run,e}) do
  assert(f.scaleHandle and not f.scaleHandle.hidden)
 end
 local h=EchoLedger_player.scaleHandle
 local original=EchoLedger_player.scale
 click(h);assert(slider.owner==h)
 click(slider.editValue);slider.entry:SetText("103");slider.entry.scripts.OnEnterPressed(slider.entry)
 assert(EchoLedger_player.scale==1.03)
 click(slider.plus);assert(EchoLedger_player.scale==1.04)
 click(e.undo);click(e.undo);assert(EchoLedger_player.scale==original)
 if slider.hidden then click(h) end
 local t=slider.track
 function t:GetLeft()return 200 end
 function t:GetEffectiveScale()return 1 end
 local x=200+t.w*.2
 function GetCursorPosition()return x,0 end
 t.scripts.OnMouseDown(t,"LeftButton")
 assert(EchoLedger_player.scale==.72)
 x=200+t.w*.7;slider.scripts.OnUpdate(slider,.1)
 t.scripts.OnMouseUp(t,"LeftButton")
 assert(EchoLedger_player.scale==1.27)
 click(e.undo);assert(EchoLedger_player.scale==original)
 GetCursorPosition=nil
 local tile=EchoLedgerMenuTile12
 local other=EchoLedgerMenuTile1.scale
 local old=tile.scale
 tile.scaleHandle.scripts.OnMouseWheel(tile.scaleHandle,1)
 assert(tile.scale>old and EchoLedgerMenuTile1.scale==other)
 click(e.cancel)
 assert(slider.hidden and h.hidden and tile.scaleHandle.hidden and tile.scale==old)
 cmd("unlock");assert(h.hidden);cmd("lock")
 cmd("ui");click(tile.scaleHandle);click(slider.plus);click(e.apply)
 assert(tile.hit.scale==tile.scale and tile.scale>old and tile.scaleHandle.hidden)
end
click(bag.tabs[1]);assert(not slots[1].hidden and not slots[2].hidden and bag.tabs[1].label.caption:find("Main"))
assert(bag.tabs[8].label.caption:find("Aff") and bag.tabs[9] and bag.tabs[10] and not bag.tabs[11])
local function togglePins()
 if bag.pinning then click(bag.pins.done) else cmd("pins") end
end
togglePins();click(slots[1].guard);togglePins()
click(bag.tabs[7]);assert(not slots[1].hidden and slots[2].hidden)
togglePins();click(slots[2].guard);assert(slots[2].favorite and slots[3].favorite)
togglePins();event("MERCHANT_SHOW")
assert(not slots[1].guard.hidden and not slots[3].guard.hidden)
click(slots[1].guard);assert(slots[1].favorite)
event("MERCHANT_CLOSED");assert(slots[1].guard.hidden)
togglePins();click(slots[1].guard);togglePins();assert(not slots[1].favorite)
do
 local info,link=GetContainerItemInfo,GetContainerItemLink
 local ids={99,88,88}
 function GetContainerItemLink(b,i)return ids[i] and "item:"..ids[i] end
 function GetContainerItemInfo(b,i)
  if ids[i] then return "icon",1,false,1,nil,nil,GetContainerItemLink(b,i) end
 end
 local function pin(i,mouse)slots[i].guard.scripts.OnClick(slots[i].guard,mouse)end
 togglePins();pin(2,"RightButton")
 assert(slots[2].favorite and slots[3].favorite)
 ids={nil,nil,nil};event("BAG_UPDATE")
 ids={101,99,88};event("BAG_UPDATE")
 assert(not slots[1].favorite and not slots[2].favorite and slots[3].favorite)
 pin(1,"LeftButton");assert(slots[1].favorite)
 function IsShiftKeyDown()return true end
 pin(1,"LeftButton");assert(not slots[1].favorite)
 pin(1,"RightButton");assert(not slots[1].favorite and slots[3].favorite)
 function IsShiftKeyDown()return false end
 ids={99,88,88};event("BAG_UPDATE")
 assert(slots[2].favorite and slots[3].favorite)
 togglePins();assert(slots[2].hidden and not slots[1].hidden)
 click(bag.tabs[7]);assert(not slots[2].hidden and slots[1].hidden)
 togglePins();pin(2,"LeftButton");togglePins()
 assert(not slots[2].hidden and not slots[3].hidden)
 GetContainerItemInfo=info;GetContainerItemLink=link
end
cmd("bags")
BuffFrame=CreateFrame("Frame")
for _,name in ipairs({"BuffButton1","BuffButton2","DebuffButton1","DebuffButton2"}) do
 local b=CreateFrame("Button",name);b:SetSize(30,30)
 function b:GetPoint()return unpack(self.pt or {}) end
 function b:GetNumPoints()return self.pt and 1 or 0 end
 function b:SetPoint(...)self.pt={...} end
end
event("UNIT_AURA")
assert(BuffButton2.pt[4]>BuffButton1.pt[4] and DebuffButton2.pt[4]>DebuffButton1.pt[4])
cmd("ui");tab("Buffs");press(12)
assert(BuffButton2.pt[4]>BuffButton1.pt[4] and DebuffButton2.pt[4]<DebuffButton1.pt[4])
click(e.cancel)
local owned={vendor=true}
ProjectEbonhold={ToolbeltService={GetState=function()return {owned=owned}end}}
ProjectEbonholdToolbeltMenu=CreateFrame("Frame")
local vendor=CreateFrame("Button","ProjectEbonholdToolbeltMenuPeddler")
function vendor:GetScript(k)return self.scripts[k] end
function vendor:Click()self.used=true end
local body,picked
function GetCursorInfo()end
function GetNumMacros()return 0,body and 1 or 0 end
function GetMacroInfo(i)return "Vendor",1,body end
function GetNumMacroIcons()return 0 end
function CreateMacro(n,icon,msg,ch)assert(not body and ch==1);body=msg;return 37 end
function PickupMacro(i)picked=i end
cmd("tools");vendor.scripts.OnDragStart()
assert(picked==37 and body=="/ledger tool peddler")
picked=nil;vendor.scripts.OnDragStart();assert(picked==37)
cmd("tool peddler");assert(vendor.used)
vendor.used=false;owned.vendor=false;cmd("tool peddler");assert(not vendor.used)
do
 local sorts=0
 function DragonUI.SortPlayerBags()sorts=sorts+1 end
 if bag:IsShown() then cmd("bags") end
 cmd("bags");assert(sorts==1)
 click(bag.settings)
 local panel=EchoLedgerBagSettings
 assert(panel:IsShown() and e.hidden and bag:IsShown())
 local inv=EchoLedgerFights.meter.hud.inventory
 local size=inv.size
 click(panel.rows.size);assert(inv.size==size+1)
 panel.rows.size.scripts.OnClick(panel.rows.size,"RightButton");assert(inv.size==size)
 local scale=inv.scale
 click(panel.rows.scale);assert(inv.scale==scale+5)
 panel.rows.scale.scripts.OnClick(panel.rows.scale,"RightButton");assert(inv.scale==scale)
 click(bag.settings);assert(panel.hidden and sorts==1)
 bag.organize.scripts.OnClick(bag.organize,"RightButton")
 cmd("bags");cmd("bags");assert(sorts==1)
 click(bag.organize);assert(sorts==2)
 event("MERCHANT_SHOW");click(bag.organize);assert(sorts==2);event("MERCHANT_CLOSED")
 local content={{88,2},{99,3}}
 function GetContainerItemInfo(b,i)
  local it=content[i]
  if it then return "icon",it[2],false,1,nil,nil,"item:"..it[1] end
 end
 event("BAG_UPDATE")
 bag.sort.scripts.OnClick(bag.sort,"RightButton")
 assert(bag.sort.label.caption:find("Newest"))
 local state=EchoLedgerFights.meter.bagHistory
 local seq=state.seq
 content={{99,1},{99,2},{88,2}}
 event("BAG_UPDATE");assert(state.seq==seq)
 for _,slot in pairs(bag.itemFrame.items) do
  function slot:SetPoint(_,_,_,x,y) self.bx=x;self.by=y end
 end
 content[3][2]=3;event("BAG_UPDATE")
 assert(state.rank[88]==seq+1 and state.rank[88]>state.rank[99])
 assert(slots[3].bx<slots[1].bx or slots[3].by>slots[1].by)
 cmd("bags");content[1][2]=2;event("BAG_UPDATE");assert(state.rank[99]>state.rank[88])
 click(EchoLedgerMeter.settings);assert(EchoLedgerMeterSettings:IsShown() and e.hidden)
 click(EchoLedgerMeter.settings);assert(EchoLedgerMeterSettings.hidden)
end
do
 local playerLevel=UnitLevel
 function UnitLevel(u) return u=="target" and 21 or 17 end
 function UnitClassification()return "elite" end
 function UnitBuff(u,i)if i==1 then return "Barrier",nil,"shield",2,nil,60,GetTime()+30 end end
 function UnitDebuff(u,i)if i==1 then return "Weakened",nil,"flame",1,nil,30,GetTime()+12,"player" end end
 function UnitResistance(u,i)return 0,i==2 and -10 or 0 end
 now=now+1;step()
 local plate=EchoLedger_plates
 local target=EchoLedger_target
 assert(not plate.hidden and plate.info.hidden)
 assert(target.badge.caption:find("Lv 21") and target.badge.caption:find("+4",1,true))
 assert(not target.name.caption:find("Lv 21"))
 assert(not plate.benefits[1].hidden and not plate.slots[1].hidden)
 assert(plate.weak.caption:find("Weak: Fire"))
 function UnitResistance()return 0,0 end
 now=now+2;step();assert(plate.weak.hidden)
 UnitLevel=playerLevel
end
do
 local anchor=CreateFrame("Frame")
 DragonUI_Buff=anchor
 function anchor:GetEffectiveScale()return 1 end
 function anchor:GetRight()return 1100 end
 function anchor:GetTop()return 750 end
 function anchor:GetPoint()return "TOPRIGHT",UIParent,"TOPLEFT",1100,-342 end
 function anchor:GetNumPoints()return 1 end
 for i=3,24 do
  local b=CreateFrame("Button","BuffButton"..i);b:SetSize(30,30)
  b.GetPoint=BuffButton1.GetPoint;b.GetNumPoints=BuffButton1.GetNumPoints;b.SetPoint=BuffButton1.SetPoint
 end
 cmd("ui");tab("Buffs")
 local box=EchoLedgerBuffMover
 function box:StartSizing(dir)self.direction=dir end
 box.edges.BOTTOMRIGHT.scripts.OnMouseDown(nil,"LeftButton")
 box:SetSize(110,90)
 box.edges.BOTTOMRIGHT.scripts.OnMouseUp(nil,"LeftButton")
 assert(box.w==110 and box.h==90)
 for i=1,24 do
  local b=_G["BuffButton"..i]
  assert(b.pt[4]*b.scale<=0 and (-b.pt[4]+30)*b.scale<=110.001)
  assert((-b.pt[5]+30)*b.scale<=90.001)
 end
 assert(BuffButton24.pt[5]<BuffButton1.pt[5] and BuffButton24.scale<1)
 click(e.cancel)
end
do
 local fixes={}
 function GetNumMacros()return 0,3 end
 function GetMacroInfo(i)
  if i==37 then return "Auction","INV_Misc_QuestionMark","/ledger tool auction" end
  if i==38 then return "Call Board","INV_Misc_QuestionMark","/ledger tool callboard" end
  return "Private","INV_Misc_QuestionMark","/say untouched"
 end
 function GetNumMacroIcons()return 3 end
 function GetMacroIconInfo(i)return ({"INV_Misc_QuestionMark","INV_Misc_Coin_01","Interface/Icons/INV_Misc_Note_02.blp"})[i] end
 function EditMacro(i,name,icon,body)fixes[i]=icon end
 driver.scripts.OnUpdate(driver,.55)
 assert(fixes[37]==2 and fixes[38]==3 and not fixes[39])
end
do
 local start=now
 local cast=UnitCastingInfo
 function UnitCastingInfo(u)
  if u=="player" then return "Lightning Bolt",nil,nil,"lightning",start*1000,(start+2)*1000 end
 end
 local hud=EchoLedgerFights.meter.hud
 hud.alerts.hidden=false
 cmd("clean")
 local slot=EchoLedger_alerts.slots[1]
 assert(slot.time.caption=="2.0" and slot.note.caption=="C")
 now=start+.8;step()
 assert(slot.time.caption=="1.2" and EchoLedger_player.values[3].caption=="Lightning Bolt 1.2s")
 local height=EchoLedger_player.h
 assert(height==60 and EchoLedger_player.name.hidden)
 now=start+2;step()
 assert(EchoLedger_player.cast.hidden and (slot.hidden or slot.castLine.hidden))
 assert(height==EchoLedger_player.h and not EchoLedger_player.name.hidden)
 UnitCastingInfo=cast
 assert(bag.settings.glyph.uv[1]==0 and EchoLedgerMeter.settings.glyph.uv[2]==.25)
end
do
 local stamp=0
 function debugprofilestop()stamp=stamp+6;return stamp end
 local scans,priorCombat=0,UnitAffectingCombat
 function UnitAffectingCombat()return true end
 function UpdateAddOnMemoryUsage()scans=scans+1 end
 function GetAddOnMemoryUsage(n)assert(n=="EchoLedger");return 321 end
 events.scripts.OnEvent(nil,"PLAYER_REGEN_DISABLED")
 driver.scripts.OnUpdate(driver,.016)
 driver.scripts.OnUpdate(driver,.07)
 cmd("perf")
 local s=EchoLedgerArchive().perfSample
 assert(scans==0 and not s.initialKB and not s.finalKB and s.slow==1 and s.overlap==1 and s.longest==6)
 function UnitAffectingCombat()return false end
 cmd("perf");driver.scripts.OnUpdate(driver,.016);driver.scripts.OnUpdate(driver,.07);cmd("perf")
 s=EchoLedgerArchive().perfSample
 assert(scans==2 and s.initialKB==321 and s.finalKB==321)
 UnitAffectingCombat=priorCombat
 cmd("perf last")
 debugprofilestop=nil
end
cmd("restore")
""")
print("Home, colors, independent menu buttons, roster changes, favorites, merchant guard, aura growth and Toolbelt macros passed.")
