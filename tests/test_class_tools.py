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
    local function changeMode()
        local v=e.rows[1].option
        click(e.rows[1].value);click(e.picker.options[v.index%#v.choices+1])
    end
    if CLASS=="SHAMAN" then changeMode() end
    click(e.nav["Pet actions"]);changeMode()
    click(e.nav.Forms);changeMode()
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
    local oldBuff=UnitBuff
    local ids={WARRIOR=46916,PALADIN=31884,HUNTER=13165,ROGUE=1784,PRIEST=17,
        DEATHKNIGHT=59052,SHAMAN=53817,MAGE=48108,WARLOCK=17941,DRUID=16870}
    function UnitBuff(u,i)
        if u~="player" then return end
        if i==1 then return "Other",nil,"misc",1,nil,0,0 end
        if i==2 then return "Proc",nil,"art",4,nil,14,now+9,"player",nil,nil,ids[CLASS] end
        if i==3 then return "Spell"..firstSpell,nil,"rank",1,nil,0,0 end
    end
    cmd("");click(e.home.links["Class UI"])
    local original=hud.watch[1]
    click(e.rows[1].value)
    for name,id in pairs(ids) do
        local prefix="EchoLedgerClass_"..name.."_"
        local row=_G[prefix.."buffs"]
        assert(row and row.demo and not row.hidden and row.ids[1]==id)
        assert(row.scaleHandle and row.grip and row.title.caption:find("PREVIEW"))
        assert(not row.cells[1].hit and not row.cells[1].scripts.OnClick)
        assert(_G[prefix.."power"].demo and _G[prefix.."skills"].demo)
    end
    assert(EchoLedgerClass_ROGUE_resource.count==5 and EchoLedgerClass_DRUID_resource.count==5)
    assert(EchoLedgerClass_DEATHKNIGHT_resource.cells[2].value.caption=="7")
    assert(EchoLedgerClass_SHAMAN_skills.ids[8]==36936)
    assert(EchoLedgerClass_MAGE_resource.ids[1]==122)
    click(e.rows[2].pick);e.picker:scroll(2);click(e.picker.options[11])
    assert(EchoLedgerClass_ROGUE_resource.hidden and not EchoLedgerClass_DRUID_resource.hidden)
    click(e.main);assert(EchoLedgerClass_DRUID_resource.hidden and hud.watch[1]==original)
    click(e.home.links["HUD tools"]);click(e.rows[3].value);click(e.apply)
    assert(f.auraCount==2 and f.auraCells[1].stack.caption=="4",CLASS)
    assert(f.auraCells[1].clock.caption=="9" and f.auraCells[2].art=="rank",CLASS)
    assert(f.auraCells[2].clock.caption=="" and f.auraCells[3].hidden)
    UnitBuff=oldBuff
    cmd("restore")
    """)
    print(cls, "passed")
