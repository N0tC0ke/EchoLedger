"""Read-only run, farm, affix and bounded impact summaries."""
from pathlib import Path
from lupa.lua51 import LuaRuntime

vm=LuaRuntime()
vm.execute("""
UI={}
function EchoLedgerModule(_,cb) cb(UI,{}) end
function GetTime()return 5 end
function GetSpellInfo(id)return "Echo "..id end
EbonAPI={
 Affixes={GetFromLink=function()return {familyId=4,rank=2,enchantId=5}end,
 IsLearnedReceived=function()return true end,IsLearned=function()return true end,
 GetLearned=function()return {{familyId=4,rank=1}}end},
 AffixLoot={Tomes=function()return {{echo=7,zone="Ashenvale",boss="Boss",zx=.25,zy=.15},{echo=8,zone="Other"}} end},
 State={GetActiveWishlist=function()return {echoes={{spellId=17,stacks=4}}}end},
 EchoCatalog={GroupKey=function(n)return n%10 end}}
""")
vm.execute((Path(__file__).resolve().parents[1]/"EchoLedger/UI/FieldData.lua").read_text(encoding="utf-8"))
vm.execute("""
local F=UI.field
assert(UI.protectAffix("item"))
F.allowSale=true
assert(not UI.protectAffix("item"))
local list={}
F.farm(list)
assert(#list==2 and list[1].wanted and list[1].detail:find("25.0, 15.0"))
F.family=7;list={}
F.farm(list);assert(#list==1)
for i=1,120 do
 UI.recordImpact({start=0,stop=10,damage=1000,owned={[11]=1},echoes=i%2==1 and {[11]={11,100}} or {}})
end
assert(#F.history==60)
list={};F.impact(list)
assert(list[1].value=="5.0%   5.0 DPS" and list[1].detail:find("30/60"))
EbonAPI=nil
for _,k in ipairs({"anvil","specs","survival","farm","wishlist","portals","impact","diagnostics"})do assert(F[k]({})) end
""")
from test_live import vm as live
live.execute("""
local cb,reads
reads=0
EbonAPI={On=function(self,event,fn)assert(event=="SERVER_PERKS");cb=fn end,
 State={WatchEchoes=function()end,GetOwned=function()reads=reads+1;return {perks={}} end,GetLocked=function()return {perks={}} end}}
event("PLAYER_ENTERING_WORLD");tick(2);tick(2)
assert(cb)
cb("SERVER_PERKS",{owned={{spellId=200004,stack=2}},locked={{spellId=200452,stack=3}}})
for i=1,15 do tick(1.1) end
assert(reads==1,reads)
assert(select(5,EchoLedgerHUDValues())==5)
""")
print("Checked event-driven ownership, bounded impact, upgrades, wishlist families and absent services")
