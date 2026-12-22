"""Rebuild the offline boss index from Project Ebonhold's public database exports."""
import collections
import json
import pathlib
import re
import sys

boss_path, item_path, version = sys.argv[1:]
assert re.fullmatch(r"[a-z0-9]+", version)
bosses = json.loads(pathlib.Path(boss_path).read_text(encoding="utf-8"))
items = {row[0]: row for row in json.loads(pathlib.Path(item_path).read_text(encoding="utf-8"))}


def key(name):
    return re.sub("[^a-z0-9]", "", name.lower())


counts = collections.Counter(key(b["n"]) for b in bosses)
packed = {}
for boss in bosses:
    name = key(boss["n"])
    if counts[name] > 1:
        name += ":" + key(boss["mn"])
    assert name and name not in packed, name
    records = []
    for item_id, chance in boss.get("loot") or []:
        item = items[item_id]
        assert 0 <= chance <= 100 and 0 <= item[2] <= 7
        fields = [str(item[2]), item[7], item[1], str(chance)]
        assert all(field and not re.search(r"[;~|\x00-\x1f]", field) for field in fields)
        records.append("~".join(fields))
    packed[name] = ";".join(records)

catalog = pathlib.Path(__file__).resolve().parents[1] / "EchoLedger" / "Catalog.lua"
marker = "-- Echo Ledger boss drops"
base = catalog.read_text(encoding="utf-8").split(marker)[0].rstrip()
lines = [base, "", marker, "-- https://www.project-ebonhold.com/support/database/bosses",
         "-- assets/database/{bosses,items-index}.json?v=" + version,
         "-- Each record holds quality, icon, name and listed chance. Decode one boss on hover.",
         "EchoLedgerBossDrops = {"]
for name, data in sorted(packed.items()):
    lines.append(f' ["{name}"]={json.dumps(data, ensure_ascii=False)},')
lines.append("}")
catalog.write_bytes(("\n".join(lines) + "\n").encode("utf-8"))
print(len(packed), "bosses,", sum(bool(data) for data in packed.values()), "with published drops")
