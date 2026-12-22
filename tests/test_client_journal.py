"""Verify the HUD against the installed client's generated Journal data."""
from pathlib import Path
import os

import mpyq
from test_modules import vm

root = Path(os.environ.get("EBONHOLD_DIR", Path.home() / "AppData/Local/ebonhold"))
archive = mpyq.MPQArchive(str(root / "Data/patch-4.MPQ"), listfile=False)
source = archive.read_file(r"Interface\AddOns\ProjectEbonhold\modules\journal\journal_data.lua")
load_data = vm.eval("""function(source)
    local env={}
    local chunk=assert(loadstring(source))
    setfenv(chunk,env)
    chunk()
    return env.ProjectEbonhold.JournalData
end""")
vm.globals().ProjectEbonhold.JournalData = load_data(source.decode("utf-8-sig"))
vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
cmd("clean");cmd("ui")
local e=EchoLedgerOptions
e.nav.Dungeons.scripts.OnClick(e.nav.Dungeons,"LeftButton")
local f=EchoLedgerDungeonProgress
local b=f.rows[2].hit
b.scripts.OnEnter(b)
local t=f.dropPreview
assert(t.source=="Journal  Normal" and #t.items==3)
assert(t.items[1].name=="Hydrocane")
local tested=0
for _,kind in ipairs({"raids","dungeons"}) do
 for _,zone in ipairs(ProjectEbonhold.JournalData[kind]) do
  for _,boss in ipairs(zone.bosses) do
   if #boss.loot>0 then
    b.instance=zone.name;b.boss=boss.name;b.raid=kind=="raids"
    for _,tier in ipairs({0,1,10,12}) do
     b.torment=tier;b.scripts.OnEnter(b)
     assert(t.source:find("Journal"),boss.name)
     for page=2,t.pages do b.scripts.OnMouseWheel(b,-1) end
     b.scripts.OnLeave(b)
     tested=tested+1
    end
   end
  end
 end
end
assert(tested>100)
print("Installed Journal previews checked",tested)
""")
