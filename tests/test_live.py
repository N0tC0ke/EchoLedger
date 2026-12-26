from test_ledger import vm,Path
vm.execute("""
-- Exercise persistent archives explicitly. Session-only behavior has a separate fixture.
EchoLedgerFights={meter={saveCombat=true}}
UIParent={GetHeight=function()return 768 end}
frames={}
function CreateFrame()
 local f={scripts={}}
 frames[#frames+1]=f
 function f:SetScript(k,fn) self.scripts[k]=fn end
 function f:RegisterEvent()end
 return f
end
active=2;staged=3;freePoints=1
function GetUnspentTalentPoints(inspect,pet,group)
 assert(inspect==false and pet==false and group==1)
 return freePoints
end
ProjectEbonhold={ClassTree={loaded=true,owned={},pending={[31601]=true},OwnClassId=function()return 7 end,Level=function(id)assert(id==7);return 12 end}}
function GetTalentTabInfo(i) return ({"Elemental","Enhancement","Restoration"})[i],"icon",i==1 and active or 0,nil,staged end
function GetTalentInfo(i) return "Convection",nil,1,2,i==1 and active or 0,5,nil,nil,staged end
load={id=0,name="Run",nodes={[31600]=1}}
EbonAPI={State={GetLoadout=function()return load end,GetAsh=function()return {committed=110000,spendable=70000} end,
GetPools=function()return {shard={spendable=10},essence={spendable=20},artisan={spendable=30}}end},
Ebonhold={PerkFrame=function()return panel end}}
EbonAPI.State.WatchEchoes=function()watched=true end
EbonAPI.State.GetOwned=function()return owned end
EbonAPI.State.GetLocked=function()return locked end
""")
vm.execute(Path('EchoLedger/Live.lua').read_text(encoding='utf-8-sig'))
vm.execute("""
function event(e)frames[1].scripts.OnEvent(nil,e)end
function tick(d)frames[1].scripts.OnUpdate(nil,d)end
event("PLAYER_ENTERING_WORLD");tick(.3);assert(#frames==1 and watched)
staged=4
local _,talents=EchoLedgerReadTalents()
assert(talents[564]==2)
active=3;freePoints=0;event("PLAYER_TALENT_UPDATE");tick(.4)
local _,learned=EchoLedgerReadTalents()
assert(learned[564]==3)
panel={IsShown=function()return false end}
owned={perks={{spellId=200004,stack=2}}}
locked={perks={{spellId=200452,stack=1}}}
tick(1.5)
assert(select(5,EchoLedgerHUDValues())==3)
locked.perks[2]={spellId=200004,stack=3}
tick(1.5);assert(select(5,EchoLedgerHUDValues())==4)
owned=nil;tick(1.5);assert(select(5,EchoLedgerHUDValues())==4)
owned={perks={}};locked.perks={}
SlashCmdList.ECHOLEDGERLIVE("status");assert(last:find("0 Echo entries"))
owned.perks={{spellId=200404,stack=1}}
function UIParent:GetWidth()return 1280 end
function UIParent:GetEffectiveScale()return .8 end
function GetSpellInfo(id)if id==12 then return "Searing Bolt",nil,"spell_fire_searingtotem" end if id==10 then return "Lightning Bolt",nil,"spell_nature_lightning" end return "Fire Brand" end
function UnitGUID(u)return u=="pet" and "pet" or "me" end
function GetTime()return now end
function GetSpellCritChance(i)return i+1.23 end
function GetCombatRatingBonus()return 5 end
function GetDodgeChance()return 6 end
GetParryChance=GetDodgeChance;GetBlockChance=GetDodgeChance
function GetSpellBonusHealing()return 190 end
function GetInventoryItemLink(_,i)if i==1 then return "|Hitem:123:0" end end
EbonAPI.Character={GetStats=function()return {health=1050,power=2380,intellect=185,spellPower={[3]=334,[4]=320}} end}
function time()return 1800000000+now end
function UnitDetailedThreatSituation()return true,3,100,100,4260 end
now=100
tick(2);tick(.4)
function send(...)frames[1].scripts.OnEvent(nil,"COMBAT_LOG_EVENT_UNFILTERED",now,...)end
event("PLAYER_REGEN_DISABLED")
send("SPELL_DAMAGE","other",nil,0,"target",nil,0,200404,"Fire Brand",4,999)
send("SPELL_DAMAGE","me",nil,0,"target",nil,0,200404,"Fire Brand",4,100,10,4,0,0,0,true)
send("SPELL_CAST_SUCCESS","me",nil,0,"target",nil,0,200404,"Fire Brand")
send("SPELL_PERIODIC_DAMAGE","me",nil,0,"target",nil,0,12345,"Fire Brand",4,30)
send("SWING_DAMAGE","me",nil,0,"target",nil,0,80,-1,1,0,0,0,true)
send("SPELL_DAMAGE","me",nil,0,"target",nil,0,10,"Lightning Bolt",4,50)
send("SPELL_SUMMON","me",nil,0,"totem",nil,0,11,"Totem",4)
send("SPELL_DAMAGE","totem",nil,0,"target",nil,0,12,"Searing Bolt",4,20)
local fight=EchoLedgerCurrentFight()
assert(fight.echoes[200404].schools[4]==120 and not fight.skills["SFire Brand"])
assert(fight.skills["SAuto attack"].schools[1]==80 and fight.skills["PSearing Bolt"].schools[4]==20)
send("SWING_DAMAGE","enemy",nil,0,"me",nil,0,180,0,1,6,20,10,false)
send("SPELL_DAMAGE","enemy",nil,0,"me",nil,0,17,"Fireball",4,70,0,4,10,0,12)
send("SWING_MISSED","enemy",nil,0,"me",nil,0,"DODGE")
send("SPELL_HEAL","me",nil,0,"me",nil,0,33,"Healing Wave",8,100,25)
assert(fight.skills["SLightning Bolt"].spellId==10 and fight.skills["PSearing Bolt"].spellId==12)
assert(not fight.skills["SAuto attack"].spellId and not fight.support.TMelee.spellId)
assert(fight.support.TFireball.spellId==17 and fight.support["HHealing Wave"].spellId==33)
assert(fight.procIds["Fire Brand cast"]==200404)
send("SPELL_PERIODIC_HEAL","me",nil,0,"ally",nil,0,34,"Riptide",8,80,10)
send("SPELL_HEAL","ally",nil,0,"me",nil,0,35,"Heal",8,60,10)
now=110;event("PLAYER_REGEN_ENABLED");tick(2)
local d,h,t,e=EchoLedgerHUDValues()
assert(d==27 and h==14.5 and t==25 and e==12)
""")
vm.execute('tick(.4)')
vm.execute('event("PLAYER_REGEN_ENABLED");assert(#EchoLedgerFights==1);tick(.4)')
vm.execute('tick(.4)')
vm.execute('''
function UnitAffectingCombat()return true end
event("PLAYER_REGEN_DISABLED")
send("SPELL_DAMAGE","me",nil,0,"target",nil,0,10,"Lightning Bolt",4,50)
send("SPELL_DAMAGE","me",nil,0,"target",nil,0,200404,"Fire Brand",4,160)
send("SPELL_HEAL","me",nil,0,"me",nil,0,33,"Healing Wave",8,100,25)
now=110.1;tick(.1)
''')
vm.execute('''
send("SPELL_DAMAGE","me",nil,0,"target",nil,0,10,"Lightning Bolt",4,70)
now=110.2;tick(.1);now=110.3;tick(.1)
local hitTime,amount=EchoLedgerHUDHit()
assert(amount==70 and hitTime==110.1)
''')
vm.execute('event("PLAYER_REGEN_DISABLED");now=111;event("PLAYER_REGEN_ENABLED");assert(#EchoLedgerFights==2 and EchoLedgerFights[1]~=EchoLedgerFights[2])')
vm.execute("""
owned.perks={{spellId=200237,stack=1},{spellId=200404,stack=1}}
function GetSpellInfo(id) return id==200237 and "Temporal Flow" or "Fire Brand" end
SlashCmdList.ECHOLEDGERLIVE("status")
local starts={}
function GetSpellCooldown(n)return starts[n],n=="Bolt" and 1.5 or 6,1 end
local function cast(unit,n,t)
 now=t;starts[n]=t
 frames[1].scripts.OnEvent(nil,"UNIT_SPELLCAST_SUCCEEDED",unit,n)
 now=t+.2;tick(.2)
end
now=113;event("PLAYER_REGEN_DISABLED")
cast("pet","Shock",113)
cast("player","Bolt",113.3)
now=113.8;tick(.3)
assert(EchoLedgerProcRows()[1].count==0)
cast("player","Shock",114)
cast("player","Nova",114.5)
cast("player","Chain",115.2)
send("SPELL_AURA_APPLIED","me",nil,0,"me",nil,0,200404,"Fire Brand")
send("SPELL_CAST_SUCCESS","me",nil,0,"me",nil,0,200404,"Fire Brand")
send("SPELL_PERIODIC_DAMAGE","me",nil,0,"target",nil,0,200404,"Fire Brand",4,30)
local rows=EchoLedgerProcRows()
assert(#rows==3 and rows[1].count==2 and rows[2].count==1 and rows[3].count==1)
send("SPELL_AURA_REFRESH","me",nil,0,"target",nil,0,200404,"Fire Brand")
send("SPELL_DAMAGE","me",nil,0,"target",nil,0,200404,"Fire Brand",4,10)
send("SPELL_DAMAGE","other",nil,0,"target",nil,0,200404,"Fire Brand",4,10)
event("PLAYER_REGEN_ENABLED")
assert(EchoLedgerFights[3]:find("200404,40,2,1,2,1") and EchoLedgerFights[3]:find("200237,0,0,0,0,0,2"))
assert(EchoLedgerFights.procHistory[3]["Temporal Flow ~"]==2)
event("PLAYER_REGEN_DISABLED")
local flow=EchoLedgerProcRows()[1]
assert(flow.count==0 and flow.total==2)
send("SPELL_DAMAGE","me",nil,0,"a",nil,0,10,"Lightning Bolt",4,50)
send("SPELL_DAMAGE","me",nil,0,"a",nil,0,10,"Lightning Bolt",4,50)
send("SPELL_DAMAGE","other",nil,0,"b",nil,0,10,"Lightning Bolt",4,50)
send("SPELL_DAMAGE","me",nil,0,"b",nil,0,10,"Lightning Bolt",4,50)
send("UNIT_DIED","other",nil,0,"a")
SlashCmdList.ECHOLEDGERPROCS("")
assert(last:find("0 / 2"))
event("PLAYER_REGEN_ENABLED")
""")
vm.execute("""
assert(EchoLedgerComboContext==nil)
SlashCmdList.ECHOLEDGERLIVE();tick(5);assert(#frames==1 and last:find("2 Echo entries"))
""")
print("Native Echo snapshots, combat, proc attribution and learned talents passed")
