from test_customization import vm

vm.execute("""
local events
for _,f in ipairs(frames) do
 if f.scripts.OnEvent and not f.scripts.OnUpdate then events=f end
end
local cmd=SlashCmdList.ECHOLEDGERPANEL
local m,s=EchoLedgerMeter,EchoLedgerStats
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
local moves=0
DragonUI.EditorMode={
 IsActive=function(self)return self.active end,
 ShowMovers=function(self)self.active=true end,
 HideMovers=function(self)self.active=false end
}
local function drag(f,handle)
 function f:StartMoving()moves=moves+1 end
 handle.scripts.OnDragStart()
 handle.scripts.OnDragStop()
end
drag(m,m.head);assert(moves==0)
click(s.padlock);assert(s.padlock.label.caption:find("Lock"))
assert(DragonUI.EditorMode.active)
drag(m,m.head);drag(EchoLedger_player,EchoLedger_player.handle)
assert(moves==2)
click(s.padlock);drag(s,s.head);assert(moves==2 and EchoLedger_player.handle.hidden)
assert(not DragonUI.EditorMode.active)
local combat=false
function InCombatLockdown()return combat end
cmd("unlock");combat=true
events.scripts.OnEvent(nil,"PLAYER_REGEN_DISABLED")
assert(s.padlock.label.caption:find("Unlock"))
combat=false;events.scripts.OnEvent(nil,"PLAYER_REGEN_ENABLED")
assert(not DragonUI.EditorMode.active)
PlayerFrame={parent=UIParent,GetParent=function(f)return f.parent end,
 SetParent=function(f,p)assert(not combat);f.parent=p end}
ChatFrame1=CreateFrame("Frame")
function ChatFrame1:IsShown()return not self.hidden end
function ChatFrame1:GetFont()return "native",12,"" end
function ChatFrame1:GetFading()return false end
function ChatFrame1:SetFading(v)self.fade=v end
function ChatFrame1:AddMessage(msg,...)if self.relay then self:relay(msg,...) end end
function ChatFrame1:GetAlpha()return self.alpha or 1 end
function ChatFrame1:SetAlpha(n)self.alpha=n end
function hooksecurefunc(obj,k,fn)assert(k=="AddMessage");obj.relay=fn end
function GetNumFriends()return 1 end
function GetFriendInfo()return "Kora" end
function GetNumGuildMembers()return 1 end
function GetGuildRosterInfo()return "Talun" end
events.scripts.OnEvent(nil,"FRIENDLIST_UPDATE")
local createChat=CreateFrame
function CreateFrame(k,n,p,t)
 local f=createChat(k,n,p,t)
 function f:IsShown()return not self.hidden end
 if n=="EchoLedger_chat" then
  function f:CreateFontString()
   local v=createChat("Frame")
   function v:GetStringWidth()return 52 end
   function v:GetStringHeight()return 15 end
   function v:SetWordWrap() end
   function v:SetText(s)self.caption=s end
   return v
  end
 end
 if k=="ScrollingMessageFrame" then
  function f:CreateFontString()
   local v=createChat("Frame")
   function v:SetFont(path,size,outline)self.outline=outline;return true end
   return v
  end
  function f:Clear()self.msg=nil end
  function f:SetFading() end
  function f:SetMaxLines() end
  function f:SetFont(path,size,outline)self.outline=outline;return true end
  function f:AddMessage(s)self.msg=s end
 end
 return f
end
local input=CreateFrame("EditBox","ChatFrame1EditBox")
ChatFrame1.editBox=input
input.chatFrame=ChatFrame1
input.parent=ChatFrame1
function input:GetParent()return self.parent end
function input:SetParent(parent)self.parent=parent end
function input:GetEffectiveAlpha()
 if self.parent==UIParent then return self:GetAlpha() end
 return self:GetAlpha()*self.parent:GetAlpha()
end
function input:IsVisible()return self:IsShown() and (self.parent==UIParent or self.parent:IsShown()) end
function ChatEdit_GetActiveWindow()return ACTIVE_CHAT_EDIT_BOX end
function ChatFrame_OpenChat(_,frame)
 ACTIVE_CHAT_EDIT_BOX=frame.editBox
 ACTIVE_CHAT_EDIT_BOX:Show()
end
input:Hide()
input.anchor=ChatFrame1
function input:GetAlpha()return self.alpha or .3 end
function input:SetAlpha(a)self.alpha=a end
function input:GetFrameStrata()return "DIALOG" end
function input:GetFont()return "default",12,"" end
function input:GetTextColor()return unpack(self.color or {.1,.1,.1,0}) end
function input:SetTextColor(...)self.color={...} end
function input:GetNumPoints()return 1 end
function input:GetPoint()return "TOPLEFT",self.anchor,"BOTTOMLEFT",0,0 end
function input:SetPoint(_,anchor)self.anchor=anchor end
cmd("ui");tab("Original UI");press(3)
assert(PlayerFrame.parent.hidden)
tab("Chat");press(1)
ChatFrame1:Hide()
ChatFrame_OpenChat("",ChatFrame1)
input:SetAlpha(0);input:SetTextColor(0,0,0,0)
ChatFrame1:AddMessage("|Hchannel:CHANNEL:6|h[6. world]|h |Hplayer:Kora:2|h[Kora]|h: hello")
local live
for _,f in ipairs(frames) do if f.scripts.OnUpdate and f.scripts.OnEvent then live=f end end
live.scripts.OnUpdate(live,.2)
local chat=EchoLedger_chat
assert(not chat.hidden and ChatFrame1.alpha==0)
local row=chat.rows[1]
assert(input.anchor==chat.entry and input.alpha==1 and input.color[4]==1 and chat.prompt.hidden)
assert(input:IsVisible() and input:GetEffectiveAlpha()==1 and input:GetParent()==UIParent)
assert(input.chatFrame==ChatFrame1 and row[2]==nil and row[1].outline=="")
assert(row[1].msg:find(": hello",1,true))
local friend=assert(row[1].msg:match("(|c%x%x%x%x%x%x%x%x)|Hplayer:"))
local _,copies=row[1].msg:gsub("%[Kora%]","")
assert(copies==1)
do
 local options,whisper,invited,friendName,more
 function EasyMenu(list)options=list end
 function CloseDropDownMenus()end
 function ChatFrame_SendTell(n)whisper=n end
 function InviteUnit(n)invited=n end
 function AddFriend(n)friendName=n end
 function FriendsFrame_ShowDropdown(n,_,line)more=n..line end
 local sender=assert(row[1].sender)
 assert(not sender.hidden and sender.w>0 and sender.author=="Kora")
 sender.scripts.OnClick(sender,"LeftButton")
 assert(options[1].text=="Kora")
 options=nil;sender.scripts.OnClick(sender,"RightButton")
 assert(options[1].text=="Kora")
 row[1].scripts.OnHyperlinkClick(row[1],"player:Kora:2","[Kora]","LeftButton")
 assert(options[1].text=="Kora" and not whisper and not invited and not friendName)
 options[2].func();options[3].func();options[4].func();options[5].func()
 assert(whisper=="Kora" and invited=="Kora" and friendName=="Kora" and more=="Kora2")
 row[1].scripts.OnHyperlinkClick(row[1],"player:Talun","[Talun]","RightButton")
 assert(options[1].text=="Talun")
end
input:SetParent(ChatFrame1)
assert(not input:IsVisible() and input:GetEffectiveAlpha()==0)
live.scripts.OnUpdate(live,.2)
assert(input:IsVisible() and input:GetEffectiveAlpha()==1)
ChatFrame1:Show()
ChatFrame1:AddMessage([=[|TInterface\\AddOns\\ProjectEbonhold\\assets\\ranks\\pvprank02:15:15:0:-3|t |Hplayer:Talun|h[Talun]|h: |Hitem:1|h[Test]|h |Tother:16|t]=])
live.scripts.OnUpdate(live,.2)
assert(ChatFrame1.hidden and input:IsVisible())
assert(not row[1].msg:find("pvprank") and row[1].msg:find("|Tother:16|t",1,true))
assert(row[1].msg:sub(1,10)~=friend and row[1].msg:find("|Hitem:1",1,true))
local clicked,previewed,inserted,shift
function ChatFrame_OnHyperlinkShow(_,link)clicked=link end
function IsModifiedClick()return shift end
function ChatEdit_InsertLink(value)inserted=value;return true end
local oldTooltip=GameTooltip
GameTooltip={SetOwner=function()end,SetHyperlink=function(_,link)previewed=link end,Show=function()end}
assert(row[2].label.caption:find("Test"))
row[2].scripts.OnEnter(row[2]);click(row[2])
assert(previewed=="|Hitem:1|h[Test]|h" and clicked=="item:1")
row[2].scripts.OnLeave(row[2])
row[1].scripts.OnHyperlinkEnter(row[1],"item:1")
row[1].scripts.OnHyperlinkClick(row[1],"item:1","|Hitem:1|h[Test]|h","LeftButton")
shift=true
row[1].scripts.OnHyperlinkClick(row[1],"item:1","|Hitem:1|h[Test]|h","LeftButton")
assert(previewed=="item:1" and clicked=="item:1" and inserted=="|Hitem:1|h[Test]|h")
row[1].scripts.OnHyperlinkLeave(row[1])
do
 local oldInfo,prevTime=GetItemInfo,now
 local loaded=false
 function GetItemInfo()if loaded then return "Test","|Hitem:1|h[Test]|h" end end
 function GameTooltip:NumLines()return loaded and 5 or 0 end
 function GameTooltip:SetText(s)self.pending=s end
 function GameTooltip:AddLine()end
 row[2].scripts.OnEnter(row[2])
 assert(GameTooltip.pending=="[Test]")
 previewed=nil;loaded=true;now=now+.3
 live.scripts.OnUpdate(live,.3)
 assert(previewed=="|Hitem:1|h[Test]|h")
 row[2].scripts.OnLeave(row[2])
 GetItemInfo=oldInfo;now=prevTime
end
GameTooltip=oldTooltip
ChatFrame1:AddMessage("|Hplayer:Kora|h[Kora]|h: hello again")
live.scripts.OnUpdate(live,.2)
assert(row[1].msg:sub(1,10)==friend and row[1].outline=="")
click(chat.filters[2]);live.scripts.OnUpdate(live,.2)
assert(row[1].msg:find("|Hchannel:CHANNEL:6|h[W6]|h",1,true))
ChatFrame1:AddMessage("[6. World] [Torment X] |Hplayer:Kora:2|h[Kora]|h: Torment X is hard")
live.scripts.OnUpdate(live,.2)
assert(row[1].msg:find("[TX]",1,true) and row[1].msg:find(": Torment X is hard",1,true))
press(3);assert(row[1].msg:find("[6. World]",1,true) and row[1].msg:find("[Torment X]",1,true))
press(3)
ChatFrame1:AddMessage("[6. World] |Hplayer:Kora:2|h[Kora]|h: |cffff0000[Torment IV]|r hello")
live.scripts.OnUpdate(live,.2)
assert(row[1].msg:find("[TIV]",1,true))
ChatFrame1:AddMessage("[6. World] [Torment X] |cffff0000[Leia]|r: hello")
live.scripts.OnUpdate(live,.2)
assert(row[1].sender.author=="Leia" and not row[1].sender.hidden)
ChatFrame1:AddMessage("[6. World] System notice")
live.scripts.OnUpdate(live,.2)
assert(row[1].sender.hidden)
click(chat.filters[4]);live.scripts.OnUpdate(live,.2)
assert(row[1].msg:find("Talun",1,true))
local redraws,add=0,row[1].AddMessage
row[1].AddMessage=function(self,...)redraws=redraws+1;return add(self,...) end
for i=1,36 do ChatFrame1:AddMessage("other "..i) end
live.scripts.OnUpdate(live,.2);assert(redraws==0)
row[1].AddMessage=add
chat.scripts.OnMouseWheel(chat,1);live.scripts.OnUpdate(live,.2)
assert(not row[1].hidden and row[1].msg:find("Talun",1,true))
for i=1,25 do ChatFrame1:AddMessage("|Hplayer:Talun|h[Talun]|h: guild "..i) end
chat.scripts.OnMouseWheel(chat,1);live.scripts.OnUpdate(live,.2)
assert(row[1].msg:find("guild 23",1,true))
ChatFrame1:AddMessage("another channel");live.scripts.OnUpdate(live,.2)
assert(row[1].msg:find("guild 23",1,true))
chat.scripts.OnMouseWheel(chat,100);live.scripts.OnUpdate(live,.2)
assert(not row[1].hidden and row[1].msg:find("Talun",1,true))
chat.scripts.OnMouseWheel(chat,-100);live.scripts.OnUpdate(live,.2)
assert(row[1].msg:find("guild 25",1,true))
click(chat.filters[1])
ACTIVE_CHAT_EDIT_BOX=nil
input:SetAlpha(.35)
live.scripts.OnUpdate(live,.2)
assert(not chat.prompt.hidden)
click(e.cancel)
assert(input.anchor==ChatFrame1 and input.alpha==.3 and input:GetParent()==ChatFrame1)
assert(PlayerFrame.parent==UIParent and ChatFrame1.alpha==1 and chat.hidden)
assert(not ChatFrame1.hidden)
ChatFrame1:Show()
cmd("clean");assert(PlayerFrame.parent.hidden)
combat=true;cmd("restore");assert(PlayerFrame.parent.hidden)
combat=false;events.scripts.OnEvent(nil,"PLAYER_REGEN_ENABLED")
assert(PlayerFrame.parent==UIParent)
function IsSpellKnown(id)return id==3599 end
function GetBindingAction(k)return k=="SHIFT-1" and "taken" or "" end
local assigned
function SetOverrideBindingClick(_,_,key,name)assigned=key end
function ClearOverrideBindings()assigned=nil end
local old=CreateFrame
function CreateFrame(k,n,p,t)
 local f=old(k,n,p,t)
 function f:GetName()return n end
 return f
end
function GetTotemInfo(i)return i==1,"Spell3599",now-3,60,"fire" end
function GetSpellCooldown()return now-2,10 end
events.scripts.OnEvent(nil,"SPELLS_CHANGED")
cmd("ui");tab("Totems");press(2);press(6);click(e.apply)
for _,f in ipairs(frames) do
 if f.scripts.OnUpdate and f.scripts.OnEvent and f~=events then driver=f end
end
driver.scripts.OnUpdate(driver,.5)
local t=EchoLedger_totem1
assert(t.slots[1].time.caption=="|cffffac578" and not t.life.hidden and not t.wait.hidden)
assert(EchoLedgerTotemKey1.spell=="Spell3599" and assigned=="SHIFT-2")
function GetSpellCooldown()return 0,0 end
driver.scripts.OnUpdate(driver,.5)
assert(t.slots[1].time.caption=="" and not t.life.hidden and not t.slots[1].readyEdge.hidden)
do
 local n=now
 cmd("ui");tab("Cooldowns")
 local demo=e.cooldownDemo
 assert(not demo.hidden)
 demo.scripts.OnShow();demo.scripts.OnUpdate()
 press(1);press(2);press(4);press(5);press(6)
 now=n+3.1;demo.scripts.OnUpdate()
 assert(not demo.sample.readyEdge.hidden)
 press(3);demo.scripts.OnUpdate();assert(demo.sample.readyEdge.hidden)
 press(7);assert(e.rows[1].value.label.caption=="Linear")
 press(3);click(e.cancel);assert(EchoLedgerFights.meter.hud.cooldownFx.glow)
 local oldBuff=UnitBuff
 local icon=EchoLedger_alerts.slots[1].icon
 function icon:SetTexture(v) self.path=v end
 function UnitBuff(u,i)if i==1 then return "Aura",nil,"INV_Misc_QuestionMark",1,nil,15,now+5,nil,nil,nil,324 end end
 driver.scripts.OnUpdate(driver,.55);assert(icon.path=="testicon")
 function UnitBuff(u,i)if i==1 then return "Aura",nil,"new-art",1,nil,15,now+5,nil,nil,nil,324 end end
 driver.scripts.OnUpdate(driver,.55);assert(icon.path=="new-art")
 now=n;UnitBuff=oldBuff
end
cmd("unlock");drag(t,t.handle);cmd("lock");assert(moves==3)
cmd("ui");tab("Character")
for i=1,9 do press(4) end
for i=1,4 do press(5) end
click(e.cancel)
GameMenuFrame=CreateFrame("Frame")
GameMenuFrame:SetHeight(300)
GameMenuButtonEditMode=CreateFrame("Button")
local previous=CreateFrame("Button")
function GameMenuButtonEditMode:GetPoint()return "TOP",previous,"BOTTOM",0,-1 end
function GameMenuButtonEditMode:SetPoint(_,rel)self.above=rel end
function HideUIPanel(menu)menu:Hide() end
local createMenu=CreateFrame
function CreateFrame(k,n,p,t)
 local f=createMenu(k,n,p,t)
 if t=="GameMenuButtonTemplate" then f:SetHeight(20) end
 return f
end
events.scripts.OnEvent(nil,"PLAYER_REGEN_ENABLED")
events.scripts.OnEvent(nil,"PLAYER_REGEN_ENABLED")
assert(GameMenuFrame.h==321 and GameMenuButtonEditMode.above==EchoLedgerMenuButton)
combat=true;click(EchoLedgerMenuButton);assert(not e.hidden and GameMenuFrame.hidden)
tab("Buffs");assert(not e.hidden)
click(e.cancel);GameMenuFrame:Show()
combat=false;click(EchoLedgerMenuButton);assert(not e.hidden and GameMenuFrame.hidden)
GameMenuFrame:Show();click(EchoLedgerMenuButton);assert(not e.hidden and GameMenuFrame.hidden)
click(e.cancel)
local skins={}
local base=CreateFrame
function CreateFrame(k,n,p,t)
 local f=base(k,n,p,t)
 if p and p.skinTest then
  skins[p]=f
  if p==BuffButton1 then
   local create=f.CreateFontString;f.captions={}
   function f:CreateFontString(...)
    local label=create(self,...);table.insert(self.captions,label);return label
   end
  end
 end
 return f
end
for _,name in ipairs({"ActionButton1","MultiBarRightButton1","Minimap","MainMenuBarBackpackButton","MultiCastSlotButton1","PetActionButton1","ShapeshiftButton1","BuffButton1","ProjectEbonholdTrialHUD"}) do
 local b=CreateFrame("Button",name)
 b:SetSize(32,32);b.skinTest=true
 function b:IsVisible()return true end
end
ActionButton1.action=1
local arrow=CreateFrame("Button")
arrow.parent=UIParent;arrow.toggle=true
function arrow:GetParent()return self.parent end
function arrow:SetParent(p)self.parent=p end
BuffFrame={GetPoint=function()return "TOPRIGHT",{toggleButton=arrow} end}
BuffButton1Duration=CreateFrame("Frame")
function BuffButton1Duration:GetAlpha()return self.alpha or 1 end
function BuffButton1Duration:SetAlpha(a)self.alpha=a end
local savedBuff=UnitBuff
function UnitBuff(u,i)if i==1 then return "Aura",nil,"art",3,nil,3600,GetTime()+3120 end end
function UnitXP()return 200 end
function UnitXPMax()return 500 end
function GetWatchedFactionInfo()return "City",1,100,500,200 end
function GetNumQuestWatches()return 5 end
function GetQuestIndexForWatch(i)return i end
function GetQuestLogTitle(i)return "Quest "..i,10 end
function GetNumQuestLeaderBoards()return 1 end
function GetQuestLogLeaderBoard()return "Defend",nil,true end
function GetContainerNumFreeSlots()return 4 end
function GetPlayerMapPosition()return .25,.45 end
cmd("ui");tab("Original UI");press(1)
assert(PlayerFrame.parent.hidden and not EchoLedger_progress.hidden)
assert(arrow.parent.hidden and BuffButton1Duration.alpha==0)
assert(skins[BuffButton1].captions[1].caption=="52m" and skins[BuffButton1].captions[2].caption=="3")
do
 local start=now
 tab("Vitals")
 local p=EchoLedger_player
 assert(p.cfg and not p.hidden)
 for i=1,8 do
  press(3);press(4)
  assert(p.previewBadge and not p.previewBadge.hidden)
  local full=p.hp.w
  now=now+1.3;driver.scripts.OnUpdate(driver,.15)
  assert(p.hp.w<full*.4)
  now=now+.2;driver.scripts.OnUpdate(driver,.03)
  now=now+5;driver.scripts.OnUpdate(driver,.2)
  assert(p.previewBadge.hidden)
 end
 press(2);press(3);press(3)
 assert(p.cfg and e.rows[3].value.label.caption:find("Segments"))
 press(2);assert(e.rows[3].value.label.caption:find("Classic"))
 press(1);press(3);press(4)
 assert(s.previewBadge and not s.previewBadge.hidden)
 now=now+2;driver.scripts.OnUpdate(driver,.5)
 assert(s.tiles[1].bar.w<s.tiles[1].span*.25)
 now=now+5;driver.scripts.OnUpdate(driver,.5);assert(s.previewBadge.hidden)
 now=start
end
do
 tab("Player");click(e.looks)
 assert(e.heading.caption:find("Looks") and e.rows[1].value.label.caption:find("Player"))
 for i=2,15 do
  press(2)
  local layer=EchoLedger_player.lookLayer
  assert(layer.spec.preset==i and not layer.hidden)
  driver.scripts.OnUpdate(driver,.04)
 end
 press(2);assert(EchoLedger_player.lookLayer.hidden)
 press(2);press(2);press(11)
 assert(EchoLedger_target.lookLayer.spec.preset==3)
 press(12)
 assert(EchoLedgerMeter.lookLayer.spec.preset==3 and EchoLedger_bar2.lookLayer.spec.preset==3)
 driver.scripts.OnUpdate(driver,.15)
 click(e.undo);assert(EchoLedgerMeter.lookLayer.hidden)
 click(e.looks);assert(e.heading.caption:find("Player"))
end
tab("Buffs");press(7);assert(arrow.parent==UIParent)
press(7);assert(arrow.parent.hidden)
tab("Quests");press(4);assert(EchoLedger_quests.w==284)
press(8);assert(EchoLedger_quests.lines[1].size==14)
press(12);assert(EchoLedger_quests.pages==1)
press(1);assert(EchoLedger_quests.hidden)
press(1);assert(not EchoLedger_quests.hidden)
tab("Clean panels");press(1);press(1);press(1)
click(e.cancel);assert(EchoLedger_progress.hidden and PlayerFrame.parent==UIParent)
assert(arrow.parent==UIParent and BuffButton1Duration.alpha==1)
assert(EchoLedgerFights.meter.hud.vitalFX.player[2].preset==1 and EchoLedger_player.lookLayer.hidden)
UnitBuff=savedBuff
function UIParent:GetWidth()return 1904 end
function UIParent:GetHeight()return 1092 end
function UIParent:GetEffectiveScale()return 1 end
local function geometry(f,x,top,w,h)
 function f:GetLeft()return x end
 function f:GetBottom()return 1092-top-h end
 function f:GetEffectiveScale()return 1 end
 function f:IsVisible()return not self.hidden end
 f:SetSize(w,h)
end
ProjectEbonholdPlayerRunFrame=CreateFrame("Frame")
geometry(ProjectEbonholdPlayerRunFrame,1580,262,220,130)
geometry(Minimap,1702,42,190,192)
geometry(MultiBarRightButton1,1833,383,35,35)
geometry(s,7,244,274,182)
geometry(m,7,7,408,228)
local hud=EchoLedgerFights.meter.hud
hud.bar1.hidden=false;hud.bar2.hidden=false
cmd("clean")
assert(not EchoLedger_bar1.hidden and not EchoLedger_bar2.hidden and EchoLedger_bar2.cfg.slot==61)
assert(EchoLedger_progress.dockX==7 and EchoLedger_progress.dockY==434)
assert(EchoLedger_quests.dockY>=404 and EchoLedger_quests.dockX+274<1833)
local old=GetWatchedFactionInfo
GetWatchedFactionInfo=nil;GetXPExhaustion=nil
cmd("clean");assert(EchoLedger_progress.h==27 and EchoLedger_progress.lines[2].hidden)
GetWatchedFactionInfo=old;cmd("clean")
assert(EchoLedger_progress.lines[1].caption:find("40%%"))
assert(EchoLedger_progress.lines[2].caption:find("25%%"))
do
 local f=EchoLedger_progress
 cmd("ui");tab("XP and rep")
 local x,y=100,100
 function GetCursorPosition()return x,y end
 function f:GetEffectiveScale()return 1 end
 local w,h=f.cfg.width,f.cfg.rowHeight
 assert(not f.grip.hidden)
 f.grip.scripts.OnMouseDown(f.grip,"LeftButton")
 x,y=160,86;f.grip.scripts.OnUpdate(f.grip);f.grip.scripts.OnMouseUp(f.grip)
 assert(f.w==w+60 and f.cfg.rowHeight==h+7 and f.cfg.dock==false)
 click(e.preview);assert(not f.rest.hidden)
 press(6);press(6);press(6);assert(f.lines[2].hidden)
 click(e.cancel);assert(f.cfg.width==w and f.cfg.rowHeight==h and f.grip.hidden)
 GetCursorPosition=nil
end
assert(EchoLedger_quests.pages==2 and EchoLedger_quests.lines[2].caption:find("Quest 1"))
do
 local oldLevel,oldCD,oldNow,oldRange,oldUse=UnitLevel,GetActionCooldown,now,IsActionInRange,IsUsableAction
 function UnitLevel()return 37 end
 function GetActionCooldown()return oldNow,4 end
 function IsUsableAction()return true,false end
 function IsActionInRange()return 0 end
 local icon=EchoLedger_bar1.slots[1].icon
 function icon:SetVertexColor(r,g,b)self.red=r;self.green=g end
 driver.scripts.OnUpdate(driver,.55)
 assert(s.title.caption:find("37") and s.title.caption:find(UnitName("player")))
 assert(math.abs(icon.red-.23)<.001)
 now=oldNow+.03;driver.scripts.OnUpdate(driver,.03)
 assert(icon.red>.23 and icon.red<.25)
 now=oldNow+2;driver.scripts.OnUpdate(driver,.5)
 assert(math.abs(icon.red-.615)<.001)
 now=oldNow+4;driver.scripts.OnUpdate(driver,.5)
 assert(icon.red==1 and icon.green==.35)
 function GetActionCooldown()return 0,0 end
 driver.scripts.OnUpdate(driver,.5);assert(icon.red==1)
 UnitLevel,GetActionCooldown,now,IsActionInRange,IsUsableAction=oldLevel,oldCD,oldNow,oldRange,oldUse
end
click(EchoLedger_quests.next);driver.scripts.OnUpdate(driver,.5)
assert(EchoLedger_quests.lines[2].caption:find("Quest 5"))
do
 local q=EchoLedger_quests
 local oldCount,oldTitle,oldTask=GetNumQuestWatches,GetQuestLogTitle,GetQuestLogLeaderBoard
 ProjectEbonholdDB={questTracker={watchedQuests={[80]=true,[90]=true}}}
 local kills,turned=1,false
 function GetNumQuestWatches()return 1 end
 function GetNumQuestLogEntries()return turned and 2 or 3 end
 function GetQuestLogTitle(i)
  local id=i==1 and 70 or (i==2 and not turned and 80 or 90)
  return "Job "..id,10,nil,nil,false,nil,id==80 and kills==3 and 1 or nil,nil,id
 end
 function GetQuestLogLeaderBoard(j,id)return "Kills "..kills.."/3",nil,false end
 local function update(event)
  q.due=now+100
  events.scripts.OnEvent(nil,event);driver.scripts.OnUpdate(driver,.11)
 end
 update("QUEST_LOG_UPDATE")
 assert(q.lines[4].caption:find("Job 80") and q.lines[6].caption:find("Job 90"))
 kills=2;update("QUEST_WATCH_UPDATE");assert(q.lines[5].caption:find("Kills 2/3"))
 kills=3;update("UNIT_QUEST_LOG_CHANGED");assert(q.lines[5].caption:find("Ready for turn"))
 turned=true;update("QUEST_LOG_UPDATE");assert(q.lines[4].caption:find("Job 90") and q.lines[6].hidden)
 GetNumQuestWatches,GetQuestLogTitle,GetQuestLogLeaderBoard=oldCount,oldTitle,oldTask
 GetNumQuestLogEntries=nil;ProjectEbonholdDB=nil
end
assert(EchoLedgerUnit_pet.type1=="target" and EchoLedgerUnit_pet.unit=="pet")
assert(not EchoLedger_pet.hidden and not EchoLedger_player.hidden)
assert(EchoLedgerUnit_target.state:find("@target"))
local n=0
for _,box in pairs(skins) do n=n+1;assert(not box.hidden) end
assert(n==7)
cmd("unlock");drag(EchoLedger_progress,EchoLedger_progress.handle);cmd("lock")
assert(hud.progress.dock==false and not EchoLedger_progress.dockX)
cmd("restore")
assert(not EchoLedger_bar1.hidden and not EchoLedger_bar2.hidden)
assert(EchoLedger_progress.hidden and EchoLedger_quests.hidden and EchoLedgerUnit_player.hidden)
cmd("ui");click(e.hiddenPreview)
assert(not EchoLedger_progress.hidden and EchoLedger_progress.cfg.ghost and not EchoLedger_quests.hidden)
assert(EchoLedger_progress.previewBadge and not EchoLedger_progress.previewBadge.hidden)
click(e.apply);assert(EchoLedger_progress.hidden and EchoLedger_quests.hidden)
for _,box in pairs(skins) do assert(box.hidden) end
for _,name in ipairs({"DragonUI_MainActionBar","DragonUI_MainActionBarArt","MultiBarBottomLeft","MultiBarBottomRight","MultiBarRight","MultiBarLeft"}) do
 local f=CreateFrame("Frame",name)
 f.parent=UIParent
 function f:GetParent()return self.parent end
 function f:SetParent(p)assert(not combat);self.parent=p end
end
local page=1
function ActionButton1:GetAttribute(k)if k=="actionpage" then return page end end
local spells,assignedKeys={},{}
function GetActionTexture(i)spells[i]=true;return "icon" end
function GetBindingKey(k)if k=="MULTIACTIONBAR1BUTTON1" then return "CTRL-3" end end
function SetOverrideBindingClick(owner,_,k,n)assignedKeys[k]={owner,n} end
function ClearOverrideBindings(owner)
 for k,a in pairs(assignedKeys) do if a[1]==owner then assignedKeys[k]=nil end end
end
cmd("bars")
assert(DragonUI_MainActionBar.parent.hidden and MultiBarRight.parent.hidden and PlayerFrame.parent==UIParent)
assert(EchoLedgerAction_bar1_1.clickbutton==ActionButton1)
assert(EchoLedgerAction_bar2_1.action==61 and EchoLedgerAction_bar3_1.action==49)
assert(EchoLedgerAction_bar4_1.action==25 and EchoLedgerAction_bar5_1.action==37)
assert(EchoLedger_bar2.slots[1].keyLabel.caption=="C3")
page=7;driver.scripts.OnUpdate(driver,.2);assert(spells[73])
local moved
function IsShiftKeyDown()return true end
function PickupAction(i)moved=i end
EchoLedgerAction_bar1_1.scripts.OnDragStart(EchoLedgerAction_bar1_1)
assert(moved==73)
combat=true;EchoLedgerAction_bar2_1.scripts.OnDragStart(EchoLedgerAction_bar2_1)
assert(moved==73);combat=false
local function trackPoint(b)function b:SetPoint(_,x,y)self.px=x;self.py=y end end
trackPoint(EchoLedgerAction_bar1_1);trackPoint(EchoLedger_bar1.slots[1])
cmd("ui");click(e.autoAlign);tab("Action bars");press(15);e.list:findLabel("Extra shortcut")
assert(e.rows[32].name.caption:find("Extra shortcut"))
press(32);click(e.apply)
assert(assignedKeys["SHIFT-3"][2]=="EchoLedgerAction_bar1_1")
assert(EchoLedgerAction_bar1_1.px==EchoLedger_bar1.slots[1].px and EchoLedgerAction_bar1_1.px>3)
local main,other=EchoLedger_bar1,EchoLedger_bar2
geometry(other,500,700,other.w,other.h)
function main:GetCenter()return 500+self.w/2+4,1092-707-other.h-self.h/2 end
cmd("unlock");drag(main,main.handle)
assert(math.abs(main.cfg.x*1904-500-main.w/2)<.01)
assert(math.abs(main.cfg.y*1092-700-other.h-3)<.01)
do
 local b=main.slots[2]
 local side=main.cfg.size*main.cfg.scale
 function b:GetCenter()return (500+side/2+2)/main.cfg.scale,(1092-700-other.h-4-side/2)/main.cfg.scale end
 geometry(b,502,700+other.h+4,side,side)
 function b:StartMoving()end
 b.scripts.OnDragStart()
 driver.scripts.OnUpdate(driver,.04);assert(EchoLedgerSnapGuide and not EchoLedgerSnapGuide.hidden)
 function IsAltKeyDown()return true end
 driver.scripts.OnUpdate(driver,.04);assert(EchoLedgerSnapGuide.hidden)
 IsAltKeyDown=nil
 b.scripts.OnDragStop();assert(EchoLedgerSnapGuide.hidden)
 local pin=main.cfg.pins[2]
 assert(math.abs(pin.x*1904-500-side/2)<.01)
 assert(math.abs(pin.y*1092-(1092-700-other.h-3-side/2))<.01)
 b.finishSlot(true)
end
cmd("lock");cmd("restore")
assert(MultiBarRight.parent==UIParent and DragonUI_MainActionBar.parent==UIParent)
assert(not assignedKeys["SHIFT-3"])
local texture=GetActionTexture
function GetActionTexture(i)if i==61 then error("test unavailable row") end;return texture(i) end
cmd("bars")
assert(MultiBarBottomLeft.parent==UIParent and EchoLedger_bar2.hidden)
assert(not EchoLedger_bar3.hidden and not EchoLedger_bar4.hidden and not EchoLedger_bar5.hidden)
GetActionTexture=texture
EchoLedger_bar4.cfg.hidden=true
cmd("bars reset")
for i=1,5 do
 local b=_G["EchoLedger_bar"..i]
 assert(not b.hidden and b.cfg.y<1 and b.cfg.flow)
end
assert(MultiBarBottomLeft.parent.hidden)
cmd("restore")
function ActionButton1:GetParent()return self.par or UIParent end
function ActionButton1:SetParent(p)self.par=p end
CharacterMicroButton=CreateFrame("Button")
CharacterMicroButton.GetParent=ActionButton1.GetParent
CharacterMicroButton.SetParent=ActionButton1.SetParent
local oldCreate=CreateFrame
function CreateFrame(kind,name,parent,template)
 local f=oldCreate(kind,name,parent,template)
 if template=="ContainerFrameItemButtonTemplate" then
  assert(name and parent)
  f.nativeClick=function(self,mouse) ContainerFrameItemButton_OnClick(self,mouse) end
  f.nativeDrag=function()end
  f.scripts.OnClick=f.nativeClick
  f.scripts.OnDragStart=f.nativeDrag
  f.scripts.OnReceiveDrag=f.nativeDrag
 end
 function f:SetID(n)self.id=n end
 function f:GetID()return self.id end
 function f:GetParent()return parent end
 return f
end
local capacityTest=3
function GetContainerNumSlots(bag)return bag==0 and capacityTest or 0 end
function GetContainerItemInfo(bag,index)
 if index~=3 then return "icon",4,false,2,nil,nil,index==2 and "b" or "a" end
end
function GetItemInfo(link)return link,link,2,14,nil,link=="a" and "Weapon" or "Consumable",nil,nil,link=="a" and "INVTYPE_WEAPON" or "" end
function GetBindingKey(k)if k=="TOGGLEBACKPACK" then return "B" end end
local entered
function ContainerFrameItemButton_OnClick(self,mouse)entered={self:GetParent():GetID(),self:GetID(),mouse} end
cmd("clean")
assert(ActionButton1.par.hidden and CharacterMicroButton.par.hidden)
EchoLedgerBagKey.scripts.OnClick(EchoLedgerBagKey,"LeftButton")
local inv=EchoLedgerInventory
assert(inv and not inv.hidden and inv.scale==.9 and inv:GetParent()==UIParent)
local grid=inv.itemFrame
for _,item in pairs(grid.items) do
 assert(item.nativeClick and item.scripts.OnClick==item.nativeClick)
 assert(item.scripts.OnDragStart==item.nativeDrag and item.scripts.OnReceiveDrag==item.nativeDrag)
end
grid.items[2].scripts.OnClick(grid.items[2],"RightButton")
assert(entered[1]==0 and entered[2]==2 and entered[3]=="RightButton")
do
 for _,f in ipairs({inv,m}) do
  local w,h=f.w,f.h
  function f:StartSizing(dir)self.direction=dir end
  local function resize(dir,width,height)
   local edge=assert(f.edges[dir])
   assert(not edge.hidden)
   edge.scripts.OnMouseDown(edge,"RightButton");assert(not f.sizing)
   edge.scripts.OnMouseDown(edge,"LeftButton");assert(f.direction==dir and f.sizing==dir)
   f:SetSize(width,height)
   edge.scripts.OnMouseUp(edge,"LeftButton")
   assert(not f.sizing and not f.moving and f.w==width and f.h==height)
  end
  for _,dir in ipairs({"TOP","BOTTOM","LEFT","RIGHT","TOPLEFT","TOPRIGHT","BOTTOMLEFT","BOTTOMRIGHT"}) do
   resize(dir,650,560)
  end
  if f==inv then
   cmd("bags");cmd("bags");assert(f.w==650 and f.h==560)
  else
   assert(f.cfg.width==650 and f.cfg.height==560)
   click(m.toggle);assert(m.edges.LEFT.hidden);click(m.toggle)
  end
  resize("TOPLEFT",w,h)
 end
end
cmd("bags");assert(inv.hidden)
click(EchoLedgerMenuTile12.hit);assert(not inv.hidden)
local legacy=CreateFrame("Frame","DragonUI_BagsterFrame1")
legacy.itemFrame={}
driver.scripts.OnUpdate(driver,.55)
assert(legacy.hidden and not inv.hidden)
local characterPane
function ToggleCharacter(pane)characterPane=pane end
click(EchoLedgerMenuTile1.hit);assert(characterPane=="PaperDollFrame")
assert(not EchoLedgerMenuTile1.title.hidden and EchoLedgerMenuTile1.w==EchoLedgerMenuTile1.hit.w)
ActionButton1.par=UIParent;DragonUI_MainActionBar.parent=UIParent
driver.scripts.OnUpdate(driver,.55)
assert(ActionButton1.par.hidden and DragonUI_MainActionBar.parent.hidden)
cmd("unlock")
drag(EchoLedgerMenuTile1,EchoLedgerMenuTile1)
assert(EchoLedgerFights.meter.hud.shortcuts.offsets[1])
local slot=EchoLedger_bar4.slots[2]
drag(slot,slot)
assert(EchoLedger_bar4.cfg.pins[2])
do
 local bar=EchoLedger_bar4
 local c=bar.cfg
 local pin=c.pins[2]
 local x,y=c.x,c.y
 local px,py=pin.x,pin.y
 local shift=IsShiftKeyDown
 function IsShiftKeyDown()return false end
 function bar:GetCenter()return (x-.04)*1904/c.scale,(1-y+.04)*1092/c.scale-self.h/2 end
 drag(bar,bar.slots[3])
 assert(c.x<x and c.y<y and not c.flow and not c.pins[3])
 assert(math.abs((pin.x-px)-(c.x-x))<.0001 and math.abs((pin.y-py)+(c.y-y))<.0001)
 IsShiftKeyDown=shift
end
slot.scripts.OnMouseUp(slot,"RightButton")
assert(not EchoLedger_bar4.cfg.pins[2])
cmd("lock");cmd("ui");tab("Bags & menu");press(2);assert(inv.scale==.95)
click(e.cancel);assert(inv.scale==.9)
local talentOpened
function ToggleTalentFrame()talentOpened=true end
function ShowUIPanel(f)f:Show()end
GameMenuFrame:Hide()
click(EchoLedgerMenuTile10.hit);assert(not GameMenuFrame.hidden)
click(EchoLedgerStats.game);assert(GameMenuFrame.hidden)
click(EchoLedgerStats.talents);assert(talentOpened)
assert(not grid.items[1].hidden and grid.items[3].hidden)
local tabs=inv.tabs
click(tabs[2]);assert(grid.items[2].hidden and not grid.items[1].hidden)
click(tabs[6]);assert(not grid.items[2].hidden and not grid.items[3].hidden)
do
 capacityTest=24
 events.scripts.OnEvent(nil,"BAG_UPDATE")
 driver.scripts.OnUpdate(driver,.2)
 cmd("ui");tab("Inventory");press(4);press(7)
 assert(grid.items[24].hidden and not grid.items[1].hidden)
 local pager
 for _,f in ipairs(frames) do if f.next and f.prev and f~=e then pager=f end end
 assert(pager and not pager.hidden)
 click(pager.next);assert(grid.items[1].hidden)
 click(pager.prev);assert(not grid.items[1].hidden)
 press(11);press(14);press(15);press(18)
 tab("Bags & menu");assert(EchoLedgerMenuTile1.icon.hidden and EchoLedgerMenuTile12.count.hidden)
 press(1);assert(not EchoLedgerMenuTile1.title.hidden and not EchoLedgerMenuTile1.icon.hidden)
 press(1);assert(EchoLedgerMenuTile1.title.hidden)
 click(e.cancel)
 assert(not grid.items[1].hidden and not grid.items[24].hidden)
 assert(EchoLedgerMenuTile1.icon.hidden and not EchoLedgerMenuTile1.title.hidden)
 assert(EchoLedgerMenuTile1.hit.h==EchoLedgerMenuTile1.h)
end
local assigned={}
function GetMultiCastTotemSpells(i)
 if i==1 then return 3599,8190 elseif i==2 then return 8075 elseif i==3 then return 5394 end
end
function MultiCastSlotButton1:GetID()return 1 end
MultiCastSlotButton1.actionButton={}
MultiCastActionBarFrame=CreateFrame("Frame");MultiCastActionBarFrame.currentPage=1
function ActionButton_CalculateAction()return 130+4*(MultiCastActionBarFrame.currentPage-1) end
function SetMultiCastSpell(action,id)assigned[action]=id end
function HasMultiCastActionPage(p)return p<=2 end
function ChangeMultiCastActionPage(p)MultiCastActionBarFrame.currentPage=p end
function IsSpellKnown(id)return id==3599 or id==36936 end
events.scripts.OnEvent(nil,"SPELLS_CHANGED");driver.scripts.OnUpdate(driver,.55)
cmd("clean")
local fire,earth,water=EchoLedger_totem1.cfg,EchoLedger_totem2.cfg,EchoLedger_totem3.cfg
assert(fire.spell==3599 and fire.suggested and not assigned[130])
assert(earth.spell==8075 and water.spell==5394)
assert(fire.y==earth.y and earth.y==water.y)
assert(math.abs((earth.x-fire.x)*UIParent:GetWidth()-48)<.01)
click(EchoLedger_totem1.arrow);click(EchoLedgerTotemPicker.buttons[3])
driver.scripts.OnUpdate(driver,.55)
assert(assigned[130]==8190 and EchoLedgerTotemKey1.spell=="Spell8190")
click(EchoLedger_totem5.arrow);click(EchoLedgerTotemPicker.buttons[2])
driver.scripts.OnUpdate(driver,.55)
assert(MultiCastActionBarFrame.currentPage==2 and EchoLedgerTotemKey6.spell=="Spell36936")
click(EchoLedger_totem1.arrow);click(EchoLedgerTotemPicker.buttons[1])
assert(assigned[134]==0 and assigned[130]==8190)
driver.scripts.OnUpdate(driver,.55)
assert(EchoLedger_totem1.cfg.spell==0 and not EchoLedger_totem1.cfg.suggested)
combat=true
click(EchoLedger_totem1.arrow);driver.scripts.OnUpdate(driver,.55)
assert(not EchoLedgerTotemPicker.hidden)
click(EchoLedgerTotemPicker.buttons[2]);assert(assigned[134]==0)
click(EchoLedger_totem1.arrow);click(EchoLedgerTotemPicker.buttons[2])
combat=false;events.scripts.OnEvent(nil,"PLAYER_REGEN_ENABLED")
assert(assigned[134]==0)
combat=true
click(EchoLedger_totem1.arrow);click(EchoLedgerTotemPicker.buttons[3])
assert(assigned[134]==0)
combat=false;events.scripts.OnEvent(nil,"PLAYER_REGEN_ENABLED")
assert(assigned[134]==8190 and EchoLedgerTotemKey1.spell=="Spell8190")
local function pickHud(f,title)
 f.scripts.OnMouseDown(f,"LeftButton")
 f.scripts.OnMouseUp(f,"LeftButton")
 assert(e.heading.caption:find(title,1,true),e.heading.caption)
end
do
 local prior=BuffFrame
 local anchor=CreateFrame("Frame")
 anchor.toggleButton=arrow
 anchor.point={"TOPRIGHT",UIParent,"TOPLEFT",2000,-40}
 function anchor:GetEffectiveScale()return .8 end
 function anchor:GetRight()return self.point[4] end
 function anchor:GetTop()return 1092/.8+self.point[5] end
 function anchor:GetNumPoints()return 1 end
 function anchor:GetPoint()return unpack(self.point) end
 function anchor:SetPoint(...)self.point={...} end
 function anchor:ClearAllPoints()self.point={} end
 BuffFrame={GetPoint=function()return "TOPRIGHT",anchor end}
 local nativeClicks=0
 local function nativeClick()nativeClicks=nativeClicks+1 end
 BuffButton1.scripts.OnClick=nativeClick
 geometry(BuffButton1,1568,32,32,32)
 cmd("ui")
 local row=assert(EchoLedgerBuffMover)
 assert(not row.hidden and row.w==32 and row.h==32)
 pickHud(row,"Buffs");pickHud(row.handle,"Buffs")
 function row:StartMoving()end
 function row:GetCenter()return 1200,810 end
 row.scripts.OnDragStart()
 assert(anchor.point[2]==row)
 row.scripts.OnDragStop()
 assert(anchor.point[2]==UIParent and math.abs(anchor.point[4]*.8-1216)<14)
 click(e.cancel)
 assert(row.hidden and anchor.point[4]==2000 and anchor.point[5]==-40)
 DragonUI_Buff=anchor
 function anchor:IsMouseEnabled()return self.catching end
 function DragonUI.ShowUIFrame(f)assert(f==anchor);f.catching=false end
 anchor.catching=true
 cmd("unlock");assert(not row.hidden and not anchor.catching and row.level>100)
 drag(row,row.handle)
 cmd("lock");assert(row.hidden and anchor.point[4]~=2000)
 local pinned=anchor.point[4]
 anchor:SetPoint("TOPRIGHT",UIParent,"TOPLEFT",2000,-40)
 driver.scripts.OnUpdate(driver,.55)
 assert(anchor.point[4]==pinned and BuffButton1.scripts.OnClick==nativeClick)
 BuffButton1.scripts.OnClick(BuffButton1,"RightButton");assert(nativeClicks==1)
 cmd("unlock");pickHud(row,"Buffs");assert(not e.hidden)
 press(10);click(e.apply)
 assert(row.hidden and anchor.point[4]==2000 and not EchoLedgerFights.meter.hud.auraStyle.position)
 DragonUI_Buff=nil;DragonUI.ShowUIFrame=nil;BuffFrame=prior;BuffButton1.GetLeft=nil
end
cmd("ui")
assert(not EchoLedger_bar4.handle.hidden)
pickHud(EchoLedger_player,"Player")
pickHud(EchoLedger_bar4.slots[2],"Action bars")
assert(e.rows[1].value.label.caption:find("4  "))
pickHud(EchoLedger_totem2,"Totems")
assert(e.rows[1].value.label.caption:find("#2"))
pickHud(EchoLedger_quests,"Quests")
pickHud(EchoLedgerMenuTile1,"Bags & menu")
pickHud(EchoLedgerStats.head,"Character")
pickHud(EchoLedgerMeter.rows[1],"Meter")
pickHud(EchoLedger_chat,"Chat")
drag(EchoLedger_player,EchoLedger_player)
EchoLedger_player.scripts.OnMouseUp(EchoLedger_player,"LeftButton")
assert(e.heading.caption:find("Chat"))
click(e.cancel)
EchoLedger_player.scripts.OnMouseDown(EchoLedger_player,"LeftButton")
EchoLedger_player.scripts.OnMouseUp(EchoLedger_player,"LeftButton")
assert(e.hidden)
do
 local function saveName(name)
  e.presetName:SetText(name)
  e.presetName.scripts.OnEnterPressed(e.presetName)
 end
 cmd("presets")
 assert(e.heading.caption:find("Presets"))
 press(4);saveName("First")
 click(e.cancel)
 assert(#(EchoLedgerFights.meter.namedPresets or {})==0)
 cmd("presets")
 for i=1,5 do press(3);assert(not inv.hidden);press(2) end
 click(e.cancel)
 cmd("ui");tab("Totems")
 for i=1,16 do click(e.rows[7].dec) end
 press(8);press(9);press(10)
 assert(EchoLedger_totem1.h==20 and EchoLedger_totem2.w==110 and not EchoLedger_totem2.spellName.hidden)
 press(8);press(10)
 assert(EchoLedger_totem2.w==124)
 tab("Presets");press(4);saveName("Compact")
 click(e.apply)
 assert(EchoLedgerTotemKey1.w==118 and EchoLedgerTotemKey1.h==14)
 local p=EchoLedgerFights.meter.namedPresets
 assert(#p==1 and p[1].name=="Compact" and p[1].layout.hud.totem2.look==3)
 cmd("presets");press(8);saveName("Raid")
 press(1);press(3);click(e.apply)
 assert(EchoLedgerFights.meter.namedPresets[1].name=="Raid")
 assert(EchoLedgerFights.meter.hud.inventory.skin==2 and EchoLedgerFights.meter.hud.totem2.look==3)
 cmd("presets");press(6);click(e.apply)
 assert(EchoLedgerFights.meter.hud.inventory.skin==1)
 cmd("presets");press(9);press(9);click(e.cancel)
 assert(#EchoLedgerFights.meter.namedPresets==1)
 cmd("presets");press(9);press(9);click(e.apply)
 assert(#EchoLedgerFights.meter.namedPresets==0)
end
cmd("restore");assert(ActionButton1.par==UIParent and CharacterMicroButton.par==UIParent)
""")
vm.execute("""
do
 local cmd=SlashCmdList.ECHOLEDGERPANEL
 local e=EchoLedgerOptions
 local function click(b)b.scripts.OnClick(b,"LeftButton")end
 local function native(f)
  function f:SetParent(parent)self.parent=parent end
  function f:GetParent()return self.parent end
  f.parent=UIParent
 end
 MinimapCluster=CreateFrame("Frame");native(MinimapCluster)
 native(Minimap);Minimap.parent=MinimapCluster
 function Minimap:GetNumPoints()return 1 end
 function Minimap:GetPoint()return "CENTER",MinimapCluster,"CENTER",1,2 end
 function Minimap:GetFrameStrata()return "LOW" end
 function EchoLedger_map:GetFrameStrata()return "MEDIUM" end
 function Minimap:GetMaskTexture()return "original" end
 function Minimap:SetMaskTexture(texture)self.mask=texture end
 function GetMinimapZoneText()return "Dreadmist Peak" end
 local run=ProjectEbonholdPlayerRunFrame
 native(run)
 run.hardmodeTierText=CreateFrame("Frame");run.hardmodeTierText:SetText("Torment VII")
 function GetMoney()return 1234506 end
 run.currentSoulPoints=12823;run.currentSoulShards=17;run.gaugeTarget=.5
 cmd("clean")
 local f,m=EchoLedger_run,EchoLedger_map
 assert(Minimap.parent==m and MinimapCluster.parent.hidden and Minimap.mask:find("WHITE8X8"))
 assert(m.title.caption:find("Dreadmist") and m.detail.caption:find("25.0"))
 local ash,shards=f.funds[1],f.funds[2]
 assert(run.parent.hidden and f.title.caption=="Torment VII" and ash.value.caption=="12,823" and shards.value.caption=="17")
 assert(ash.value.size>ash.caption.size and f.detail.caption:find("50%%") and f.bonusText.caption=="")
 assert(f.fill.w==(f.w-4)/2 and ash.h==22)
 assert(f.coins.caption:find("123g") and f.coins.caption:find("45s") and f.coins.caption:find("06c"))
 local oldTip=GameTooltip
 local lines={}
 GameTooltip={SetOwner=function()end,Show=function()end,SetText=function(_,s)lines[1]=s end,AddLine=function(_,s)table.insert(lines,s)end}
 f.scripts.OnEnter()
 assert(lines[1]=="Torment VII" and lines[2]:find("12,823") and lines[3]:find("17"))
 GameTooltip=oldTip
 local compactHeight=f.h
 assert(f.percent.caption=="50%" and not f.percent.hidden)
 assert(f.h==math.max(13,f.cfg.barHeight)+27 and f.title.hidden and f.tier.hidden and f.detail.hidden)
 assert(ash.w+shards.w+f.coins.w==f.w-16 and f.coins.h==ash.h and ash.h==shards.h)
 run.currentSoulPoints=13500;f.due=0
 cmd("ui");assert(ash.value.caption=="13,500")
 click(e.nav.Minimap);click(e.rows[4].inc);assert(Minimap.w==172)
 local function fitted()
  assert(f.cfg.dock and math.abs(f.w*f.scale-m.w*m.scale)<.001)
  assert(f.fill.w==(f.w-4)/2)
 end
 fitted()
 click(e.rows[2].inc);fitted()
 m.cover.scripts.OnMouseWheel(nil,1);fitted()
 if e.autoAlign.caption:find("Off") then click(e.autoAlign) end
 local oldWidth=f.cfg.width
 function f:StartMoving()end
 f.scripts.OnDragStart();f.scripts.OnDragStop()
 assert(not f.cfg.dock and f.w==oldWidth and f.scale==f.cfg.scale)
 function m:GetLeft()return 400 end
 function m:GetBottom()return 500 end
 function m:IsVisible()return true end
 function m:GetEffectiveScale()return self.scale end
 function f:GetCenter()return 460/self.scale,500*m.scale/self.scale-self.h/2 end
 local anchor
 function f:SetPoint(...)anchor={...}end
 f.scripts.OnDragStart();f.scripts.OnDragStop()
 fitted();assert(anchor[1]=="TOP" and anchor[2]==m and anchor[3]=="BOTTOM" and anchor[4]==0 and anchor[5]==0)
 m.GetLeft=nil
 click(e.nav.Torment);click(e.rows[5].inc);assert(ash.hidden and not shards.hidden and shards.w+f.coins.w==f.w-12)
 click(e.rows[5].inc);click(e.rows[4].dec);click(e.rows[4].dec)
 run.currentSoulPoints=12345678;run.currentSoulShards=999999
 click(e.rows[6].inc);click(e.rows[6].inc)
 assert(ash.value.caption=="12.35m" and shards.value.caption=="1m",ash.value.caption.."/"..shards.value.caption)
 click(e.rows[12].inc)
 assert(not f.title.hidden and not f.tier.hidden and ash.h>27 and f.h>compactHeight and ash.value.w>32 and shards.value.w>30)
 run.currentSoulPoints=13500;run.currentSoulShards=17
 click(e.preview);assert(f.previewBadge and not f.previewBadge.hidden and f.title.caption=="Torment IV")
 click(e.cancel);assert(f.previewBadge.hidden and ash.value.caption=="13,500" and Minimap.w==164)
 cmd("restore")
 assert(Minimap.parent==MinimapCluster and MinimapCluster.parent==UIParent and Minimap.mask=="original")
 assert(run.parent==UIParent and f.hidden and m.hidden)
end
""")
print("HUD recovery, chat filtering, item links, bag scale, menu tiles, button docking, action paging, snapping, minimap, run data and previews passed.")
