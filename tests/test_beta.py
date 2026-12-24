from test_panels import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
local e=EchoLedgerOptions
local function click(b)b.scripts.OnClick(b,"LeftButton") end
local function root(parent)
 return {parent=parent, GetParent=function(f)return f.parent end,
 SetParent=function(f,p)assert(not InCombatLockdown());f.parent=p end}
end
local original=root(UIParent)
local qt=root(UIParent)
local instance=root(UIParent)
ProjectEbonhold.QuestTracker={GetFrame=function()return qt end}
ProjectEbonhold.InstanceTracker={GetFrame=function()return instance end}
QuestWatchFrame=root(UIParent)
ObjectiveTrackerFrame=root(UIParent)
EbonholdQuestTracker=root(UIParent)
local auraFrames={BuffFrame,TemporaryEnchantFrame,EbonholdEditModeDebuffs}
local function verifyQuest(hidden)
 for _,f in ipairs({QuestWatchFrame,ObjectiveTrackerFrame,EbonholdQuestTracker,qt,instance}) do
  if hidden then assert(f.parent.hidden) else assert(f.parent==UIParent) end
 end
 for _,f in ipairs(auraFrames) do if f.parent then assert(not f.parent.hidden) end end
end
PartyMemberFrame4=root(original)
MultiBarLeftButton9=root(original)
UIErrorsFrame=root(UIParent)
local function check(hidden)
 for _,f in ipairs({PartyMemberFrame4,MultiBarLeftButton9}) do
  if hidden then assert(f.parent.hidden) else assert(f.parent==original) end
 end
 if hidden then assert(UIErrorsFrame.parent.hidden) else assert(UIErrorsFrame.parent==UIParent) end
end
cmd("")
assert(e.home.links["HUD tools"] and not e.home.links["HUD tools"].hidden)
click(e.home.links["HUD tools"])
assert(e.heading.caption:find("HUD tools") and not e.nav["HUD tools"].hidden)
click(e.rows[1].value);check(true);verifyQuest(true)
assert(e.rows[1].value.label.caption:find("Restore"))
click(e.cancel);check(true)
cmd("beta");check(false);verifyQuest(false)
local chat=ChatFrame1
local box=root(chat)
ChatFrame1=root(UIParent);ChatFrame1.editBox=box;box.parent=ChatFrame1
cmd("beta");assert(box.parent==UIParent and ChatFrame1.parent.hidden)
cmd("beta");assert(box.parent==ChatFrame1 and ChatFrame1.parent==UIParent)
ChatFrame1=chat
cmd("clean")
assert(Minimap.parent==EchoLedger_map)
local before,party=PlayerFrame.parent,PartyMemberFrame4.parent
cmd("beta");check(true);verifyQuest(true)
local prev=qt
qt=root(UIParent)
local driver
for _,f in ipairs(frames) do if f.scripts.OnUpdate and f.scripts.OnEvent then driver=f end end
driver.scripts.OnUpdate(driver,.6)
assert(prev.parent==UIParent and qt.parent.hidden)
assert(Minimap.parent==EchoLedger_map)
cmd("beta");assert(PartyMemberFrame4.parent==party and PlayerFrame.parent==before)
cmd("restore");check(false)
assert(Minimap.parent==MinimapCluster)
local combat=true
function InCombatLockdown()return combat end
cmd("beta");check(false)
combat=false;cmd("beta");check(true)
combat=true;cmd("beta");check(true)
combat=false
for _,f in ipairs(frames) do
 if f.scripts.OnEvent and not f.scripts.OnUpdate then f.scripts.OnEvent(f,"PLAYER_REGEN_ENABLED") end
end
check(false)
cmd("beta");cmd("restore");check(false)
function UIParent:Hide() self.hidden=true end
function UIParent:Show() self.hidden=false end
function UIParent:IsShown()return not self.hidden end
cmd("");click(e.home.links["HUD tools"]);click(e.rows[2].value)
local timer=frames[#frames]
assert(UIParent.hidden)
timer.scripts.OnUpdate(timer,14);assert(UIParent.hidden)
timer.scripts.OnUpdate(timer,1);assert(not UIParent.hidden and not timer.scripts.OnUpdate)
click(e.rows[2].value);UIParent:Show();timer.scripts.OnUpdate(timer,.1)
assert(not timer.scripts.OnUpdate)
local db=EchoLedgerFights.meter
local before,wasHidden=db.hud.player.x,EchoLedger_classHUD.hidden
local function all() click(e.rows[3].value) end
click(e.rows[1].value);all();verifyQuest(true)
click(e.undo);verifyQuest(true)
click(e.rows[1].value);verifyQuest(false)
all()
assert(not EchoLedger_classHUD.hidden and not EchoLedger_bar6.hidden and not EchoLedger_life.hidden)
assert(not db.hud.replace and db.hud.player.x==before)
click(e.undo);assert(EchoLedger_classHUD.hidden==wasHidden and e.live.caption:find("LIVE"))
all();click(e.cancel);assert(db.hud.player.x==before and not db.hud.replace)
cmd("");click(e.home.links["HUD tools"]);all()
local switched=false
function ReloadUI() switched=true end
click(e.rows[4].value);assert(not switched)
click(e.apply)
assert(db.hud.replace and db.hud.chat.enabled and db.hud.classHUD.auraMode==2)
for i=1,6 do assert(not db.hud.deck["bar"..i].hidden) end
cmd("");click(e.home.links["HUD tools"]);click(e.rows[4].value)
assert(switched and EchoLedgerFights.stockMode)
""")
