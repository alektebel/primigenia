#!/usr/bin/env python3
"""Markdown table of the parts the round 3 heuristic changed: build/r3/before.csv vs after.csv (godot/creature/tools/proportions_all.gd)."""
import csv, sys
from pathlib import Path
R = Path(__file__).resolve().parents[2] / "build/r3"
b = list(csv.DictReader(open(R / "before.csv")))
a = list(csv.DictReader(open(R / "after.csv")))
out = ["| creature | part | what | before | after |", "|---|---|---|---|---|"]
seen = set()
for x, y in zip(b, a):
    if x["side"] != "1":
        continue
    if x["part"].startswith("LEG:"):
        for k, lab in (("w_over_torso", "leg width / torso diameter"), ("foot_len_over_w", "foot length / leg width")):
            if x[k] != y[k]:
                key = (x["creature"], x["part"], k, x[k], y[k])
                if key not in seen:
                    seen.add(key)
                    out.append(f"| {x['creature']} | {x['part'][4:]} t{x['t']} | {lab} | {x[k]} | {y[k]} |")
        continue
    for k, lab in (("ex_D", "across x / ring diameter"), ("ey_D", "across y / ring diameter"), ("ez_D", "height-length / ring diameter"), ("ez_B", "height-length / body diameter")):
        if x[k] != y[k]:
            out.append(f"| {x['creature']} | {x['part']} t{x['t']} | {lab} | {x[k]} | {y[k]} |")
    if x["spacing_over_base"] != y["spacing_over_base"] and y["spacing_over_base"]:
        out.append(f"| {x['creature']} | {x['part']} t{x['t']} | spacing / base width | {x['spacing_over_base']} | {y['spacing_over_base']} |")
print("\n".join(out))
