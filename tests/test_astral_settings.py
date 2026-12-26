"""Astral access, draft rollback, stored settings and live guide controls."""
from test_modules import vm
vm.execute("""
local function click(b) b.scripts.OnClick(b,"LeftButton") end
local cmd=SlashCmdList.ECHOLEDGERPANEL
cmd("")
local e=EchoLedgerOptions
local saved=EchoLedgerFights.meter.hud
assert(saved.astral.guard and saved.astral.capture)
click(e.home.astralSettings)
assert(e.heading.caption:find("Astral") and not e.nav.Astral.hidden)
local function row(label)
 for _,v in ipairs(e.items) do if v.label==label then return v end end
 error(label)
end
assert(#row("Start page").choices==8)
row("Window scale").fn(-1)
row("Protect affixes").fn()
assert(saved.astral.scale==100 and saved.astral.guard)
click(e.cancel)
cmd("astral")
local f=EchoLedgerAstral
assert(f.tab=="portals" and f:IsShown())
click(f.settings)
assert(not f:IsShown())
row("Start page").fn(3)
row("Window scale").fn(-1)
row("Record Echo impact").fn()
row("Protect affixes").fn()
row("Nearby map markers").fn()
row("Player breadcrumbs").fn()
row("Trail below center").fn(1)
row("Trail length").fn(-1)
row("Compare fights").fn(-1)
click(e.apply)
local c=EchoLedgerFights.meter.hud.astral
assert(not c.playerTrail and c.trailHeight==105 and c.trailLength==170)
assert(c.start==4 and c.scale==95 and not c.capture and not c.guard and not c.markers and c.fights==50)
cmd("astral")
assert(f.tab=="impact" and f.message:find("paused") and f:GetScale()<=.95)
click(f.settings)
for _,label in ipairs({"Portals","Tome atlas","Wishlist","Echo impact","Survival","Anvil","Spec preview","Diagnostics"}) do
 row(label).fn()
 assert(f:IsShown())
 click(f.settings)
end
click(e.cancel)
cmd("")
for _,name in ipairs({"Inventory","Meter","Minimap"})do
 click(e.nav[name])
 row("Astral settings").fn()
 assert(e.heading.caption:find("Astral") and not e.nav.Astral.hidden)
end
row("Restore defaults").fn()
assert(row("Protect affixes").on and row("Record Echo impact").on)
click(e.cancel)
assert(not EchoLedgerFights.meter.hud.astral.capture)
""")
print("Astral entry points, saved options, cancel and direct launches passed")
