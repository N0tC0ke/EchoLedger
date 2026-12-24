"""Exercise individual class HUD elements and cross-character Apply/Cancel."""
from test_panels import vm

vm.execute("""
local function click(b)b.scripts.OnClick(b,"LeftButton") end
local e=EchoLedgerOptions
local function open()
    SlashCmdList.ECHOLEDGERPANEL("")
    click(e.home.links["Class UI"]);click(e.rows[1].value)
end
local function selectPart(f)
    f.scripts.OnMouseDown(f);f.scripts.OnMouseUp(f,"LeftButton")
end
local function move(f,x)
    function f:StartMoving()end
    function f:GetCenter()return x,400 end
    f.scripts.OnDragStart(f);f.scripts.OnDragStop(f)
end
open()
local a,b=EchoLedgerClass_ROGUE_resource,EchoLedgerClass_SHAMAN_skills
local x,w=a.cfg.x,a.cfg.width
local scale=b.cfg.scale
move(a,510)
assert(a.cfg.enabled and a.cfg.x~=x and not b.cfg.enabled)
local moved=a.cfg.x
selectPart(a)
assert(e.rows[1].name.caption:find("Rogue"))
click(e.rows[4].inc);assert(a.cfg.width==w+8)
click(e.undo);assert(a.cfg.width==w and a.cfg.x==moved)
local dx,dy=400,500
function GetCursorPosition()return dx,dy end
function a:GetEffectiveScale()return 1 end
a.grip.scripts.OnMouseDown(a.grip,"LeftButton")
dx=440;dy=491;a.grip.scripts.OnUpdate()
a.grip.scripts.OnMouseUp()
assert(a.cfg.width==w+40 and a.cfg.height==33 and not a.grip.scripts.OnUpdate)
b.scaleHandle.scripts.OnMouseWheel(b.scaleHandle,1);assert(b.cfg.scale>scale)
click(e.cancel)
assert(not EchoLedgerClassLayouts and a.hidden and b.hidden)
open()
assert(a.cfg.width==w and a.cfg.x==x and b.cfg.scale==scale)
move(a,510)
selectPart(b);click(e.rows[4].inc);click(e.apply)
assert(a.hidden and not b.hidden and not b.demo and b.grip.hidden)
assert(EchoLedgerClassLayouts.ROGUE_resource.x==moved)
assert(EchoLedgerClassLayouts.SHAMAN_skills.width==358)
assert(not EchoLedgerClassLayouts.DRUID_power)
open();move(a,610);click(e.cancel)
assert(EchoLedgerClassLayouts.ROGUE_resource.x==moved)
function UnitClass()return "Rogue","ROGUE" end
EchoLedgerFights=nil
""")
from pathlib import Path
vm.execute(Path("EchoLedger/Layout.lua").read_text(encoding="utf-8-sig"))
vm.execute("""
frames[#frames].scripts.OnEvent()
local f=EchoLedgerClass_ROGUE_resource
assert(f and f.cfg.x==EchoLedgerClassLayouts.ROGUE_resource.x and not f.demo and not f.hidden)
assert(not f.grip:IsShown() and f.count==5)
""")
