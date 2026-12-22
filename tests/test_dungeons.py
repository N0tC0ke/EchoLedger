from test_modules import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
local function click(b,mouse) b.scripts.OnClick(b,mouse or "LeftButton") end
local opens=0
function ToggleLFDParentFrame() opens=opens+1 end
function GetLFDChoiceOrder() return {-1,1,2,3,4,5,6,7,8,9,10,10} end
function GetLFGDungeonInfo(id) return ("Keep %02d"):format(id),1,id==1 and 80 or 1,80 end
function UnitLevel() return 24 end
function GetLFGMode() return "queued" end
function GetLFGRoles() return false,true,false,true end
function GetLFGQueueStats() return true,0,1,1,2,nil,nil,150,nil,nil,nil,45,GetTime()-61 end
function GetNumSavedInstances() return 1 end
function GetSavedInstanceInfo() return "Vault",123,3660,1,true,false,nil,true,10,"Normal" end
cmd("clean");cmd("dungeons")
local f=EchoLedgerDungeons
assert(f:IsShown() and f.pages==2 and f.roles.caption:find("Tank"))
assert(f.status.caption:find("1:01") and f.status.caption:find("0:45") and f.info.caption:find("2 DPS"))
click(f.filter)
assert(f.rows[1].entry.id==2)
click(f.rows[2]);click(f.tabs[2])
assert(f.rows[1].entry.id==3 and f.rows[2].hidden)
click(f.rows[1],"RightButton");assert(opens==1)
click(f.tabs[3]);assert(f.rows[1].range.caption:find("1h 01m"))
click(f.mini);assert(f.body.hidden);click(f.mini)
click(f.tabs[1]);f.search:SetText("keep 09");f.search.scripts.OnTextChanged()
assert(f.rows[1].entry.id==9 and f.rows[2].hidden)
cmd("dungeons");assert(f.hidden)
cmd("group");click(EchoLedger_group.dungeons);assert(f.hidden and opens==2)
click(EchoLedgerMenuTile8.hit);assert(f.hidden and opens==3)
click(EchoLedgerMenuTile8.hit,"RightButton");assert(f:IsShown() and opens==3)
cmd("dungeons")
cmd("group");click(EchoLedger_group.dungeons,"RightButton");assert(f:IsShown() and f.rows[1].entry.id==3)
GetLFDChoiceOrder=nil;GetLFGMode=nil
cmd("dungeons");cmd("dungeons");assert(f.empty:IsShown())
cmd("ui");local e=EchoLedgerOptions;click(e.nav.Dungeons)
assert(f.hidden and e.rows[1].name.caption=="Dungeon browser")
click(e.rows[1].value);assert(f:IsShown())
cmd("dungeons");cmd("finder");assert(opens==4)
local run=ProjectEbonholdPlayerRunFrame
run.currentSoulPoints=100000000
function GetMoney() return 1000000004506 end
local hud=EchoLedger_run
hud.due=0;cmd("ui")
assert(hud.funds[1].value.caption=="100m",hud.funds[1].value.caption)
assert(hud.coins.full=="100,000,000g 45s 06c",hud.coins.full)
assert(hud.coins.caption:find("100m g"))
click(e.cancel)
""")
print("Dungeon browser, queue, roles, lockouts, favorites, navigation and currency passed")
