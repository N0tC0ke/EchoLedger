"""Combat log stress, graph conservation and party ownership."""
from test_modules import vm

vm.execute("""
local log=EchoLedgerArchive()
local group={player="me",party1="wolf",party2="bear",partypet1="hound"}
function UnitGUID(u)return group[u] end
function GetNumPartyMembers()return 2 end
function GetNumRaidMembers()return 0 end
function UnitAffectingCombat()return true end
local function attack(src,dmg,over)
 send("SPELL_DAMAGE",src,nil,0,"enemy","Enemy",0,10,"Bolt",8,dmg,over,8)
end
local function click(b)b.scripts.OnClick(b,"LeftButton") end
event("PLAYER_REGEN_ENABLED")
event("PARTY_MEMBERS_CHANGED")
send("SPELL_SUMMON","bear",nil,0,"bearTotem",nil,0,10,"Totem",8)
event("PLAYER_REGEN_DISABLED")
attack("wolf",45,5);attack("hound",10,0)
attack("outsider",1000000,0);attack("me",99,0)
send("SWING_DAMAGE","bear",nil,0,"enemy",nil,0,40,5,1)
attack("bearTotem",10,0);now=now+5
assert(EchoLedgerPartyDPS("party1")==10,"pet or overkill")
assert(EchoLedgerPartyDPS("party2")==9,"pre-pull totem")
assert(EchoLedgerCurrentFight().damage==99)
event("UNIT_PET");attack("bearTotem",5,0)
assert(EchoLedgerPartyDPS("party2")==10,"summon lost on pet event")
local driver
for _,v in ipairs(frames) do if v.scripts.OnUpdate and v.scripts.OnEvent then driver=v end end
SlashCmdList.ECHOLEDGERPANEL("clean")
driver.scripts.OnUpdate(driver,.55)
local box=EchoLedger_party.cells[2].dpsBox
assert(box.total==50 and box.rate==10,"party panel "..tostring(box.total).." "..tostring(box.rate))
group.party1="new";group.partypet1=nil;event("PARTY_MEMBERS_CHANGED")
attack("wolf",999,0);attack("new",25,0)
assert(EchoLedgerPartyDPS("party1")==5)
event("PLAYER_REGEN_ENABLED")
local rate,_,last=EchoLedgerPartyDPS("party1")
assert(last and rate==5)
event("PLAYER_REGEN_DISABLED")
assert(EchoLedgerPartyDPS("party1")==0)
local start=now
for i=1,36000 do
 now=start+i/10
 attack("me",11,1)
 if i%20==0 then
    send("SPELL_HEAL","me",nil,0,"me",nil,0,33,"Heal",8,15,5)
    send("SWING_DAMAGE","mob",nil,0,"me",nil,0,7,0,1)
    send("SPELL_CAST_SUCCESS","me",nil,0,"enemy",nil,0,200404,"Fire Brand")
 end
end
local t=EchoLedgerCurrentFight()
local totals={360000,18000,12600,t.procCount}
assert(t.procCount>0)
event("PLAYER_REGEN_ENABLED")
SlashCmdList.ECHOLEDGERPANEL("report")
local f=EchoLedgerCombatReport
local framesBefore=#frames
for k=1,4 do
 click(f.metrics[k])
 local raw,shown=0,0
 for i,n in pairs(log.reports[1].graph[k]) do assert(i<=60);raw=raw+n end
 for _,b in ipairs(f.bins) do if b:IsShown() then shown=shown+b.amount end end
 assert(raw==totals[k] and shown==raw,k.." graph mismatch "..raw.." "..shown)
end
for i=1,300 do click(f.switch);click(f.metrics[i%4+1]) end
assert(#frames==framesBefore,"graph allocated new frames")
click(f.older);assert(f.index==2)
log.reports[2].graph=nil;click(f.metrics[1])
assert(f.bins[1].stage and f.bins[1].amount==99 and not f.canSwitch)
print("36000 hits, 1800 heals, 1800 incoming hits, 1800 procs, 300 switches and roster changes passed")
""")

vm.execute("""
local log=EchoLedgerCombatLog()
local f=EchoLedgerCombatReport
local function click(b)b.scripts.OnClick(b,"LeftButton") end
function SendChatMessage()error("Unexpected send") end
local function hit(n)
 send("SPELL_DAMAGE","me",nil,0,"enemy","Target",0,10,"Bolt",8,n,0,8)
end
local seed=191
local function roll()
 seed=(seed*48271)%2147483647
 return seed
end
for j=1,240 do
 event("PLAYER_REGEN_DISABLED")
 local total=0
 for i=1,1+roll()%80 do
    local n=roll()%50000
    now=now+(j%8==1 and 0 or roll()%250/100)
    hit(n);total=total+n
 end
 if j%5==1 then now=now+900 end
 event("PLAYER_REGEN_ENABLED")
 f.byStage=false
 SlashCmdList.ECHOLEDGERPANEL("report")
 click(f.metrics[1])
 local shown=0
 for _,b in ipairs(f.bins) do
    if b:IsShown() then
        shown=shown+b.amount
        assert(b.rate>=0 and b.rate<math.huge and b.w>0)
    end
 end
 assert(shown==total,"lost graph data in encounter "..j)
 if j%12==0 then
    click(f.switch);assert(f.bins[1].amount==total)
    for i=1,7 do click(EchoLedgerMeter.tabs[i]) end
 end
end
assert(#log.reports==30)
log.reports[1].graph={step="bad"}
click(f.metrics[2]);assert(not f.canSwitch and f.bins[1].stage)
print("240 randomized encounters, timing boundaries, idle gaps, all meter tabs and damaged graph metadata passed")
""")
