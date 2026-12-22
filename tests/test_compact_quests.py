from test_modules import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
local driver
for _,f in ipairs(frames) do
 if f.scripts.OnEvent and f.scripts.OnUpdate then driver=f end
end
local function tick(dt) driver.scripts.OnUpdate(driver,dt) end
local kills=2
function GetNumQuestWatches() return 1 end
function GetQuestIndexForWatch() return 1 end
function GetNumQuestLogEntries() return 1 end
function GetQuestLogTitle() return "Bounty",13,nil,nil,false,nil,nil,nil,78 end
function GetNumQuestLeaderBoards() return 3 end
function GetQuestLogLeaderBoard(i)
 if i==1 then return "Kolkar Stormer slain: "..kills.."/6","monster",false end
 if i==2 then return "4/5 Linen Cloth","item",false end
 return "Speak to the trainer","event",false
end
cmd("clean");cmd("targets")
local q=EchoLedger_quests
assert(q.cfg.targets and q.lines[1].hidden and q.log.hidden)
assert(q.lines[2].caption:match("Kolkar Stormer$"),q.lines[2].caption)
assert(q.amounts[1].caption:match("2/6$") and q.amounts[2].caption:match("4/5$"))
assert(q.lines[3].caption:match("Linen Cloth$") and q.amounts[3].caption:match("0/1$"))
local cache=q.questCache
q.due=0;tick(.2);assert(cache==q.questCache)
kills=4;q.due=0;tick(.2);assert(q.amounts[1].caption:match("4/6$"))
cmd("targets");assert(q.amounts[1].hidden and q.lines[2].caption:find("Bounty"))
local log=EchoLedgerArchive()
log.recentFrames.elapsed=45;log.recentFrames.nextSpike=nil
tick(.234)
local incident=log.lagEvents[#log.lagEvents]
assert(incident.reason=="freeze" and incident.interval==234)
tick(.4);assert(log.lagEvents[#log.lagEvents]==incident)
""")
print("Compact quest rows, counts, redraw cache, restore and automatic lag snapshots passed")
