"""Exercise late and detached Ebonhold HUD frames without hiding shared controls."""
from test_panels import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
local driver
for _,f in ipairs(frames) do
    if f.scripts.OnUpdate and f.scripts.OnEvent then driver=f end
end
local function tick()
    now=now+.65
    driver.scripts.OnUpdate(driver,.65)
end
local function parentable(f,parent)
    f.parent=parent
    function f:GetParent()return self.parent end
    function f:SetParent(p)assert(not InCombatLockdown());self.parent=p end
    function f:IsVisible()
        local p=self
        while p and p~=UIParent do
            if p.hidden then return false end
            p=p.parent
        end
        return true
    end
    return f
end
local function root(p)return parentable({},p or UIParent) end
cmd("restore")
local native={"DragonUIPlayerCastbarContainer","DragonUITargetCastbarContainer",
    "DragonUIFocusCastbarContainer","DragonUIGCDBar","CompactPartyFrame",
    "EbonholdEditModeActionBar1","EbonholdEditModeXPBar","ActionBarUpButton",
    "ActionBarDownButton","DragonUI_StanceHolder","EchoJournalMicroButton",
    "ToolbeltMicroButton","MultiCastRecallSpellButton","FriendsMicroButton"}
for _,id in ipairs(native) do _G[id]=root() end
local base,rows=root(),root()
_detalhes={tabela_instancias={{baseframe=base,rowframe=rows,ativa=true}}}
local nested=root(CompactPartyFrame)
local meter=parentable(EchoLedgerMeter,nested)
local saved=meter:IsShown()
local chat=root()
ChatFrame7=chat;chat.editBox=root(root(chat))
local originalInput=chat.editBox.parent
local buffs=parentable(BuffFrame,nested)
local deck=root(EbonholdEditModeActionBar1)
ActionButton11=deck
local prompt=root(ToolbeltMicroButton)
ProjectEbonholdToolbeltMenu=prompt
ProjectEbonholdPerkFrame=root()
local function check()
    for _,id in ipairs(native) do assert(not _G[id]:IsVisible(),id) end
    assert(not base:IsVisible() and not rows:IsVisible() and _detalhes.tabela_instancias[1].ativa)
    assert(not deck:IsVisible() and deck.parent==EbonholdEditModeActionBar1)
    assert(meter.parent==UIParent and meter:IsShown()==saved)
    assert(buffs.parent==UIParent and chat.editBox.parent==UIParent and not chat:IsVisible())
    assert(prompt:IsVisible() and ProjectEbonholdPerkFrame:IsVisible())
end
local function restored()
    for _,id in ipairs(native) do assert(_G[id].parent==UIParent,id) end
    assert(meter.parent==nested and buffs.parent==nested and chat.editBox.parent==originalInput)
    assert(base.parent==UIParent and rows.parent==UIParent and prompt.parent==ToolbeltMicroButton)
end
cmd("beta");check()
local late=root()
_detalhes.tabela_instancias[2]={baseframe=late}
DragonUIPlayerCastbarContainer:SetParent(UIParent)
tick();check();assert(not late:IsVisible())
-- A frame refusing to change parent must be reported, then clear when fixed.
local stubborn=root()
local set=stubborn.SetParent
function stubborn:SetParent()end
DragonUI_LowHPAlertFlash=stubborn
local function reported()
    local state=cmd("hudcheck")
    assert(state.native>=#native and state.ledger>0 and EchoLedgerHUDCheck:IsShown())
    for _,s in ipairs(state.issues) do if s:find("DragonUI_LowHPAlertFlash",1,true) then return true end end
end
assert(reported())
stubborn.SetParent=set
assert(not reported() and not stubborn:IsVisible())
cmd("beta");restored();assert(late:IsVisible() and EchoLedgerHUDCheck.hidden)
for i=1,5 do cmd("beta");check();cmd("beta");restored() end
-- Native aliases must not park a live Ledger panel.
DragonUIGCDBar=meter
cmd("beta");assert(meter.parent==UIParent and meter:IsShown()==saved)
cmd("beta");assert(meter.parent==nested)
-- A Clean view host stays hidden even when the Beta mask is removed.
DragonUIGCDBar=root()
buffs.parent=PlayerFrame
cmd("clean")
local first=EchoLedger_bar1:IsShown()
local hp=EchoLedger_player:IsShown()
local input=EchoLedger_chat:IsShown()
cmd("beta")
assert(buffs.parent==UIParent and Minimap.parent==EchoLedger_map)
assert(EchoLedger_bar1:IsShown()==first and EchoLedger_player:IsShown()==hp)
assert(EchoLedger_chat:IsShown()==input)
cmd("beta")
assert(buffs.parent==UIParent and PlayerFrame.parent.hidden)
cmd("restore")
assert(buffs.parent==PlayerFrame and Minimap.parent==MinimapCluster)
""")
print("HUD isolation, native reattachment, diagnostics and repeated restoration passed.")
