from pathlib import Path
from lupa.lua51 import LuaRuntime
vm=LuaRuntime()
vm.execute("""
SlashCmdList={}
DEFAULT_CHAT_FRAME={AddMessage=function(_,msg) last=msg end}
function UnitClass() return "Shaman","SHAMAN" end
function UnitLevel() return 20 end
function GetNumTalentTabs() return 3 end
function GetActiveTalentGroup() return 1 end
function GetTalentTabInfo(i) return ({"Elemental","Enhancement","Restoration"})[i],"icon",i==1 and 2 or 0 end
function GetNumTalents() return 1 end
function GetTalentInfo(i) return "Convection",nil,1,2,i==1 and 2 or 0,5 end
function GetTalentLink() return "|Htalent:564:1|h[Convection]|h" end
skillTreeNode31600={state="active"}
skillTreeNode31601={rankText={GetText=function() return "1/1" end}}
skillTreeNode2000={stackBadge={IsShown=function()return true end,count={GetText=function()return "7" end}}}
skillTreeNode31602={state="locked"}
""")
for file in ['Catalog.lua','EchoLedger.lua']:
 vm.execute(Path('EchoLedger',file).read_text(encoding='utf-8-sig'))
vm.execute('SlashCmdList.ECHOLEDGERSYNC()')
print(vm.globals().last)
assert vm.globals().EchoLedgerSnapshot=='EL1|SHAMAN|20|564:2|2000:7,31600:1,31601:1|4|0|END'
vm.execute('GetTalentLink=nil;EchoLedgerSnapshot=nil;SlashCmdList.ECHOLEDGERSYNC()')
assert vm.globals().EchoLedgerSnapshot
vm.execute('skillTreeNode31600=nil;skillTreeNode31601=nil;skillTreeNode2000=nil;SlashCmdList.ECHOLEDGERSYNC()')
assert vm.globals().EchoLedgerSnapshot=='EL1|SHAMAN|20|564:2||1|0|END'
vm.execute('GetTalentInfo=function()return nil end;EchoLedgerSnapshot=nil;SlashCmdList.ECHOLEDGERSYNC()')
assert vm.globals().EchoLedgerSnapshot is None
print('Game API simulation passed')
