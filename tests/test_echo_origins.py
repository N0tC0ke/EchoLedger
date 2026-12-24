from test_live import vm

vm.execute("""
event("PLAYER_REGEN_DISABLED")
local function hit(target,id,name)
    send("SPELL_DAMAGE","me",nil,0,target,nil,0,id,name,4,50)
end
hit("a",10,"Bolt");hit("b",11,"Shock")
send("SPELL_CAST_SUCCESS","me",nil,0,"a",nil,0,200404,"Fire Brand")
send("SPELL_AURA_APPLIED","me",nil,0,"a",nil,0,200404,"Fire Brand")
hit("a",200404,"Fire Brand");hit("b",200404,"Fire Brand")
now=now+1
hit("a",11,"Shock")
send("SPELL_PERIODIC_DAMAGE","me",nil,0,"a",nil,0,200404,"Fire Brand",4,30)
hit("a",10,"Bolt");hit("a",200404,"Fire Brand")
local r=EchoLedgerCurrentFight().echoes[200404]
assert(r[2]==180 and r.links.Bolt.damage==80 and r.links.Bolt.casts==1)
assert(r.links.Shock.damage==50 and r.links.Shock.direct==1)
event("PLAYER_REGEN_ENABLED")
assert(not r.targets)
""")
