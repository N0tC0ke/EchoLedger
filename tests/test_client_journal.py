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
lockouts = archive.read_file(r"Interface\AddOns\ProjectEbonhold\modules\raidLockout\raid_lockout_data.lua")
if lockouts:
    load_roster = vm.eval("""function(source)
        local env={}
        local chunk=assert(loadstring(source))
        setfenv(chunk,env)
        chunk()
        return env.ProjectEbonhold.RaidLockoutData
    end""")
    vm.globals().ProjectEbonhold.RaidLockoutData = load_roster(lockouts.decode("utf-8-sig"))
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

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
EchoLedger_map.cfg.raidRooms=false
cmd("map")
local m=EchoLedgerMap
local checked,pins,expected=0,0,0
for _,kind in ipairs({"raids","dungeons"}) do
 for _,zone in ipairs(ProjectEbonhold.JournalData[kind]) do
    local entry
    if not m.book:IsShown() then m.bosses.scripts.OnClick(m.bosses,"LeftButton") end
    for page=1,12 do
        for _,row in ipairs(m.book.rows) do
            local v=row.entry
            if row:IsShown() and v and v[5]==zone.file and v[7]==(kind=="raids") then entry=row;break end
        end
        if entry then break end
        m.book.next.scripts.OnClick(m.book.next,"LeftButton")
    end
    assert(entry,zone.name)
    entry.scripts.OnMouseUp(entry)
    assert(m.book.rows[1].boss==zone.bosses[1].name,zone.name)
    m.book.floor.scripts.OnClick(m.book.floor,"LeftButton")
    for _,boss in ipairs(zone.bosses) do if boss.pin then expected=expected+1 end end
    for level=1,math.max(1,m.inside[6]-m.floor+1) do
        if level>1 then m.book.floor.scripts.OnClick(m.book.floor,"LeftButton") end
        pins=pins+#m.points
    end
    m.home.scripts.OnClick(m.home,"LeftButton")
    checked=checked+1
 end
end
assert(checked>60 and pins>300 and pins==expected)
print("Journal maps and boss pins",checked,pins)
""")

vm.execute("""
local roster=ProjectEbonhold.RaidLockoutData
if not roster then return end
local m=EchoLedgerMap
EchoLedger_map.cfg.raidRooms=true
local checked=0
local missing={[736]=0,[738]=0,[740]=0,[662]=6,[624]=1,[615]=3,[726]=0}
for _,zone in ipairs(roster) do
    local entry
    if not m.book:IsShown() then m.bosses.scripts.OnClick(m.bosses,"LeftButton") end
    m.book.raids.scripts.OnClick(m.book.raids,"LeftButton")
    for page=1,8 do
        for _,row in ipairs(m.book.rows) do
            if row:IsShown() and row.entry and row.entry[4]:find(zone.name,1,true) then entry=row;break end
        end
        if entry then break end
        m.book.next.scripts.OnClick(m.book.next,"LeftButton")
    end
    assert(entry,zone.name)
    entry.scripts.OnMouseUp(entry)
    local found={}
    for page=1,math.ceil(#zone.bosses/7) do
        for _,row in ipairs(m.book.rows) do
            if row:IsShown() and row.encounter then
                local id=row.encounter.enc
                local p=assert(row.point,row.boss)
                assert(p[2]>=0 and p[2]<=1 and p[3]>=0 and p[3]<=1,row.boss)
                if missing[id] then
                    assert(p.estimated and p[1]==missing[id],row.boss)
                    missing[id]=nil
                end
                found[id]=true
            end
        end
        if m.book.next:IsShown() then m.book.next.scripts.OnClick(m.book.next,"LeftButton") end
    end
    for _,boss in ipairs(zone.bosses) do
        assert(found[boss.id],boss.name)
        checked=checked+1
    end
end
assert(not next(missing))
print("Raid lockout encounter IDs checked",checked)
""")
