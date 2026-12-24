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
local assigned
function SetOverrideBindingClick(owner,_,k,name)if k=="1" then assigned=name end end
function ClearOverrideBindings(owner)assigned=nil end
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
assert(EchoLedger_bar1.slots[1].note.caption:find("Bolt"))
cmd("button 1 1");assert(p.body:GetText()==body)
click(p.clear);click(e.apply)
assert(button.type==old and button.clickbutton==native and not button.macrotext)
assert(not assigned and not EchoLedgerMacroTest)
""")
print("Custom macro staging, native key routing and original slot restoration passed.")
