"""Verify uncompressed 32-bit TGA geometry and the live style switch."""
from pathlib import Path
from struct import unpack_from

from test_modules import vm


def pixels(name, height):
    data = Path("EchoLedger", name + ".tga").read_bytes()
    assert data[:3] == bytes((0, 0, 2))
    assert unpack_from("<HHBB", data, 12) == (512, height, 32, 8)
    return data[18:18 + 512 * height * 4]


alpha = pixels("Controls", 256)[3::4]
rank_alpha = pixels("Ranks", 256)[3::4]
for i in range(8):
    x, y = i % 4 * 128, i // 4 * 128
    assert max(rank_alpha[(y+64)*512+x:(y+64)*512+x+128]) == 255
for i in range(8):
    x, y = i % 4 * 128, (1 - i // 4) * 128
    cell = [alpha[j * 512 + x:j * 512 + x + 128] for j in range(y, y + 128)]
    if i < 6:
        assert any(0 < a < 255 for row in cell for a in row)
        assert max(map(max, cell)) == 255
        assert not any(row[0] or row[-1] for row in cell)
    else:
        assert not any(map(max, cell))
for name in ("Prism", "Aurora"):
    bar = pixels(name, 64)
    assert bar[0::4] == bar[1::4] == bar[2::4]
    assert min(bar[3::4]) == 255 and len(set(bar[0::4])) > 50

vm.execute("""
local m=EchoLedgerMeter
local b=m.settings
local owner
GameTooltip={SetOwner=function(_,target)owner=target end,IsOwned=function(_,target)return target==owner end,
 SetText=function()end,AddLine=function()end,Show=function()end,Hide=function()owner=nil end}
b.scripts.OnEnter(b);assert(b.glyph.tint[2]==1 and owner==b)
b.scripts.OnLeave(b);assert(b.glyph.tint[2]==.82 and not owner)
local db=EchoLedgerArchive().meter
db.mode=1;db.overall=true;db.meter.mini=false
db.total.rows[1]={test={n=50,name="Bolt",hits=1,extra=0}}
local t=m.rows[1].bar
function t:SetTexture(v) self.art=v;return true end
for i,name in ipairs({"Prism","Aurora"}) do
 db.hud.texture=i+3
 m.body.scripts.OnMouseWheel(nil,1)
 assert(type(t.art)=="string" and t.art:find(name) and t.tint)
end
db.hud.texture=1
m.body.scripts.OnMouseWheel(nil,1)
assert(type(t.art)=="number")
""")
