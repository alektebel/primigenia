#!/usr/bin/env python3
"""Guard: every creature's eye centre stays where the genome put it (where integrate/all-fixes drew it).

  python3 tools/eval/eye_position_guard.py [--run]      # --run first runs godot/devtools/tools/eye_guard.gd (headless) for both switches

Tolerance: 0.25 globe radii (the new socket sinks the globe .26 r behind the skin where the old eye sank .12 r, and .09 r more on a welded cap,
so ~.12-.2 r is the deliberate part), and never less than 4 mm. Exit 1 on any creature outside it. Baseline: looks/eye_positions_base.json.
Eyes that collide with a horn at the genome's own spot are NOT moved; the eye_probe `clearance` rule reports them (see docs/briefs/eyes-fix-round.md).
"""
import json, math, os, subprocess, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
TOL = 0.25
base = json.loads((ROOT / "tools/eval/looks/eye_positions_base.json").read_text())
bad = 0
for sw in ("0", "1"):
    out = ROOT / f"build/guard/positions-{sw}.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    if "--run" in sys.argv:
        subprocess.run(["nice", "-n", "10", "timeout", "300", "godot", "--headless", "--audio-driver", "Dummy", "--path", str(ROOT / "godot"), "--script",
                        "res://devtools/tools/eye_guard.gd", "--", str(out), sw], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    rows = {r["id"]: r for r in json.loads(out.read_text()) if r["tier"] == "high"}
    for cid, eyes in base[sw].items():
        now = sorted(rows[cid]["centres"], key=lambda e: e["c"][0])
        old = sorted(eyes, key=lambda e: e["c"][0])
        if len(now) != len(old):
            print("FAIL", sw, cid, "eye count", len(old), "->", len(now)); bad += 1; continue
        for a, b in zip(old, now):
            d = math.dist(a["c"], b["c"])
            lim = max(TOL * max(a["r"], b["r"]), 0.004)
            if d > lim:
                print(f"FAIL switch {sw} {cid}: moved {d*1000:.1f} mm = {d/max(a['r'], b['r']):.2f} r (limit {lim*1000:.1f} mm)"); bad += 1
print("eye position guard:", "FAILED" if bad else "ok (13 creatures, both switches)")
sys.exit(1 if bad else 0)
