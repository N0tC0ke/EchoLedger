from test_panels import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
local driver,events
for _,f in ipairs(frames) do
 if f.scripts.OnUpdate and f.scripts.OnEvent then driver=f
 elseif f.scripts.OnEvent then events=f end
end
local function event(e)events.scripts.OnEvent(nil,e)end
local function step()driver.scripts.OnUpdate(driver,.55)end
local function click(b)b.scripts.OnClick(b,"LeftButton")end
local function choose(i,n)
 click(_G["EchoLedger_totem"..i].arrow)
 click(EchoLedgerTotemPicker.buttons[n])
 step()
end
local learned,combat,assigned=3,false,{}
function InCombatLockdown()return combat end
function HasMultiCastActionPage(p)return p<=learned end
function GetMultiCastTotemSpells(i)return 1000+i,2000+i,3000+i end
MultiCastActionBarFrame.currentPage=1
for i=1,4 do
 local n=5-i
 _G["MultiCastSlotButton"..i]={GetID=function()return n end,actionButton={element=n}}
end
function ActionButton_CalculateAction(b)return 132+(MultiCastActionBarFrame.currentPage-1)*4+b.element end
function SetMultiCastSpell(a,id)assert(not combat);assigned[a]=id end
function GetActionInfo(a)if assigned[a] and assigned[a]>0 then return "spell",assigned[a] end end
cmd("clean");event("SPELLS_CHANGED");step();step()
local hud=EchoLedgerFights.meter.hud
local keys={EchoLedgerTotemKey5,EchoLedgerTotemKey5Extra2,EchoLedgerTotemKey5Extra3}
local x={}
local info=GetSpellInfo
function GetSpellInfo(id)
 local name,rank,icon=info(id)
 return name,rank,icon,(tonumber(id) or 0)>=66842 and 0 or math.floor((tonumber(id) or 0)/1000)*10
end
for p=1,3 do
 choose(5,p)
 local c=EchoLedger_totem5.cfg
 assert(c.editPage==p and #c.callCells==3 and c.callCells[1].page==p)
 for i,cell in ipairs(c.callCells) do
  local b=keys[i]
  assert(b:IsShown() and b.type=="spell" and b.spell==GetSpellInfo(66841+cell.page))
  x[cell.page]=x[cell.page] or cell.x
  assert(x[cell.page]==cell.x)
 end
 assert(x[1]<x[2] and x[2]<x[3])
 for i=1,4 do
  choose(i,p+1)
  assert(assigned[132+(p-1)*4+i]==p*1000+i)
  assert(hud["totem"..i]["page"..p]==p*1000+i)
 end
end
for i,cell in ipairs(EchoLedger_totem5.cfg.callCells) do
 assert(EchoLedger_totem5.arrow.costs[i].caption:find(tostring(40*cell.page).."$"))
end
for p=1,3 do
 choose(5,p)
 for i,cell in ipairs(EchoLedger_totem5.cfg.callCells) do
  assert(EchoLedger_totem5.arrow.costs[i].caption:find(tostring(40*cell.page).."$"))
 end
 for i=1,4 do assert(_G["EchoLedger_totem"..i].cfg.spell==p*1000+i) end
end
choose(5,2);combat=true;choose(1,1);choose(5,3)
assert(assigned[137]==2001 and MultiCastActionBarFrame.currentPage==2)
combat=false;event("PLAYER_REGEN_ENABLED");step()
assert(assigned[137]==0 and assigned[141]==3001 and MultiCastActionBarFrame.currentPage==3)
combat=true;choose(1,1);ChangeMultiCastActionPage(1)
combat=false;event("PLAYER_REGEN_ENABLED");step()
assert(assigned[133]==1001 and assigned[141]==3001)
click(EchoLedger_totem1.arrow);ChangeMultiCastActionPage(3)
click(EchoLedgerTotemPicker.buttons[1]);step()
assert(assigned[141]==3001)
choose(5,1);learned=2;event("SPELLS_CHANGED");step();step()
assert(keys[2]:IsShown() and keys[3].hidden and not keys[3].spell)
hud.totem5.allCalls=false;cmd("clean");step()
assert(keys[2].hidden and not keys[2].spell and keys[1].spell=="Spell66842")
learned=3
local spells={{8190,3599},{8071,8075,2484},{5394,5675},{8512,8177}}
function GetMultiCastTotemSpells(i)return unpack(spells[i]) end
event("SPELLS_CHANGED");step();step()
click(EchoLedger_totem5.arrow);click(EchoLedgerTotemPicker.setup)
local e=EchoLedgerCallEditor
assert(e:IsShown())
click(e.cells[1][1]);assert(e.options[2].cost.caption and e.options[2].icon:IsShown())
click(e.presets[2]);assert(e.preview==2 and e.cells[2][4].id==8512)
click(e.cancel);assert(assigned[137]==0 and MultiCastActionBarFrame.currentPage==1)
for p=1,3 do
 click(e.presets[p]);click(e.apply);step()
 assert(e:IsShown() and MultiCastActionBarFrame.currentPage==p)
end
assert(assigned[133]==8190 and assigned[137]==3599 and assigned[142]==2484)
click(e.cells[1][1]);step();click(e.options[1]);step()
assert(assigned[133]==0 and assigned[137]==3599)
click(e.cells[1][1]);click(e.options[2]);step()
assert(assigned[133]==8190)
spells[4]={9999};event("SPELLS_CHANGED");step();step();cmd("calls")
click(e.presets[1]);assert(e.plan[4]==nil);click(e.apply)
assert(assigned[136]==8512)
combat=true;event("PLAYER_REGEN_DISABLED");assert(e:IsShown())
click(e.cells[2][1]);click(e.options[2])
assert(assigned[137]==3599 and e.cells[2][1].id==8190 and e.clear:IsShown())
local original=MultiCastActionBarFrame.currentPage
combat=false;event("PLAYER_REGEN_ENABLED");step()
assert(assigned[137]==8190 and MultiCastActionBarFrame.currentPage==original and e.clear.hidden)
""")
