"""Secure class HUD bindings, editor isolation, combat deferral and pet state."""
from pathlib import Path
from test_panels import vm

vm.execute("""
local create=CreateFrame
function CreateFrame(...)
    local b=create(...)
    function b:EnableKeyboard(v)self.keyboard=v end
    return b
end
local used={}
function SetOverrideBindingClick(owner,_,key,target)
    assert(not testingCombat)
    used[key]={owner,target}
end
function ClearOverrideBindings(owner)
    assert(not testingCombat)
    for k,v in pairs(used) do if v[1]==owner then used[k]=nil end end
end
function GetBindingAction(k,over)
    if over and used[k] then return "CLICK "..used[k][2]..":LeftButton" end
    return k=="W" and "MOVEFORWARD" or ""
end
local shift=false
function IsShiftKeyDown()return shift end
function IsControlKeyDown()return false end
function IsAltKeyDown()return false end
function bindPart(part,i,key,finish)
    SlashCmdList.ECHOLEDGERPANEL("bind")
    local q=EchoLedgerQuickBind
    for _,cell in ipairs(q.cells) do
        if cell.active and cell.part==part and cell.index==i then
            cell.scripts.OnEnter(cell)
            q.scripts.OnKeyDown(q,key)
            q.scripts.OnKeyDown(q,finish or "ENTER")
            return
        end
    end
    error("Missing bind slot "..part..i)
end
function checkBinding(f,i)
    bindPart(f.key,i,"W")
    assert(not used.W)
    shift=true
    bindPart(f.key,i,"J")
    shift=false
    local k="SHIFT-J"
    assert(used[k] and used[k][2]=="EchoLedgerClassKey_"..f.key.."_"..i,f.key)
    bindPart(f.key,i,"K","ESCAPE")
    assert(not used.K and used[k])
    bindPart(f.key,i,"BACKSPACE")
    assert(not used[k])
end
function enableControls()
    SlashCmdList.ECHOLEDGERPANEL("")
    local e=EchoLedgerOptions
    clickClass(e.home.links["Class UI"])
    clickClass(e.rows[3].value)
    clickClass(e.apply)
end
function clickClass(b)b.scripts.OnClick(b,"LeftButton")end
function IsSpellKnown(id)return id==36936 or id==1784 or id==15473 or id==883 or id==688 or id==31687 or id==48266 end
function GetSpellInfo(id)return "Spell"..id,nil,"icon"..id end
function InCombatLockdown()return testingCombat end
function HasMultiCastActionPage(p)return p<=3 end
function GetMultiCastTotemSpells(i)return 1000+i,2000+i end
MultiCastActionBarFrame.currentPage=1
for i=1,4 do
 local n=5-i
 _G["MultiCastSlotButton"..i]={GetID=function()return n end,actionButton={element=n}}
end
function ActionButton_CalculateAction(b)return 132+b.element end
local assigned={[133]=1001}
function SetMultiCastSpell(a,id)assert(not testingCombat);assigned[a]=id end
function GetActionInfo(a)if assigned[a] then return "spell",assigned[a] end end
local driver,events
for _,f in ipairs(frames) do
 if f.scripts.OnUpdate and f.scripts.OnEvent then driver=f
 elseif f.scripts.OnEvent then events=f end
end
local function step()driver.scripts.OnUpdate(driver,.55)end
events.scripts.OnEvent(nil,"SPELLS_CHANGED");step()
enableControls()
local row=EchoLedgerClass_SHAMAN_skills
assert(row.controlsBound and not row.demo)
checkBinding(row,1);checkBinding(row,5);checkBinding(row,8)
-- A cleared key is still installed until Enter commits the draft.
bindPart(row.key,2,"J")
SlashCmdList.ECHOLEDGERPANEL("bind")
local q=EchoLedgerQuickBind
local function press(i,key)
    for _,cell in ipairs(q.cells) do
        if cell.active and cell.part==row.key and cell.index==i then
            cell.scripts.OnEnter(cell);q.scripts.OnKeyDown(q,key);return
        end
    end
    error("missing class slot")
end
press(2,"BACKSPACE");press(1,"J");press(1,"ENTER")
local hit=row.cells[1].hit
assert(used.J and used.J[1]==hit,"same-session reassignment failed")
assert(hit.type1=="spell" and hit.spell1=="Spell1001")
for i=5,8 do assert(row.cells[i].hit.spell1==GetSpellInfo(row.ids[i])) end
testingCombat=true
hit.scripts.PostClick(hit,"RightButton")
clickClass(EchoLedgerTotemPicker.buttons[3])
step()
assert(assigned[133]==1001 and hit.spell1=="Spell1001")
testingCombat=false
events.scripts.OnEvent(nil,"PLAYER_REGEN_ENABLED");step();step()
assert(assigned[133]==2001 and hit.spell1=="Spell2001")
SlashCmdList.ECHOLEDGERPANEL("")
assert(hit.hidden and not hit.type1 and not hit["*type1"] and not used.J)
clickClass(EchoLedgerOptions.home.links["Class UI"])
clickClass(EchoLedgerOptions.rows[1].value)
assert(not EchoLedgerClass_WARRIOR_skills.cells[1].hit)
clickClass(EchoLedgerOptions.cancel)
assert(hit.type1=="spell" and not hit.hidden and used.J[1]==hit)
assert(hit["*type1"]=="spell" and hit["*spell1"]==hit.spell1)
SlashCmdList.ECHOLEDGERPANEL("presets")
clickClass(EchoLedgerOptions.rows[3].value)
clickClass(EchoLedgerOptions.apply)
assert(used.J and used.J[1]==hit,"visual preset dropped active key")
bindPart(row.key,1,"BACKSPACE")
function UnitClass()return testClass,testClass end
function GetNumShapeshiftForms()return testClass=="DRUID" and 8 or 2 end
function GetShapeshiftFormInfo(i)return "icon"..i,"form"..i,i==1,true end
function RegisterStateDriver(f,k,v)f.state=v end
function UnregisterStateDriver(f,k)f.state=nil end
function GetPetActionInfo(i)return "command"..i,nil,"pet"..i,false,false,true,i==3 end
function GetPetActionCooldown()return 0,0 end
function UnitExists(u)return true end
for i=1,10 do
    _G["ShapeshiftButton"..i]={Click=function()end}
    _G["PetActionButton"..i]={Click=function()end}
end
""")

