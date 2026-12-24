from test_modules import vm

vm.execute("""
local e=EchoLedgerOptions
local function click(b) b.scripts.OnClick(b,"LeftButton") end
assert(not e.nav.Beta and e.nav["HUD tools"] and e.nav["Class UI"])
local prior=EchoLedgerClassLayouts
for i,class in ipairs({"WARRIOR","PALADIN","HUNTER","ROGUE","PRIEST","DEATHKNIGHT","SHAMAN","MAGE","WARLOCK","DRUID"}) do
    SlashCmdList.ECHOLEDGERPANEL("classui")
    local r=e.rows[5]
    click(r.value)
    assert(e.picker:IsShown() and #e.picker.current.choices==10)
    e.picker:scroll(i-1-e.picker.offset)
    assert(not e.picker.options[i].hidden)
    click(e.picker.options[i]);assert(e.picker.hidden)
    click(e.rows[6].value)
    local last=0
    for _,key in ipairs({"buffs","power","resource","skills"}) do
        local f=_G["EchoLedgerClass_"..class.."_"..key]
        assert(f.demo and f.cfg.enabled and f.cfg.columns==f.count)
        assert(f.cfg.y>last)
        last=f.cfg.y+f.h*f.cfg.scale/UIParent:GetHeight()
    end
    local pet=_G["EchoLedgerClass_"..class.."_pet"]
    if pet then assert(pet.cfg.enabled and pet.cfg.x>.5) end
    click(e.cancel)
    assert(EchoLedgerClassLayouts==prior)
end
""")
