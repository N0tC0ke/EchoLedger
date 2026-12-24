from test_modules import vm

vm.execute("""
local driver
for _,f in ipairs(frames) do if f.scripts.OnUpdate and f.scripts.OnEvent then driver=f end end
local function step(dt)now=now+dt;driver.scripts.OnUpdate(driver,dt) end
local amount=12640
local alt=407
LibStub={GetLibrary=function(_,name)
 if name=="SpecializedAbsorbs-1.0" then return {UnitTotal=function()return alt end} end
end}
function UnitGetTotalAbsorbs()return amount end
function UnitCastingInfo()return "Lightning Bolt",nil,nil,nil,(now-1)*1000,(now+1)*1000 end
SlashCmdList.ECHOLEDGERPANEL("clean")
local p=EchoLedger_player
step(6)
assert(not p.shieldText.hidden and p.shieldText.caption:find("+12640",1,true))
assert(not p.cast.hidden and p.castSpan<p.span and p.absorb.w<=p.span)
amount=0;step(.2)
assert(p.shieldText.hidden and p.absorb.hidden and p.castSpan==p.span)
UnitGetTotalAbsorbs=nil
DragonUI.UnitFrameLayersKit={absorb={Unit_Total=function()return 0 end}}
step(6);assert(not p.shieldText.hidden and p.shieldText.caption:find("+407",1,true))
alt=0;step(.2);assert(p.shieldText.hidden)
""")
print("Player shield label during casts, fallback values and depletion passed.")
