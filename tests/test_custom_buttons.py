from test_quick_bind import vm

vm.execute(r"""
local cmd=SlashCmdList.ECHOLEDGERPANEL
local create=CreateFrame
function CreateFrame(...)
 local f=create(...)
 function f:SetMultiLine(v)self.multi=v end
 function f:SetJustifyV(v)end
 function f:SetFocus()end
 return f
end
local function click(b)b.scripts.OnClick(b,"LeftButton") end
local e=EchoLedgerOptions
local button=EchoLedgerAction_bar1_1
local old=button.type
local native=button.clickbutton
-- Each override belongs to one frame. A map refresh must leave bar keys intact.
local assigned,barOwner,mapOwner
function SetOverrideBindingClick(owner,_,k,name)
 if k=="1" then assigned=name;barOwner=owner end
 if k=="M" then mapOwner=owner end
end
function ClearOverrideBindings(owner)
 if owner==barOwner then assigned=nil end
 if owner==mapOwner then mapOwner=nil end
end
cmd("button 1 1")
local p=e.scriptBox
assert(p:IsShown() and p.body.multi)
p.body:SetText("invalid");click(p.save);assert(not p.hidden)
local body="#showtooltip Lightning Bolt\n/run EchoLedgerMacroTest = true"
p.body:SetText(body);p.label:SetText("Bolt")
click(p.save);assert(p.hidden and button.type==old)
click(e.cancel);assert(button.type==old and not button.macrotext)
cmd("button 1 1")
p.body:SetText(body);p.label:SetText("Bolt")
click(p.save);click(e.apply)
assert(button.type=="macro" and button.macrotext==body and not button.clickbutton)
assert(not EchoLedgerMacroTest and assigned=="EchoLedgerAction_bar1_1")
assert(mapOwner and mapOwner==EchoLedgerMapKey and mapOwner~=barOwner)
assert(EchoLedger_bar1.slots[1].note.caption:find("Bolt"))
cmd("button 1 1");assert(p.body:GetText()==body)
click(p.clear);click(e.apply)
assert(button.type==old and button.clickbutton==native and not button.macrotext)
assert(not assigned and not EchoLedgerMacroTest)

local locked=true
function InCombatLockdown()return locked end
cmd("button 1 1")
assert(e:IsShown() and p:IsShown())
p.body:SetText(body);click(p.save);click(e.apply)
assert(button.type==old and not button.macrotext)
local log=EchoLedgerArchive().meter
local mode=log.mode
log.mode=2
cmd("presets");assert(e:IsShown())
click(e.cancel)
local d
for _,f in ipairs(frames) do if not f.scripts.OnUpdate and f.scripts.OnEvent then d=f end end
locked=false
d.scripts.OnEvent(nil,"PLAYER_REGEN_ENABLED")
assert(button.type=="macro" and button.macrotext==body and log.mode==2 and not EchoLedgerMacroTest)
print("Combat macro draft, preserving concurrent meter changes and post-combat apply passed")
""")
print("Custom macro staging, native key routing and original slot restoration passed.")
