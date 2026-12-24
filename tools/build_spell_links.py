"""Rebuild spell-specific source IDs from the local Ebonhold 3.3.5 data."""
import os
import re
import struct
from collections import defaultdict
from pathlib import Path

import mpyq
from lupa.lua51 import LuaRuntime

root = Path(os.environ["EBONHOLD_DIR"]) / "Data"
catalog = Path(__file__).resolve().parents[1] / "EchoLedger" / "Catalog.lua"
marker = "-- Generated spell sources"
base = catalog.read_text(encoding="utf-8").split(marker)[0].rstrip()


def read(patch, name):
    return mpyq.MPQArchive(str(root / f"patch-{patch}.MPQ"), listfile=False).read_file(name)


def dbc(patch, name, columns):
    data = read(patch, "DBFilesClient\\" + name + ".dbc")
    magic, count, cols, size, length = struct.unpack_from("<4s4I", data)
    assert magic == b"WDBC" and cols == columns and size == cols*4
    start = 20 + count*size
    assert start + length == len(data)

    def string(offset):
        i = start + offset
        return data[i:data.index(b"\0", i)].decode("utf8")

    records = struct.iter_unpack(f"<{cols}I", data[20:start])
    return {r[0]:r for r in records}, string


spells, string = dbc(5, "Spell", 234)
talents, _ = dbc(6, "Talent", 23)
abilities, _ = dbc(6, "SkillLineAbility", 14)
source = read(4, r"Interface\AddOns\ProjectEbonhold\modules\skillTree\TalentDatabase.lua")
nodes = LuaRuntime().eval("""function(source)
 local env={ProjectEbonhold={L=setmetatable({},{__index=function(_,k)return k end})}}
 local fn=assert(loadstring(source))
 setfenv(fn,env);fn();return env.TalentDatabase[0].nodes
end""")(source.decode("utf-8-sig"))
talent_ids = {int(i) for i in re.findall(r"\[(\d+)\]=", base.split("EchoLedgerNodes")[0])}
# Source identifiers are talent IDs, negative passive IDs, or granted Echo spell IDs.
ranks = {i:list(talents[i][4:9]) for i in talent_ids}
ranks.update({-n.id:list(n.spells.values()) for n in nodes.values()})
perks = read(4, r"Interface\AddOns\ProjectEbonhold\modules\perks\perks_data.lua").decode("utf-8-sig")
echoes = {int(i) for i in re.findall(r"\[(\d+)\] = \{ maxStack", perks)} & spells.keys()
assert len(echoes)>1000 and min(echoes)>max(talent_ids)
for i in echoes:
    ranks[i] = [i]
targets = defaultdict(list)
names = defaultdict(list)
for sid in sorted({a[2] for a in abilities.values()} | {v for i in talent_ids for v in talents[i][4:9]}):
    r = spells.get(sid)
    if r and r[208] and string(r[136]):
        targets[r[208]].append(r)
        names[string(r[136]).lower()].append(sid)

# Each of the three effects has its own 96-bit class mask. Only include
# static, self-applied effects with known units in additive subtotals.
operations = {0:"Power",1:"Duration",2:"Threat",7:"Crit",10:"Cast",11:"Cooldown",
              14:"Cost",15:"Crit bonus",17:"Targets",18:"Proc",22:"Periodic",24:"Scaling"}
links = defaultdict(dict)


def amount(r, i):
    if r[74+i] not in (0,1) or r[77+i]:
        return None
    raw = r[80+i]
    return (raw if raw < 2**31 else raw-2**32) + r[74+i]


def encode(key, i, label, conditional, target):
    values = []
    first = spells[ranks[key][0]]
    for sid in ranks[key]:
        if not sid:
            break
        r = spells.get(sid)
        if not r or any(r[k+i] != first[k+i] for k in (95,110)) or (
            r[95+i] in (107,108) and not any(r[122+3*i+j] & target[209+j] for j in range(3))):
            values.append("?")
            continue
        v = amount(r, i)
        if v is not None and label in ("Cast","Duration","Cooldown"):
            v /= 1000
        values.append(f"{v:g}" if v is not None else "?")
    return ("!" if conditional else "") + label + ":" + ",".join(values)