vm.execute("PetActionButton10=nil")
layout = Path("EchoLedger/Layout.lua").read_text(encoding="utf-8-sig")
for name in ("DRUID","WARRIOR","PALADIN","HUNTER","WARLOCK","MAGE","DEATHKNIGHT","ROGUE","PRIEST"):
    vm.globals().testClass = name
    vm.execute("EchoLedgerFights=nil")
    vm.execute(layout)
    vm.execute("""
    frames[#frames].scripts.OnEvent()
    enableControls()
    local f=_G["EchoLedgerClass_"..testClass.."_skills"]
    assert(f.controlsBound,testClass)
    checkBinding(f,1)
    if f.forms then
        assert(f.count==GetNumShapeshiftForms())
        for i=1,f.count do
            local b=f.cells[i]
            assert(b.hit.type1=="click" and b.hit.clickbutton==_G["ShapeshiftButton"..i])
        end
    elseif f.commands then
        checkBinding(f,13)
        assert(#f.commands==10 and f.commands[3].art=="pet3")
        for i,b in ipairs(f.commands) do
            assert(b.hit.state=="[pet] show; hide")
            if i==10 then
                assert(b.hit.type1=="pet" and not b.hit.type2 and not b.hit["*type2"])
                assert(b.hit.action==10)
            else
                assert(b.hit.type1=="click" and b.hit.type2=="click")
                assert(b.hit.clickbutton==_G["PetActionButton"..i])
            end
        end
    else
        assert(f.cells[1].hit.spell1==GetSpellInfo(f.ids[1]) and not f.cells[2].ready)
    end
    """)
