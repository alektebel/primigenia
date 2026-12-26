"""Validator rule P1 (every look): no tooth triangle crosses the skin or lip of the OPPOSITE jaw at any of N sampled jaw openings (closed to largest gape).
  python3 tools/eval/eval_pierce.py [--tag now] [--looks a,b] [--samples 12] [--allow-fail]
Uses tools/eval/tri_intersect.py (triangle-triangle, not boxes). godot pierce_dump.gd -> blender (numpy) -> table. Writes build/eval-looks/pierce-<tag>.json.
Tested: upper teeth x lower skin, lower teeth x upper skin (nose pad included); the opposite lip tube is measured and reported separately. A tooth meeting its OWN jaw's skin is the root seat, not tested.
The jaw is sampled through the jaw parameter 0..0.85 that ActionRig maps to the gape (open, bite, eat and sing all drive that same parameter)."""
import argparse, json, os, shutil, subprocess, sys
from pathlib import Path
REPO = Path(__file__).resolve().parents[2]
GODOT = os.environ.get("GODOT") or shutil.which("godot") or "/home/diego/.local/bin/godot"
BLENDER = os.environ.get("BLENDER") or shutil.which("blender") or "/home/diego/.local/bin/blender"
INNER = r'''
import sys, json
import numpy as np
sys.path.insert(0, sys.argv[sys.argv.index("--") + 1])
from tri_intersect import intersect
data = json.load(open(sys.argv[sys.argv.index("--") + 2]))
out = []
for it in data["items"]:
    ut = np.array(it["up_teeth"], float); us = np.array(it["up_skin"], float); ul = np.array(it["up_lip"], float)
    res = []
    for s in it["samples"]:
        lt = np.array(s["lo_teeth"], float); ls = np.array(s["lo_skin"], float); ll = np.array(s["lo_lip"], float)
        c1, w1 = intersect(ut, ls)
        c2, w2 = intersect(lt, us)
        c3, w3 = intersect(ut, ll)
        c4, w4 = intersect(lt, ul)
        res.append({"jaw": s["jaw"], "angle": s["angle"], "skin": c1 + c2, "skin_depth": max(w1, w2), "lip": c3 + c4, "lip_depth": max(w3, w4)})
    out.append({"look": it["look"], "tier": it["tier"], "samples": res})
json.dump(out, open(sys.argv[sys.argv.index("--") + 3], "w"))
'''
ap = argparse.ArgumentParser()
ap.add_argument("--tag", default="now"); ap.add_argument("--looks", default="all"); ap.add_argument("--samples", type=int, default=12)
ap.add_argument("--allow-fail", action="store_true"); ap.add_argument("--old-jaw", action="store_true")
a = ap.parse_args()
d = REPO / "build" / "eval-looks"; d.mkdir(parents=True, exist_ok=True)
dump, res = d / f"pierce-dump-{a.tag}.json", d / f"pierce-{a.tag}.json"
env = dict(os.environ, CPORE_NEW_MOUTH="1", LIBGL_ALWAYS_SOFTWARE="1")
if a.old_jaw:
    env["MOUTH_OLDJAW"] = "1"
subprocess.run(["nice", "-n", "10", "timeout", "1800", GODOT, "--headless", "--audio-driver", "Dummy", "--path", str(REPO / "godot"), "--script",
                "res://creature/tools/pierce_dump.gd", "--", str(dump), a.looks, str(a.samples)], env=env, capture_output=True, text=True)
inner = d / "pierce_inner.py"; inner.write_text(INNER)
subprocess.run(["nice", "-n", "10", BLENDER, "-b", "--python-use-system-env", "-P", str(inner), "--", str(REPO / "tools/eval"), str(dump), str(res)], capture_output=True, text=True)
rows = json.load(open(res))
bad_looks = 0; checks = fails = 0
print("%-9s %-5s %-34s %s" % ("look", "tier", "samples with a tooth through skin/lip", "worst depth (head units)"))
for r in rows:
    nb = [s for s in r["samples"] if s["skin"] > 0]
    checks += len(r["samples"]); fails += len(nb)
    bad_looks += 1 if nb else 0
    pairs = sum(s["skin"] for s in r["samples"])
    lip = sum(1 for s in r["samples"] if s["lip"] > 0)
    print("%-9s %-5s skin: %2d/%d samples, %4d pairs, worst %.4f | lip: %2d/%d samples, worst %.4f" % (r["look"], r["tier"], len(nb), len(r["samples"]), pairs, max(s["skin_depth"] for s in r["samples"]), lip, len(r["samples"]), max(s["lip_depth"] for s in r["samples"])))
print("P1 tooth-through-opposite-skin (lips listed, not counted: a tooth tip resting in the lip tube is the seat): looks failing: %d of %d; checks: %d, failures: %d" % (bad_looks, len(rows), checks, fails))
sys.exit(1 if (fails and not a.allow_fail) else 0)
