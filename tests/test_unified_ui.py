"""Preview, cancel and persist the shared theme across existing frames."""
from test_modules import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
local e=EchoLedgerOptions
local function click(b) b.scripts.OnClick(b,"LeftButton") end
local function theme()
    for _,v in ipairs(e.items) do if v.label=="Window theme" then return v end end
    error("missing theme")
end
local function open()
    cmd("ui")
    click(e.nav.Colors)
end
open()
local card=e.home.cards[1].bg
local writes,red=0
local old=card.SetTexture
function card:SetTexture(r,...)
    writes=writes+1
    red=r
    old(self,r,...)
end
local h=EchoLedgerFights.meter.hud
local accent,skin,x=h.accent,h.inventory.skin,h.player.x
assert(theme().index==1 and #theme().choices==3)
theme().fn(1)
assert(red==.047 and writes==1 and theme().index==2)
theme().fn(1)
assert(red==.093 and writes==2)
click(e.cancel)
assert(red==.064 and EchoLedgerFights.meter.hud.windowStyle==1)
open()
theme().fn(2)
click(e.apply)
h=EchoLedgerFights.meter.hud
assert(h.windowStyle==3 and h.accent==accent and h.inventory.skin==skin and h.player.x==x)
open()
assert(theme().index==3)
theme().fn(1)
click(e.apply)
assert(EchoLedgerFights.meter.hud.windowStyle==1)
""")
