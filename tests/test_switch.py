"""Use the client file order. SavedVariables arrive after the scripts."""
from pathlib import Path
from lupa.lua51 import LuaRuntime

for stock in (True, False):
    vm = LuaRuntime()
    vm.execute("""
    frames={};SlashCmdList={};UIParent={}; reloads=0
    DEFAULT_CHAT_FRAME={AddMessage=function(_,msg) last=msg end}
    function InCombatLockdown()return combat end
    function ReloadUI()reloads=reloads+1 end
    function CreateFrame()
        local f={scripts={}}
        function f:RegisterEvent()end
        function f:UnregisterEvent()end
        function f:SetScript(k,v)self.scripts[k]=v end
        frames[#frames+1]=f
        return f
    end
    """)
    for file in ("Catalog", "EchoLedger", "Live", "Layout"):
        vm.execute(Path("EchoLedger",file+".lua").read_text(encoding="utf-8-sig"),"EchoLedger")
    vm.globals().stock=stock
    vm.execute("""
    local f=frames[1]
    assert(#frames==1 and not EchoLedgerArchive and not SlashCmdList.ECHOLEDGERPANEL)
    f.scripts.OnEvent(f,"ADDON_LOADED","Other")
    assert(#frames==1)
    EchoLedgerFights={"kept",stockMode=stock,meter={page=4}}
    f.scripts.OnEvent(f,"ADDON_LOADED","EchoLedger")
    if stock then
        assert(#frames==1 and not EchoLedgerArchive and not EchoLedgerReadTalents)
        f.scripts.OnEvent(f,"PLAYER_ENTERING_WORLD")
        assert(last:find("/ledger on"))
        combat=true;SlashCmdList.ECHOLEDGERPANEL("switch")
        assert(reloads==0 and EchoLedgerFights.stockMode)
        combat=false;SlashCmdList.ECHOLEDGERPANEL("on")
        assert(reloads==1 and not EchoLedgerFights.stockMode)
    else
        assert(EchoLedgerArchive and EchoLedgerReadTalents and SlashCmdList.ECHOLEDGERPANEL)
        EchoLedgerSwitch()
        assert(EchoLedgerFights.stockMode and reloads==1)
    end
    assert(EchoLedgerFights[1]=="kept" and EchoLedgerFights.meter.page==4)
    """)
