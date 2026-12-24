"""Progress pages use the current character and read only selected categories."""
from test_modules import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
EchoLedgerFights.meter.customWindows=true
function GetNumSkillLines() return 2 end
function GetSkillLineInfo(i)
 if i==1 then return "Professions",true,true end
 return "Mining",false,false,53,nil,0,75
end
function GetCategoryList() return {11,12} end
function GetStatisticsCategoryList() return {23} end
function GetCategoryInfo(id) return "Section "..id end
function GetCategoryNumAchievements(id) return 12,2 end
function GetLatestCompletedAchievements() return 6 end
function GetAchievementInfo(cat,i)
 assert(cat~=12)
 return i or cat,"Record "..(i or cat),10,not i or i<3,12,23,26,"Details"
end
function GetStatistic(id) return "Score "..id end
cmd("skills")
local h=EchoLedgerRecords
assert(h:IsShown() and h.rows[1].item.value=="53 / 75")
local function click(b)b.scripts.OnClick(b,"LeftButton")end
click(h.tabs[2]);assert(h.rows[1].item.name=="Record 6")
click(h.rail[2]);click(h.filter);assert(h.rows[3].hidden)
click(h.tabs[3]);assert(h.rows[1].item.value=="Score 1")
h.scripts.OnMouseWheel(h,-1);assert(h.rows[1].item.value=="Score 10")
cmd("statistics");assert(h.hidden)
""")
