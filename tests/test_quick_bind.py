from test_modules import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
local create=CreateFrame
function CreateFrame(...)
 local f=create(...)
 function f:EnableKeyboard(v)self.keyboard=v end
 return f
end
local keys={["1"]="ACTIONBUTTON1",["2"]="ACTIONBUTTON2",W="MOVEFORWARD"}
local used={}
function GetBindingAction(k,over)
 if over and used[k] then return "CLICK "..used[k][2]..":LeftButton" end
 return keys[k] or ""
end
function GetBindingKey(a)for k,v in pairs(keys)do if v==a then return k end end end
function SetOverrideBindingClick(f,_,k,b)used[k]={f,b}end
function ClearOverrideBindings(f)for k,v in pairs(used) do if v[1]==f then used[k]=nil end end end
local shift=false
function IsShiftKeyDown()return shift end
function IsAltKeyDown()return false end
function IsControlKeyDown()return false end
EchoLedgerFights.meter.hud.deck.bar1.bindings={}
cmd("clean");cmd("bind")
local q=EchoLedgerQuickBind
local function press(k)q.scripts.OnKeyDown(q,k) end
local function hover(i)q.cells[i].scripts.OnEnter(q.cells[i]) end
assert(q.keyboard and q:IsShown())
local writes=0
for _,cell in ipairs(q.cells) do
 local old=cell.label.SetText
 cell.label.SetText=function(self,text)writes=writes+1;old(self,text)end
end
hover(1);hover(2);hover(1)
assert(writes<=5,"hover repainted unrelated slots: "..writes)
press("W");assert(q.cells[1].key=="1")
press("2");assert(q.cells[1].key=="2" and q.cells[2].key=="1")
assert(not used["1"])
press("ESCAPE");assert(not q.keyboard and q.hidden and not used["1"])
cmd("swap");hover(1);press("2");hover(3);shift=true;press("F");shift=false
press("ENTER")
assert(used["1"][2]=="EchoLedgerAction_bar1_2" and used["2"][2]=="EchoLedgerAction_bar1_1")
assert(used["SHIFT-F"][2]=="EchoLedgerAction_bar1_3")
cmd("bind");hover(2);press("BACKSPACE");press("ENTER")
assert(not used["1"] and not used["2"] and used["SHIFT-F"])
cmd("bind");hover(4);press("R")
local ev
for _,f in ipairs(frames) do if f.scripts.OnEvent and not f.scripts.OnUpdate then ev=f end end
ev.scripts.OnEvent(nil,"PLAYER_REGEN_DISABLED")
assert(q.hidden and not q.keyboard and not used.R)
cmd("ui")
local e=EchoLedgerOptions
e.nav["Action bars"].scripts.OnClick(e.nav["Action bars"])
for _,v in ipairs(e.items) do if v.label=="Quick bind" then v.fn() end end
assert(q.keyboard);hover(1);press("F");press("ENTER");assert(not used.F)
e.cancel.scripts.OnClick(e.cancel);assert(not used.F)
local hud=EchoLedgerFights.meter.hud
local hidden=hud.deck.bar2
hidden.hidden=true;hidden.bindings[1]="G"
local bar=hud.deck.bar1
bar.bindings[4]="T"
bar.swapSource=bar.swapSource or {}
bar.swapSource[4]={key="T",action="MULTIACTIONBAR1BUTTON1"}
keys.T="MULTIACTIONBAR1BUTTON1"
cmd("bind");hover(5);press("G");hover(6);press("H");press("ENTER")
assert(used.H and not bar.bindings[5],"hidden shortcut was duplicated")
assert(bar.swapSource[4] and used.T,"unrelated edit lost swap with hidden slot")
""")
print("Quick bind swaps, modifiers, conflict guards, combat cancellation and editor drafts passed.")
