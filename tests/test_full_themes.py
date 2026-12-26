"""Ten independent themes, atlas geometry, HUD repaint, rollback and frame reuse."""
from pathlib import Path
from struct import unpack_from
from test_modules import vm

data = Path("EchoLedger/Themes.tga").read_bytes()
assert data[:3] == bytes((0, 0, 2))
assert unpack_from("<HHBB", data, 12) == (1024, 1024, 32, 8)


def pixel(x, y):
    p = 18 + ((1023-y)*1024+x)*4
    return data[p:p+4]


assert len({pixel(55, 55+i*200) for i in range(5)}) == 5
for y in range(0, 1000, 200):
    assert pixel(960, y+64)[3] == 0
    assert pixel(500, y+27)[3] == 255
    assert pixel(754, y+24)[3] == 255
    assert any(pixel(898, y+j)[3] > 100 for j in range(20))

data = Path("EchoLedger/WildThemes.tga").read_bytes()
assert data[:3] == bytes((0, 0, 2))
assert unpack_from("<HHBB", data, 12) == (1024, 1024, 32, 8)
assert len({pixel(55, 55+i*200) for i in range(5)}) == 5
for y in range(0, 1000, 200):
    assert pixel(960, y+64)[3] == 0
    assert pixel(500, y+27)[3] == 255
    assert any(pixel(898, y+j)[3] > 100 for j in range(20))
    for x in range(641, 895):
        r, g, b, a = pixel(x, y+31)
        assert r == g == b and a == 255

vm.execute("""
local e=EchoLedgerOptions
local cmd=SlashCmdList.ECHOLEDGERPANEL
local function click(b) b.scripts.OnClick(b,"LeftButton") end
local function open()
    cmd("")
    click(e.home.themes)
    assert(e.heading.caption:find("Themes") and not e.nav.Themes.hidden)
end
local function pick(i)
    e.items[i].fn(1)
    assert(e.items[i].value:find("Active"))
end
local function watch(t)
    function t:SetTexture(v) self.image=v;return true end
    function t:SetTexCoord(a,b,c,d) self.u=a;self.v=c;self.bottom=d end
    return t
end
open()
local saved=EchoLedgerFights.meter.hud
local accent,skin,x=saved.accent,saved.inventory.skin,saved.player.x
local card=watch(e.home.cards[2].bg)
local player=watch(EchoLedger_player.bg)
local hp=watch(EchoLedger_player.hp)
local action=EchoLedger_bar1.slots[1]
local function check(t,i)
    assert(type(t.image)=="string" and t.image:find("Themes"),i)
    assert((t.image:find("WildThemes")~=nil)==(i>5))
    i=(i-1)%5+1
    assert(t.v>=(i-1)*200/1024 and t.bottom<=(i*200)/1024)
end
for i=1,10 do
    pick(i)
    check(card,i);check(player,i);check(hp,i)
    assert(action.ledgerRim:IsShown())
end
local n=#frames
for j=1,3 do for i=1,10 do pick(i) end end
assert(#frames==n)
e.items[12].fn(1);assert(type(player.image)=="number" and player.u==0)
e.items[13].fn(1);assert(hp.image:find("UI%-StatusBar") and hp.u==0)
e.items[14].fn(1);assert(not action.ledgerRim:IsShown())
click(e.cancel)
assert(EchoLedgerFights.meter.hud.fullTheme==0 and type(card.image)=="number")
open();pick(3);click(e.apply)
local h=EchoLedgerFights.meter.hud
assert(h.fullTheme==3 and h.accent==accent and h.inventory.skin==skin and h.player.x==x)
open();pick(10);click(e.apply)
assert(EchoLedgerFights.meter.hud.fullTheme==10)
open();check(player,10);pick(1);check(player,1);pick(11);click(e.apply)
assert(EchoLedgerFights.meter.hud.fullTheme==0 and not action.ledgerRim:IsShown())
assert(hp.image:find("UI%-StatusBar") and hp.v==0 and hp.bottom==1)
""")
