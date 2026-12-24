"""P1 EXTENDED, Merodeador's cat mouth (mouth rebuild, stage 0): no tooth triangle may cross any skin triangle of the head at 12 jaw openings from
closed to FULL gape, high and low tier. What the old rule (eval_pierce.py) did not test and this one does: the body's own head triangles (the mesh the
old cap, the welded strip and, in v3, the whole face live in, skinned on the CPU with the jaw bone's pose) and a tooth crossing its OWN jaw's skin
outside its root seat. The upper canine's declared exit window is NOT an exemption here: it is outside the lower lip, so it crosses no triangle.
Each opening is tested at rest and with the head aiming down and to the side (the joints in front of the head bone at the action layer's limit).
  V3_ID=garfio python3 tools/eval/eval_pierce3.py --mode v2|v3 [--tag t] [--samples 12] [--allow-fail]
godot pierce_dump3.gd -> blender (numpy) tri_intersect -> table. Writes build/eval-looks/pierce3-<mode>-<tag>.json."""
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
def T(x):
    return np.array([t[:3] for t in x], float).reshape(-1, 3, 3) if len(x) else np.zeros((0, 3, 3))
def crown(x):
    return np.array([t[:3] for t in x if t[3] == 1], float).reshape(-1, 3, 3) if len(x) else np.zeros((0, 3, 3))
out = []
for it in data["items"]:
    res = []
    for s in it["samples"]:
        body = T(s["body"])
        tu, tl = T(s["teeth_up"]), T(s["teeth_lo"])
        cu, cl = crown(s["teeth_up"]), crown(s["teeth_lo"])
        su, sl = T(s["skin_up"]), T(s["skin_lo"])
        r = {"jaw": s["jaw"], "angle": s["angle"]}
        r["body_up"], w1 = intersect(tu, body)      # upper teeth x body head triangles
        r["body_lo"], w2 = intersect(tl, body)
        r["opp"], w3 = intersect(tu, sl)            # upper teeth x lower jaw skin (v2 separate meshes)
        o2, w4 = intersect(tl, su)
        r["opp"] += o2
        r["own"], w5 = intersect(cu, su)            # crown of upper teeth x own jaw skin (outside the seat)
        o3, w6 = intersect(cl, sl)
        r["own"] += o3
        r["depth"] = max(w1, w2, w3, w4, w5, w6)
        r["total"] = r["body_up"] + r["body_lo"] + r["opp"] + r["own"]
        res.append(r)
    out.append({"mode": it["mode"], "tier": it["tier"], "pose": it.get("pose", "rest"), "samples": res})
json.dump(out, open(sys.argv[sys.argv.index("--") + 3], "w"))
'''
ap = argparse.ArgumentParser()
ap.add_argument("--mode", required=True); ap.add_argument("--tag", default="now"); ap.add_argument("--samples", type=int, default=12)
ap.add_argument("--allow-fail", action="store_true"); ap.add_argument("--reuse", action="store_true")
a = ap.parse_args()
d = REPO / "build" / "eval-looks"; d.mkdir(parents=True, exist_ok=True)
dump, res = d / f"pierce3-dump-{a.mode}-{a.tag}.json", d / f"pierce3-{a.mode}-{a.tag}.json"
env = dict(os.environ, CPORE_NEW_MOUTH="1", LIBGL_ALWAYS_SOFTWARE="1")
env["MOUTH_V3"] = "1" if a.mode == "v3" else "0"
if not a.reuse:
    r = subprocess.run(["nice", "-n", "10", "timeout", "1800", GODOT, "--headless", "--audio-driver", "Dummy", "--path", str(REPO / "godot"), "--script",
                        "res://creature/tools/pierce_dump3.gd", "--", str(dump), str(a.samples)], env=env, capture_output=True, text=True)
    if not dump.exists():
        print(r.stdout[-3000:], r.stderr[-3000:]); sys.exit(2)
inner = d / "pierce3_inner.py"; inner.write_text(INNER)
subprocess.run(["nice", "-n", "10", BLENDER, "-b", "--python-use-system-env", "-P", str(inner), "--", str(REPO / "tools/eval"), str(dump), str(res)], capture_output=True, text=True)
rows = json.load(open(res))
checks = fails = 0
print("mode %s: tooth triangles crossing a skin triangle, by jaw opening (jaw param -> angle rad)" % a.mode)
for r in rows:
    bad = [s for s in r["samples"] if s["total"] > 0]
    checks += len(r["samples"]); fails += len(bad)
    print("%-5s %-4s %-8s failing openings %2d/%d | body(up) %4d body(lo) %4d opposite-skin %4d own-jaw crown %4d | worst depth %.4f m" % (
        a.mode, r["tier"], r["pose"], len(bad), len(r["samples"]), sum(s["body_up"] for s in r["samples"]), sum(s["body_lo"] for s in r["samples"]),
        sum(s["opp"] for s in r["samples"]), sum(s["own"] for s in r["samples"]), max(s["depth"] for s in r["samples"])))
print("P1(extended) %s: checks %d, failures %d, intersecting tooth-triangle pairs %d" % (a.mode, checks, fails, sum(s["total"] for r in rows for s in r["samples"])))
sys.exit(1 if (fails and not a.allow_fail) else 0)