for key, ids in sorted(ranks.items()):
    r = spells[ids[0]]
    desc = string(r[170]).lower()
    conditional = not r[4]&64 or bool(re.search(r"\b(when|while|if|after|during|next|until|below|against|chance to)\b", desc))
    broad = re.fullmatch(r"increases (?:your )?(?:(?:fire|frost|shadow|nature|holy|arcane|physical) )?(?:damage and healing|damage|healing)(?: done)? by (?:\$\w+|\d+)%\.?",desc)
    pool = (row for rows in targets.values() for row in rows) if broad and 79 in r[95:98] else targets[r[208]]
    for target in pool:
        name = string(target[136]).lower()
        if name == string(r[136]).lower():
            continue
        kinds = []
        for i in range(3):
            aura,op = r[95+i],r[110+i]
            if broad and aura in (79,136) and op & target[225]:
                if aura==79 and (set(target[71:74]) & {2,9,17,31,58,121} or 3 in target[95:98]):
                    kinds.append(encode(key,i,"School%",conditional,target))
                if aura==136 and (10 in target[71:74] or 8 in target[95:98]):
                    kinds.append(encode(key,i,"Healing%",conditional,target))
            if aura not in (107,108) or r[208]!=target[208]:
                continue
            if not any(r[122+3*i+j] & target[209+j] for j in range(3)):
                continue
            if op == 22:
                auras = target[95:98]
                if not any(a in (3,8,53,62,89) for a in auras):
                    continue
                if "healing" in desc and "damage" not in desc and 8 not in auras:
                    continue
            if op not in operations:
                kinds.append("Other")
                continue
            unit = "%" if aura==108 else ""
            label = operations[op] + unit
            dynamic = key in echoes and "@flat" not in desc
            kinds.append(encode(key,i,label,conditional or dynamic,target))
        if kinds:
            links[target[0]][key] = ";".join(dict.fromkeys(kinds))
        elif r[208] and not broad and len(name)>=4 and name in desc and re.search(r"(?<!\w)"+re.escape(name)+r"s?(?!\w)", desc):
            links[target[0]][key] = "Mention"

# Echo scripts can refer to a spell even with no spell-family flags.
# A scripted amount is context only, never included as unconditional power.
for key in sorted(echoes):
    desc = string(spells[key][170]).lower()
    if not desc:
        continue
    info = "Mention"
    flat = re.findall(r"@flat([0-9.]+)@(%| sec)", desc)
    if len(flat)==1:
        value, unit = flat[0]
        info = "Flat:" + value + ("%" if unit=="%" else "s")
    elif re.search(r"\$s[123]%", desc):
        i = int(re.search(r"\$s([123])%", desc)[1])-1
        value = amount(spells[key],i)
        if value is not None:
            info = f"Script:{value}%"
    elif "@ppm" in desc:
        match = re.search(r"@ppm([0-9.]+)@",desc)
        if match:
            info = "PPM:" + match[1]
    for name, spell_ids in names.items():
        if len(name)<4 or name not in desc or not re.search(r"(?<!\w)"+re.escape(name)+r"s?(?!\w)",desc):
            continue
        for sid in spell_ids:
            if links[sid].get(key,"Mention")=="Mention":
                links[sid][key]=info

assert links[403][563]=="Power%:1,2,3,4,5"
assert links[403][-31615]=="Power%:2" and links[403][1066008]=="Flat:7%"
assert links[403][562]=="Crit:5" and links[403][591]=="!Cast%:-100"
assert 563 in links[403] and -31615 in links[403] and -31620 not in links[403]
assert -31670 not in links[403]
groups = {}
lines = [base, marker + " (tools/build_spell_links.py).", "EchoLedgerSpellSources = {"]
for sid, entries in sorted(links.items()):
    key = tuple(entries.items())
    group = groups.setdefault(key, len(groups)+1)
    lines.append(f" [{sid}]={group},")
lines += ["}", "EchoLedgerSpellGroups = {"]
for entries in groups:
    lines.append(" {" + ",".join(f'[{i}]="{label}"' for i,label in entries) + "},")
lines.append("}")
catalog.write_text("\n".join(lines)+"\n", encoding="utf-8", newline="\n")
print(len(links), "spell IDs,",len(groups),"groups")
