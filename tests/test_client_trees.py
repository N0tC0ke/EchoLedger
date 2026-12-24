"""Check viewport bounds and navigation against the installed Soul Ash tree."""
from pathlib import Path
import os

import mpyq
from test_trees import vm

root = Path(os.environ.get("EBONHOLD_DIR", Path.home() / "AppData/Local/ebonhold"))
archive = mpyq.MPQArchive(str(root / "Data/patch-4.MPQ"), listfile=False)
source = archive.read_file(r"Interface\AddOns\ProjectEbonhold\modules\skillTree\TalentDatabase.lua")
vm.globals().TalentDatabase = vm.eval("""
function(source)
 local env={ProjectEbonhold={L=setmetatable({},{__index=function(_,k)return k end})}}
 local fn=assert(loadstring(source))
 setfenv(fn,env);fn();return env.TalentDatabase
end""")(source.decode("utf-8-sig"))
vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
cmd("clean");cmd("passives")
local f=EchoLedgerPassiveTree
local data=TalentDatabase[0]
assert(#f.all==#data.nodes and #f.all>1000 and f.used>0)
local parents=0
for _,n in ipairs(f.all) do parents=parents+#n.parents end
assert(parents==#data.links)
local function click(b)b.scripts.OnClick(b,"LeftButton")end
click(f.settings)
local p=EchoLedgerPassiveSettings
local c=EchoLedgerFights.meter.hud.passives
c.width=1100;c.height=860;c.zoom=50;c.details=false
click(p.rows.labels)
local function verify()
 assert(f.used>0 and f.used<384)
 for _,b in pairs(f.visible) do
  local left=b.x-b.h/2
  assert(left>=0 and b.y>=b.h/2 and left+b.w<=f.canvas.w+.001 and b.y+b.h/2<=f.canvas.h)
 end
end
verify()
for id,hub in pairs(data.classHubs) do
 f.classId=id;click(f.tabsUI[2]);verify()
 assert(f.cx==hub.x and f.cy==-hub.y)
end
click(f.tabsUI[1]);click(f.view);assert(#f.results==#data.nodes)
for i=1,f.pages do verify();click(f.next) end
assert(#f.buttons<384)
print("Checked",#f.all,"passives,",parents,"links,",#f.buttons,"pooled buttons")
""")
