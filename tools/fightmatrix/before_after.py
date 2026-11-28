#!/usr/bin/env python3
"""Appends "push instead of hit, before and after fix/play-1128" to prepass.md. Before: prepass_before_play1128.json (the pre-pass of 9f35ed6b, before the merge).
Both sides use the first definition of the count: an attack order of the masher, decent or skilled bot that ended with the gap grown 1 m+ and no damage, the foe
not fleeing. After, that is the residual plus the three explained causes the pre-pass now separates (roar fear, foe dodge or lunge, foe strafe or step back)."""
import json
import os
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
D = os.path.join(ROOT, "docs", "evidence", "fight-matrix")
b = json.load(open(os.path.join(D, "prepass_before_play1128.json")))
a = json.load(open(os.path.join(D, "prepass.json")))
def tot(d, after):
    orders = flagged = 0
    runs = 0
    for s in d["fight"]:
        if s.get("status") == "needs_c":
            continue
        for k in ("masher", "decent", "skilled"):
            x = s["bots"][k]
            orders += x["attack_orders"]
            flagged += x["push_orders"] + (x["push_explained_fear"] + x["push_explained_foe_dodge"] + x["push_explained_foe_step"] if after else 0)
    return orders, flagged
bo, bf = tot(b, False)
ao, af = tot(a, True)
resid = sum(s["bots"][k]["push_orders"] for s in a["fight"] if s.get("status") != "needs_c" for k in ("masher", "decent", "skilled"))
txt = "\n## Push instead of hit: before and after fix/play-1128\n\n| | attack orders | ended with gap grown 1 m+, no damage, foe not fleeing |\n|---|---|---|\n"
txt += "| before the merge (9f35ed6b) | %d | %d (%.1f%%) |\n| after the merge (same definition) | %d | %d (%.1f%%) |\n" % (bo, bf, 100.0 * bf / bo, ao, af, 100.0 * af / ao)
txt += "\nThe fix (attack on a returning creature engages, player keep-out from wild bodies, pack in every new game) does not change this count: those cases are not in the fights of the matrix. "
txt += "Of the %d, the pre-pass now explains all but **%d**: roar fear (the player runs), the foe dodging or lunging out of reach, the foe strafing or stepping back. The remaining %d are a foe that moved away on its own attack order; none showed a pushed foe (no knockback, no damage).\n" % (af, resid, resid)
open(os.path.join(D, "prepass.md"), "a").write(txt)
print(txt)
