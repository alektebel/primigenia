#!/usr/bin/env python3
"""Reads the game's combat tables out of core/src/combat.c (moves, counters, face-off overrides).
Used by gen_blob_data.py to write godot/lab/blobs/data/moves.json and counters.json, and by the lab test to check the copy has not drifted.
Usage: c_tables.py [path/to/combat.c]  -> prints the parsed tables as JSON."""
import json, re, sys

STATUS = ["none", "stun", "bleed", "slow", "fear", "knockdown", "burn"]
FLAGS = {"CB_F_RANGED": "ranged", "CB_F_DASH": "dash", "CB_F_DIR": "dir", "CB_F_SELF": "self", "CB_F_GUARD": "guard",
         "CB_F_EVADE": "evade", "CB_F_SWEEP": "sweep", "CB_F_NO_WATER": "no_water"}
EFFECTS = {"CB_EFF_AVOID": "avoid", "CB_EFF_NEGATE": "negate", "CB_EFF_REDUCE": "reduce", "CB_EFF_BREAK": "break",
           "CB_EFF_PIERCE": "pierce", "CB_EFF_INTERRUPT": "interrupt"}
PHASES = {"CB_PH_WINDUP": "windup", "CB_PH_ACTIVE": "active", "CB_PH_RECOVERY": "recovery"}


def num(s):
    s = s.strip().rstrip("f")
    return float(s)


def parse(path):
    lines = open(path, encoding="utf-8").read().split("\n")
    moves, counters, faceoff = [], [], {}
    in_moves = in_counters = in_fo = False
    for i, ln in enumerate(lines, 1):
        if "CP_COMBAT_MOVES[CB_MOVE_COUNT] = {" in ln:
            in_moves = True
            continue
        if "CP_COMBAT_COUNTERS[] = {" in ln:
            in_counters = True
            continue
        if "CP_FACEOFF_MOVES[CB_MOVE_COUNT] = {" in ln:
            in_fo = True
            continue
        if ln.startswith("};"):
            in_moves = in_counters = in_fo = False
        if in_moves:
            m = re.match(r'\s*\{\s*"(\w+)",\s*(.*?)\}\s*,?\s*$', ln)
            if not m:
                continue
            f = [x.strip() for x in m.group(2).split(",")]
            # windup active recovery reach arc stamina damage status status_ticks flags... part role meter max_targets cooldown
            # flags may contain '|' (no commas), so the field count is fixed
            flags = [FLAGS[x.strip()] for x in f[9].split("|") if x.strip() in FLAGS]
            moves.append({"id": m.group(1), "source_line": i, "windup": int(f[0]), "active": int(f[1]), "recovery": int(f[2]),
                          "reach": num(f[3]), "arc": num(f[4]), "stamina": num(f[5]), "damage": num(f[6]),
                          "status": STATUS[["CB_ST_NONE", "CB_ST_STUN", "CB_ST_BLEED", "CB_ST_SLOW", "CB_ST_FEAR", "CB_ST_KNOCKDOWN", "CB_ST_BURN"].index(f[7])],
                          "status_ticks": int(f[8]), "flags": flags, "role": f[11].replace("CB_ROLE_", "").lower(),
                          "meter_cost": int(f[12]), "max_targets": int(f[13]), "cooldown": int(f[14])})
        elif in_counters:
            pass
        elif in_fo:
            m = re.match(r'\s*\[CB_(\w+)\]\s*=\s*\{\s*([\d.]+)f?,\s*(\d+),\s*(\d+)\s*\}', ln)
            if m:
                faceoff[m.group(1).lower()] = {"lunge": float(m.group(2)), "recovery": int(m.group(3)), "windup": int(m.group(4)), "source_line": i}
    names = [m["id"] for m in moves]
    # counters: re-scan joining continuation lines (an entry can span two lines)
    out_c = []
    in_counters = False
    buf = ""
    start = 0
    for i, ln in enumerate(lines, 1):
        if "CP_COMBAT_COUNTERS[] = {" in ln:
            in_counters = True
            continue
        if in_counters and ln.startswith("};"):
            break
        if not in_counters:
            continue
        s = ln.strip()
        if not s.startswith("{") and not buf:
            continue
        if not buf:
            start = i
        buf += " " + s
        if buf.count("{") == buf.count("}") and buf.strip().endswith("},"):
            body = buf.strip()[1:-2]
            ph = [PHASES[x] for x in re.findall(r"CB_PH_BIT\((CB_PH_\w+)\)", body)]
            body2 = re.sub(r"CB_PH_BIT\(CB_PH_\w+\)(\s*\|\s*CB_PH_BIT\(CB_PH_\w+\))*", "PH", body)
            p = [x.strip() for x in body2.split(",")]
            atk, dfn, _, eff, ticks, gap, mult, sta = p
            def mv(x):
                return None if x == "-1" else x.replace("CB_", "").lower()
            out_c.append({"attack": mv(atk), "defend": mv(dfn), "phases": ph, "effect": EFFECTS["CB_EFF_" + eff.replace("CB_EFF_", "")],
                          "ticks": int(ticks), "max_gap": num(gap), "mult": num(mult), "stamina": num(sta), "source_line": start})
            buf = ""
    return {"moves": moves, "counters": out_c, "faceoff": faceoff}


if __name__ == "__main__":
    print(json.dumps(parse(sys.argv[1] if len(sys.argv) > 1 else "core/src/combat.c"), indent=1))
