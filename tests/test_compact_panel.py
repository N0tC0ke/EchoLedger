from test_home_bars import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
local e=EchoLedgerOptions
local function click(b)b.scripts.OnClick(b,"LeftButton") end
local chat=EchoLedger_chat
local box=ChatFrame1.editBox
local driver
for _,f in ipairs(frames) do
 if f.scripts.OnEvent and f.scripts.OnUpdate then driver=f end
end
local function message(s)
 ChatFrame1:AddMessage(s)
 now=now+.25;driver.scripts.OnUpdate(driver,.25)
 return chat.rows[1][1]
end
function GetChannelName(n) if n==6 then return 6,"World" end end
function box:SetFocus() self.chatType="SAY";self.focused=true end
box:Hide();ACTIVE_CHAT_EDIT_BOX=nil
click(chat.filters[1])
local line=message("|Hchannel:CHANNEL:6|h[6. World]|h |Hplayer:Kora:2|h[Kora]|h: ping")
local tag=assert(line.channel)
assert(tag.id==6 and tag.w>0 and not tag.hidden and line.sender.author=="Kora")
tag.scripts.OnMouseDown(tag);click(tag)
assert(box.focused and box:IsShown() and box.chatType=="CHANNEL" and box.channelTarget==6)
assert(chat.route.caption:find("6. World",1,true))
box:SetText("still typing")
message("[6. World] [TIV] [Talun]: testing")
tag.scripts.OnMouseDown(tag);box:SetText("");click(tag)
assert(box:GetText()=="still typing" and box.channelTarget==6)
message("|Hchannel:CHANNEL:6|h[W6]|h [Leia]: test")
local _,num=line.msg:gsub("|Hchannel:","")
assert(num==1 and not tag.hidden)
message("[W6] [Leia]: test")
assert(tag.id==6 and not tag.hidden)
message("|Hplayer:Kora:2|h[Kora]|h: hi")
assert(tag.hidden)
box:Hide();ACTIVE_CHAT_EDIT_BOX=nil
cmd("")
assert(e.w==498 and e.h==382 and not e.home.hidden)
assert(e.home.links.Performance and e.home.links.Chat and e.home.links.Dungeons)
click(e.home.links.Quests)
assert(e.heading.caption:find("Quests"))
local f=e.filter
f:SetText("count gradient");f.scripts.OnTextChanged(f)
local found
for _,row in ipairs(e.rows) do
 if not row.hidden and not row.found.hidden then found=row end
end
assert(found and found.name.caption=="Count gradient" and found.dec.hidden)
click(found.value)
f:SetText("halfway");f.scripts.OnTextChanged(f)
for _,row in ipairs(e.rows) do if not row.hidden and not row.found.hidden then found=row end end
assert(found.name.caption:find("Halfway") and not found.pick.hidden)
click(found.pick)
assert(e.picker:IsShown() and #e.picker.options==29)
click(e.picker.options[6]);assert(e.picker.hidden and found.value.caption:find("Lime"))
click(e.undo)
click(e.searchButton);assert(not e.home.hidden)
click(e.home.links.Chat)
assert(f:GetText()=="" and e.heading.caption:find("Chat"))
click(e.cancel)
""")
print("Clickable World badges, draft preservation, compact navigation, setting search and picker passed")
