from pathlib import Path
from test_customization import vm

layout = Path("EchoLedger/Layout.lua").read_text(encoding="utf-8-sig")
vm.execute("""
local types={WARRIOR=1,DEATHKNIGHT=6,ROGUE=3,DRUID=3}
function UnitClass()return CLASS,CLASS end
function UnitName(u)return u or "Player" end
function UnitPowerType(u)return u=="pet" and 2 or types[CLASS] or 0 end
function UnitExists(u)return u~="pet" or hasPet end
function GetNumShapeshiftForms()return forms end
function GetShapeshiftForm()return forms>0 and 1 or 0 end
function GetShapeshiftFormInfo(i)return "icon","Form "..i,i==1,true end
function GetShapeshiftFormCooldown()return 0,0 end
function GetPetHappiness()return 3 end
function GetPetActionInfo(i)return "Command "..i,"","peticon",false,false,true,i==3 end
function GetPetActionCooldown(i)return now-1,i==2 and 5 or 0 end
function GetRuneType(i)return math.ceil(i/2) end
function GetRuneCooldown(i)return now-2,10,i%2==1 end
function GetItemCount(id)return 11 end
function GetComboPoints()return 3 end
function GetSpellCooldown(n)return now-1,10,1 end
function GetSpellInfo(id)return "Spell"..id,nil,"testicon" end
for i=1,10 do
 _G["PetActionButton"..i]={Click=function()end}
 _G["ShapeshiftButton"..i]={Click=function()end}
end
""")
for cls, first in dict(HUNTER=3044, WARLOCK=172, DRUID=774, DEATHKNIGHT=49576,
                       PRIEST=17, MAGE=122, WARRIOR=100, PALADIN=642,
                       ROGUE=5277, SHAMAN=324).items():
    vm.globals().CLASS=cls
    vm.globals().firstSpell=first
    vm.execute("""
    hasPet=CLASS=="HUNTER" or CLASS=="WARLOCK" or CLASS=="DEATHKNIGHT"
    forms=(CLASS=="WARRIOR" or CLASS=="DRUID" or CLASS=="PALADIN") and 3 or 0
    EchoLedgerFights=nil
    """)
    vm.execute(layout)
    vm.execute("""
    local driver=frames[#frames];driver.scripts.OnEvent()
    local cmd=SlashCmdList.ECHOLEDGERPANEL
    local function click(b)b.scripts.OnClick(b,"LeftButton") end
    local hud=EchoLedgerFights.meter.hud
    assert(hud.watch[1]==firstSpell and #hud.watch==6,CLASS)
    cmd("clean");cmd("class")
    local e=EchoLedgerOptions
    assert(e.heading.caption:find("Class tools") and e.nav.Pet)
    assert((e.nav.Totems~=nil)==(CLASS=="SHAMAN"))
    if CLASS=="SHAMAN" then click(e.rows[1].value) end
    click(e.nav["Pet actions"]);click(e.rows[1].value)
    click(e.nav.Forms);click(e.rows[1].value)
    click(e.apply)
    local f=EchoLedger_classHUD
    assert(not f.hidden and f.title.caption,CLASS)
    local p=EchoLedger_petCommands
    if hasPet then
      assert(not p.hidden and p.classCells[2].time.caption=="4")
      assert(p.classCells[2].hit.clickbutton==PetActionButton2)
      assert(p.classCells[2].hit.state:find("pet"))
      assert(not p.classCells[3].strip.hidden)
      if CLASS=="HUNTER" then assert(EchoLedger_pet.name.caption:find("Happy")) end
      hasPet=false;now=now+.3;driver.scripts.OnUpdate(driver,.3)
      assert(p.hidden and EchoLedger_pet.hidden)
    else assert(p.hidden) end
    if forms>0 then
      assert(not EchoLedger_formCommands.hidden and EchoLedger_formCommands.classCells[1].hit.clickbutton==ShapeshiftButton1)
    else assert(EchoLedger_formCommands.hidden) end
    if CLASS=="ROGUE" or CLASS=="DRUID" then
      assert(f.slotsShown==5 and f.classCells[3].lit and not f.classCells[4].lit)
    elseif CLASS=="DEATHKNIGHT" then
      assert(f.classCells[1].time.caption=="B" and f.classCells[2].time.caption=="8")
    else assert(f.classCells[1].time.caption=="9",CLASS) end
    if CLASS=="WARLOCK" then assert(f.title.caption:find("Shards 11")) end
    if CLASS=="MAGE" then
      local oldBuff=UnitBuff
      function UnitBuff(u,i)if i==1 then return "Spell122",nil,"active",nil,nil,20,now+12 end end
      f.buffDue=0;now=now+.25;driver.scripts.OnUpdate(driver,.25)
      assert(f.classCells[1].time.caption=="12")
      UnitBuff=oldBuff
      local oldKnown,oldInfo=IsSpellKnown,GetSpellInfo
      function IsSpellKnown()return false end
      function GetSpellInfo(id)if type(id)=="number" then return oldInfo(id) end end
      f.buffDue=0;f.abilityDue=0;now=now+.25;driver.scripts.OnUpdate(driver,.25)
      assert(f.classCells[1].icon.hidden)
      IsSpellKnown,GetSpellInfo=oldKnown,oldInfo
    end
    EchoLedgerFights.meter.page=9
    now=now+.6;driver.scripts.OnUpdate(driver,.6)
    cmd("restore");assert(f.hidden and p.hidden)
    """)
    print(cls, "passed")
