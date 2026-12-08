#!/usr/bin/env python3
"""Writes godot/lab/blobs/data/moves.json and counters.json from core/src/combat.c (starting values, with the source line of each).
The lab-only fields (kind, projectile speed, ...) are declared here and are NOT in the C table: they are the lab's starting values.
Run once; afterwards the JSON is the lab's data (tunable live). godot/lab/blobs/tests/test_blob_lab.gd re-parses combat.c and fails if a C number differs."""
import json, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from c_tables import parse

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
t = parse(os.path.join(ROOT, "core/src/combat.c"))

# lab-only: what the move looks like in blobs (brief section "Attacks")
LAB = {
    "bite": {"kind": "cone"}, "claw_swipe": {"kind": "cone"},
    "tail_strike": {"kind": "back_cone"},
    "stomp": {"kind": "circle"}, "roar": {"kind": "circle"},
    "charge": {"kind": "dash"}, "pounce": {"kind": "dash"}, "peck": {"kind": "dash"},
    "flame": {"kind": "cone"},
    "spit": {"kind": "projectile", "proj_speed": 12.0, "proj_count": 1, "proj_spread": 0.0},
    "quill_volley": {"kind": "projectile", "proj_speed": 14.0, "proj_count": 3, "proj_spread": 0.14},
    "spine_volley": {"kind": "projectile", "proj_speed": 16.0, "proj_count": 3, "proj_spread": 0.12},
    "guard": {"kind": "guard"}, "curl_up": {"kind": "guard"}, "dodge": {"kind": "dodge"},
}
moves = []
for m in t["moves"]:
    m = dict(m)
    m["lab"] = LAB[m["id"]]
    if m["id"] in t["faceoff"]:
        fo = t["faceoff"][m["id"]]
        m["duel"] = {"lunge": fo["lunge"], "recovery": fo["recovery"], "windup": fo["windup"], "source_line": fo["source_line"]}
    moves.append(m)
doc = {"_about": "Starting values copied from core/src/combat.c CP_COMBAT_MOVES (ticks are 100 ms). source_line is the line of each row. "
       "'lab' holds the lab's own fields (starting values, not in the C table). 'duel' is CP_FACEOFF_MOVES (A164), used only under the duel style.",
       "source": "core/src/combat.c", "moves": moves}
base = os.path.join(ROOT, "godot/lab/blobs/data")
json.dump(doc, open(os.path.join(base, "moves.json"), "w"), indent=1)
json.dump({"_about": "CP_COMBAT_COUNTERS rows (first match wins). phases are the defender's. ticks = stagger. source_line is the row.",
           "source": "core/src/combat.c", "counters": t["counters"]}, open(os.path.join(base, "counters.json"), "w"), indent=1)
print("moves", len(moves), "counters", len(t["counters"]))
