"""Check or refresh the Ledger terrain index from EBONHOLD_DIR. No images are extracted."""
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
import re, json
maps, nm = dbc('Map')
areas, na = dbc('WorldMapArea')
worlds = {nm(r[1]).lower(): r[0] for r in maps if r[0] in (0, 1, 530, 571)}
tiles = {}
for line in a.read_file('Textures\\Minimap\\md5translate.trs').decode('latin1').splitlines():
    m = re.fullmatch('(\\w+)\\\\map(\\d+)_(\\d+)\\.blp\\s+([a-f0-9]{32})\\.blp', line.lower())
    if m and m[1] in worlds:
        tiles.setdefault(worlds[m[1]], {}).setdefault(int(m[3]), {})[int(m[2])] = m[4]

# Sparse rows use 32 characters per tile. The game loads the originals.
out = ['-- BEGIN terrain index', 'local terrain={']
for world, rows in tiles.items():
    out.append('[%d]={' % world)
    for y, row in sorted(rows.items()):
        out.append('[%d]={%d,"%s"},' % (y, min(row), ''.join((row.get(i, ' ' * 32) for i in range(min(row), max(row) + 1)))))
    out.append('},')
out += ['}', 'local regions={']
# World origin is at tile 32. Each square spans 1600/3 yards.
for r in areas:
    if r[1] not in tiles or not r[2]:
        continue
    w, e, n, s = map(fl, r[4:8])
    if w <= e or n <= s:
        continue
    out.append('["%s"]={%d,%.6f,%.6f,%.6f,%.6f},' % (na(r[3]), r[1], 32 - w * 3 / 1600, 32 - n * 3 / 1600, (w - e) * 3 / 1600, (n - s) * 3 / 1600))
archives = [mpyq.MPQArchive(str(p), listfile=False) for p in root.rglob('*.MPQ')]
alltiles = {h for rows in tiles.values() for row in rows.values() for h in row.values()}
keys = {(e.hash_a, e.hash_b) for ar in archives for e in ar.hash_table}

def found(path):
    return (a._hash(path, 'HASH_A'), a._hash(path, 'HASH_B')) in keys
assert all((found('Textures\\Minimap\\' + tile + '.blp') for tile in alltiles))
out += ['}', 'local instances={']
# Six journal maps lack a parent entrance. World -1 keeps them off outdoor maps.
for r in maps:
    if r[2] not in (1, 2) or r[59] not in tiles or '<' in nm(r[5]) or (not r[60] and r[0] not in (554, 552, 553, 533, 550, 724)):
        continue
    name = next((na(z[3]) for z in areas if z[1] == r[0]), '')

    def complete(suffix):
        return all((found('Interface\\WorldMap\\' + name + '\\' + name + suffix + str(k) + '.blp') for k in range(1, 13)))
    floors = 0
    for i in range(1, 20):
        if not complete(str(i) + '_'):
            break
        floors = i
    if not floors and complete(''):
        floors = -1
    assert floors, name
    out.append('{%d,%.6f,%.6f,%s,"%s",%d,%s},' % (r[59] if r[60] else -1, 32 - fl(r[61]) * 3 / 1600, 32 - fl(r[60]) * 3 / 1600, json.dumps(nm(r[5]), ensure_ascii=False), name, floors, str(r[2] == 2).lower()))
# Journal coordinates are fractions of a floor. Store the dimensions in yards.
dungeon_rows, _ = dbc('DungeonMap')
out += ['}', 'local floorSizes={']
dimensions = {}
instance_ids = {r[0] for r in maps if r[2] in (1, 2)}
for area in areas:
    if area[1] not in instance_ids:
        continue
    west, east, north, south = map(fl, area[4:8])
    sizes = {0: (west-east, north-south)}
    for floor in dungeon_rows:
        if floor[1] == area[1]:
            x1, x2, y1, y2 = map(fl, floor[3:7])
            sizes[floor[2]] = (abs(x2-x1), abs(y2-y1))
    dimensions.setdefault(na(area[3]), {}).update(sizes)
for file, sizes in dimensions.items():
    entries = ['[%d]={%.3f,%.3f}' % (level, w, h)
               for level, (w, h) in sorted(sizes.items()) if w > 0 and h > 0]
    if entries:
        out.append('["%s"]={%s},' % (file, ','.join(entries)))
out += ['}', '-- END terrain index']
module = Path(__file__).resolve().parents[1] / 'EchoLedger/UI/DungeonsAndMap.lua'
code = module.read_text(encoding='utf-8')
start = code.index(out[0])
end = code.index(out[-1], start) + len(out[-1])
generated = '\n'.join(out)
if code[start:end] != generated:
    if '--write' not in sys.argv:
        raise SystemExit('Index differs. Review the client version before using --write.')
    module.write_bytes((code[:start] + generated + code[end:]).encode('utf-8'))
print(len(alltiles), 'terrain textures verified')
