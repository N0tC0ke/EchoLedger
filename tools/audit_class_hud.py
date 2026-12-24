"""List class skill records and matching HUD defaults from the installed client."""
import csv
import os
import re
import struct
from pathlib import Path

import mpyq

root = Path(__file__).resolve().parents[1]
game = Path(os.environ["EBONHOLD_DIR"]) / "Data"
layout = (root / "EchoLedger/UI/Defaults.lua").read_text(encoding="utf-8-sig")


def records(patch, table, columns):
    archive = mpyq.MPQArchive(str(game / f"patch-{patch}.MPQ"), listfile=False)
    blob = archive.read_file("DBFilesClient\\" + table + ".dbc")
    magic, count, cols, size, length = struct.unpack_from("<4s4I", blob)
    start = 20 + count * size
    assert magic == b"WDBC" and cols == columns and size == columns * 4
    assert start + length == len(blob)
    return struct.iter_unpack(f"<{cols}I", blob[20:start]), blob[start:]


rows, strings = records(5, "Spell", 234)
spells = {r[0]: strings[r[136]:strings.index(b"\0", r[136])].decode("utf8") for r in rows}
rows, _ = records(6, "SkillLineAbility", 14)
skills = {(r[2], r[4]) for r in rows if r[4]}
classes = ["WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT",
           "SHAMAN", "MAGE", "WARLOCK", None, "DRUID"]
watch = dict(re.findall(r"(\w+)=\{\d+,\d+,\{([\d,]+)\}\}", layout.split("UI.classDefaults={")[1].split("\n}")[0]))
auras = dict(re.findall(r"(\w+)=\{([\d,]+)\}", layout.split("UI.classAuras={")[1].split("\n}")[0]))
path = root / "dist" / "class-skills.csv"
path.parent.mkdir(exist_ok=True)
with path.open("w", newline="", encoding="utf-8-sig") as file:
    out = csv.writer(file)
    out.writerow(["Class", "Spell ID", "Skill", "Default watch", "Class buff preset", "Origin"])
    for bit, cls in enumerate(classes):
        if not cls:
            continue
        ids = {sid for sid, mask in skills if mask & (1 << bit)}
        targets = set(map(int, watch[cls].split(",")))
        effects = set(map(int, auras[cls].split(",")))
        assert len(targets) == len(effects) == 6
        tracked = {spells[sid] for sid in targets}
        buffs = {spells[sid] for sid in effects}
        other = {spells.get(sid) for sid in ids} - tracked - buffs
        print(cls, len(ids), len(other - {None, ""}), len(ids - spells.keys()))
        for sid in sorted(ids | targets | effects, key=lambda x: (spells.get(x, ""), x)):
            name = spells.get(sid, "")
            out.writerow([cls, sid, name or "Missing spell", "Yes" if name in tracked else "",
                          "Yes" if name in buffs else "", "Class mask" if sid in ids else "HUD preset"])
