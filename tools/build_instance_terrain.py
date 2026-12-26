"""Verify optional instance terrain against EBONHOLD_DIR. No textures are exported."""
import sys
from pathlib import Path
import os, mpyq
root = Path(os.environ['EBONHOLD_DIR']) / 'Data'
import struct
a = mpyq.MPQArchive(str(root / 'patch-M.MPQ'), listfile=False)

def dbc(key):
    b = a.read_file('DBFilesClient\\' + key + '.dbc')
    n, f, w, s = struct.unpack_from('<4I', b, 4)

    def name(i):
        return b[20 + n * w + i:].split(b'\x00')[0].decode('utf8', 'replace')
    return ([struct.unpack_from('<%dI' % f, b, 20 + i * w) for i in range(n)], name)

def fl(i):
    return struct.unpack('<f', struct.pack('<I', i))[0]
import re, collections
trs = a.read_file('Textures\\Minimap\\md5translate.trs').decode('latin1')
terrain = collections.defaultdict(dict)
for d, x, y, h in re.findall('(?m)^([^\\\\\\r\\n]+)\\\\map(\\d+)_(\\d+)\\.blp\\s+([0-9a-f]{32})', trs, re.I):
    terrain[d.lower()][int(x), int(y)] = h
maps, dirName = dbc('Map')
areas, na = dbc('WorldMapArea')
ds, _ = dbc('DungeonMap')
module = Path(__file__).resolve().parents[1] / 'EchoLedger/UI/DungeonsAndMap.lua'
s = module.read_text(encoding='utf-8').split('local floorSizes={')[1].split('-- END terrain index')[0]
archives = [mpyq.MPQArchive(str(root / (n + '.MPQ')), listfile=False) for n in ('patch-Y', 'patch-M', 'patch-6', 'patch-3', 'patch-2', 'patch', 'lichking', 'expansion', 'common-2', 'common')]
from functools import lru_cache

@lru_cache(None)
def tile(h):
    if not h:
        return
    for ar in archives:
        try:
            b = ar.read_file('Textures\\Minimap\\' + h + '.blp')
            if b:
                return b
        except (KeyError, ValueError):
            continue

def projected_floors():
    for r in areas:
        file = na(r[3])
        if not file or '"' + file + '"' not in s:
            continue
        name = next((dirName(row[1]) for row in maps if row[0] == r[1]), '').lower()
        if not terrain.get(name):
            continue
        for level in range(18):
            if not re.search('\\["' + file + '"\\]=\\{[^\\n]*\\[' + str(level) + '\\]=', s):
                continue
            if level == 0:
                w, e, n, so = map(fl, r[4:8])
            else:
                t = next((t for t in ds if t[1] == r[1] and t[2] == level), None)
                if not t:
                    continue
                e, w, so, n = map(fl, t[3:7])
            x, y = (32 - w * 3 / 1600, 32 - n * 3 / 1600)
            width, height = ((w - e) * 3 / 1600, (n - so) * 3 / 1600)
            if width <= 0 or height <= 0:
                continue
            yield (file, level, x, y, width, height, terrain[name])
import math
byfile = {}
blocks = {}
for f, l, x, y, w, h, t in projected_floors():
    # Omit oversized overview bounds. Use the floor illustration instead.
    if w > 12 or h > 10:
        continue
    tiles = blocks.setdefault(f, {})
    usable = False
    for j in range(math.floor(y), math.ceil(y + h)):
        for i in range(math.floor(x), math.ceil(x + w)):
            code = t.get((i, j))
            data = tile(code)
            post_header = data[1200:] if data else b""
            # Skip nearly uniform placeholder tiles.
            if len(set(post_header)) > 20:
                tiles.setdefault(j, {})[i] = code
                usable = True
    if usable:
        byfile.setdefault(f, {})[l] = (x, y, w, h)
lines = ['-- Client minimap texture references, projected with DungeonMap bounds.', 'local instanceTerrain={']
for f, floors in sorted(byfile.items()):
    lines.append('    ["' + f + '"]={')
    for l, v in sorted(floors.items()):
        lines.append('        [%d]={0,%.7f,%.7f,%.7f,%.7f},' % (l, *v))
    lines.append('        tiles={')
    for j, tiles in sorted(blocks[f].items()):
        lines.append('            [%d]={%d,"%s"},' % (j, min(tiles), ''.join((tiles.get(i, ' ' * 32) for i in range(min(tiles), max(tiles) + 1)))))
    lines.append('        },')
    lines.append('    },')
lines.append('}')
original = module.read_text(encoding="utf-8")
start = original.index(lines[0])
end = original.index("\nlocal function detail(m,crop)", start)
generated = "\n".join(lines)
if original[start:end] != generated:
    if "--write" not in sys.argv:
        raise SystemExit("Instance terrain differs. Check the client before using --write.")
    module.write_bytes((original[:start] + generated + original[end:]).encode("utf-8"))
print(len(byfile), "instance terrain maps verified")
