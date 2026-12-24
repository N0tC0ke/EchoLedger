from test_modules import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
local e=EchoLedgerOptions
local function click(b)b.scripts.OnClick(b,"LeftButton") end
local function find(label)
 for _,row in ipairs(e.rows) do
  if not row.hidden and row.name.caption==label then return row.value end
 end
 error("Missing option "..label)
end
cmd("clean");cmd("")
local q=e.home.search
local function search(s)q:SetText(s);q.scripts.OnTextChanged(q)end
search("enemy mana")
assert(e.home.cards[1].hidden and not e.home.results[1].hidden)
search("no such result")
assert(e.home.results[1].hidden)
search("DPS");q.scripts.OnEnterPressed(q)
assert(e.heading.caption:find("Meter"))
click(e.main);search("player height")
click(e.home.results[1]);assert(e.heading.caption:find("Player"))
click(e.preview)
local p=EchoLedger_player
click(find("Health height"));assert(p.hp.h==19)
click(find("Power height"));assert(p.mp.h==17)
click(find("Bar spacing"));assert(p.baseHeight==63)
click(find("Power on top"))
click(find("Health numbers"));click(e.picker.options[e.picker.current.index%#e.picker.current.choices+1]);assert(not p.values[1].caption:find("/"))
click(find("Power name"));assert(p.values[2].caption:find("Mana") or p.values[2].caption:find("Energy"))
click(e.nav.Nameplates)
local plate=e.plateDemo.sample
click(find("Resource strip"));click(e.picker.options[e.picker.current.index%#e.picker.current.choices+1])
assert(plate.resource.active and plate.resource.value.caption:find("780"))
click(find("Resource height"));assert(plate.resource.h==13)
click(e.undo);assert(plate.resource.h==12)
click(e.cancel)
cmd("");click(e.nav.Chat)
if EchoLedger_chat.hidden then click(e.rows[1].value) end
click(e.apply)
local chat=EchoLedger_chat
local box=ChatFrame1.editBox
function box:GetAttribute(key)return self[key] end
box.chatType="GUILD"
box:Hide();ACTIVE_CHAT_EDIT_BOX=nil
click(chat.entry)
assert(ACTIVE_CHAT_EDIT_BOX==box and box:IsShown() and chat.prompt.hidden)
assert(box.chatType=="SAY" and chat.route.caption:find("Local"))
function IsModifiedClick()return false end
box:SetText("draft")
chat.rows[1][1].scripts.OnHyperlinkClick(nil,"channel:CHANNEL:12","[W12]","LeftButton")
assert(box.channelTarget==12 and box.chatType=="CHANNEL" and box:GetText()=="draft")
assert(chat.route.caption:find("12. World",1,true))
local driver
for _,f in ipairs(frames) do if f.scripts.OnUpdate and f.scripts.OnEvent then driver=f end end
local function step() now=now+.2;driver.scripts.OnUpdate(driver,.2) end
function GetChannelName(n) if n==7 then return 7,"world" end end
chat.rows[1][1].scripts.OnHyperlinkClick(nil,"channel:CHANNEL:7","[W7]","LeftButton")
assert(chat.route.caption:find("7. World",1,true) and box.channelTarget==7)
local choices={}
function GetChannelList()return 1,"General",false,7,"World",false,9,"Trade",false end
function IsInGuild()return true end
function GetNumPartyMembers()return 2 end
function EasyMenu(items)
 choices={}
 for _,item in ipairs(items) do choices[item.text]=item.func end
end
click(chat.route)
assert(choices["1. General"] and choices["7. world"] and choices["9. Trade"] and choices.Party and choices.Guild)
choices["9. Trade"]()
assert(box.channelTarget==9 and box:GetText()=="draft")
click(chat.route);choices.Guild()
assert(box.chatType=="GUILD" and chat.route.caption:find("Guild"))
click(chat.route);choices["Local (Say)"]()
assert(box.chatType=="SAY" and chat.route.caption:find("Local") and box:GetText()=="draft")
box.chatType="PARTY";step();assert(chat.route.caption:find("Party"))
box.chatType="WHISPER";box.tellTarget="Kora";step();assert(chat.route.caption:find("To Kora"))
box.chatType="CHANNEL";box.channelTarget=7;step();assert(chat.route.caption:find("7. World",1,true))
box:Hide();ACTIVE_CHAT_EDIT_BOX=nil;step()
assert(box.chatType=="SAY" and chat.route.caption:find("Local"))
send("SPELL_HEAL","me",nil,0,"me","Player",0,33,"Healing Wave",8,100,25,0,true)
local feed=EchoLedgerHealFeed
assert(feed and feed.lines[1].caption:find("+75!",1,true))
send("SPELL_HEAL","me",nil,0,"me","Player",0,33,"Healing Wave",8,50,5,0,false)
assert(feed.lines[1].caption:find("+120!",1,true))
now=now+3;feed.scripts.OnUpdate(feed,.1)
assert(feed.hidden and not feed.scripts.OnUpdate)
""")
print("Home search, unit bar settings, nameplate power and channel input passed")
