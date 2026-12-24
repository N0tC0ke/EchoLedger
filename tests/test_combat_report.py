from test_panels import vm

vm.execute("""
local function click(b)b.scripts.OnClick(b,"LeftButton") end
local cmd=SlashCmdList.ECHOLEDGERPANEL
cmd("clean")
function UnitGUID(u) if u=="player" then return "me" elseif u=="target" then return "boss" end end
function UnitClassification(u)return "worldboss" end
function UnitAffectingCombat()return true end
function SendChatMessage()error("Report sent automatically")end
local log=EchoLedgerArchive()
log.reports=nil
event("PLAYER_REGEN_ENABLED")
local function hit(id,n)
 send("SPELL_DAMAGE","me","Player",0,id,id,0,10,"Lightning Bolt",4,n)
end
local function dead(id)send("UNIT_DIED",nil,nil,0,id,id)end
event("PLAYER_REGEN_DISABLED")
hit("a",120);hit("b",60);now=now+2;hit("a",20)
dead("a");dead("b");hit("c",150)
now=now+4.1;hit("d",50);now=now+1;hit("boss",200)
now=now+5;hit("add",100)
send("SPELL_HEAL","me",nil,0,"me",nil,0,33,"Healing Wave",8,100,25)
send("SWING_DAMAGE","boss","boss",0,"me",nil,0,180,0,1,6,20,10,false)
click(EchoLedgerMeter.report)
local f=EchoLedgerCombatReport
assert(f.index==0 and f.rows[4].stage.damage==300 and f.rows[4].stage.boss)
dead("boss");event("PLAYER_REGEN_ENABLED");f.scripts.OnUpdate(f,.6)
local stages=log.reports[1].list
assert(#stages==4 and stages[1].damage==200 and stages[1].kills==2)
assert(stages[2].damage==150 and stages[3].damage==50)
assert(stages[4].defeated and stages[4].taken==180 and stages[4].heal==75)
assert(stages[4].top[1].name=="Lightning Bolt" and stages[4].top[1].value==300)
assert(f.index==1 and f.full.line:find("700 dmg"))
assert(f.rows[5].line:find("Lightning Bolt") and f.rows[5].line:find("100.0%%"))
click(f.metrics[2]);assert(f.rows[4].amount.caption=="75")
local box=ChatFrame1EditBox
box:SetText("");box:Hide();ACTIVE_CHAT_EDIT_BOX=nil
click(f.rows[4]);assert(box:IsShown() and box:GetText():find("300 dmg"))
click(f.full);assert(box:GetText():find("700 dmg") and #box:GetText()<=240)
box:SetText("my own draft");click(f.full);assert(box:GetText()=="my own draft")
function EchoLedgerIsBoss(name)return name=="Journal boss" end
for i=1,35 do
 event("PLAYER_REGEN_DISABLED");hit("Journal boss",i);event("PLAYER_REGEN_ENABLED")
end
assert(#log.reports==30 and log.reports[1].list[1].boss)
cmd("report");click(f.older);assert(f.rows[1].stage.damage==34)
click(f.newer);assert(f.rows[1].stage.damage==35)
event("PLAYER_REGEN_DISABLED")
for i=1,40 do hit("pack"..i,10);dead("pack"..i) end
event("PLAYER_REGEN_ENABLED")
assert(#log.reports[1].list==32 and log.reports[1].list[32].damage==90)
cmd("report");assert(f.rows[6].stage==log.reports[1].list[32])
f.scripts.OnMouseWheel(f,100);assert(f.rows[1].stage==log.reports[1].list[1])
""")
