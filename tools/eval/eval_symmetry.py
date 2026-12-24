#!/usr/bin/env python3
"""Part symmetry rule (owner 2026-12-22: "fix the thorns so that they are symmetrical").

  python3 tools/eval/eval_symmetry.py [--bodies merodeador,zanco] [--allow-fail]

Paired parts and legs must be mirror images across the body's midplane, midline parts must be their own mirror image (position, rotation,
scale and shape, all read from the built meshes at rest). Tolerance: 3 % of the part's size, at least 6 mm (STARTING VALUE); a part fails when
more than 2 % of its surface points are farther than that from their mirror point.
A creature may declare an intended asymmetry in its data: "asymmetric": ["cuerno"] (part ids). Anything else fails.
Probe: godot/devtools/collide/symmetry_probe.gd. Output: build/eval-symmetry/report.json.
"""
import argparse, json, os, shutil, subprocess, sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
GODOT = os.environ.get("GODOT") or shutil.which("godot") or "/home/diego/.local/bin/godot"
SHARE = 0.02
DATA = ["rondo", "zanco", "espinodo", "garfio", "acechalunas", "babosa", "brujula", "corona", "merodeador", "hatchling", "cuarteta", "flyer",
        "starters/a_grazer", "starters/b_runner", "starters/c_sprawler", "starters/d_knuckle", "starters/e_first"]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--bodies", default=",".join(DATA))
    ap.add_argument("--allow-fail", action="store_true")
    a = ap.parse_args()
    d = REPO / "build/eval-symmetry"
    d.mkdir(parents=True, exist_ok=True)
    job, out = d / "job.json", d / "report.json"
    out.unlink(missing_ok=True)
    job.write_text(json.dumps({"out": str(out), "bodies": a.bodies.split(",")}))
    with open(d / "probe.log", "w") as log:
        subprocess.run(["nice", "-n", "10", "timeout", "900", GODOT, "--headless", "--audio-driver", "Dummy", "--path", str(REPO / "godot"),
                        "--script", "res://devtools/collide/symmetry_probe.gd", "--", str(job)], stdout=log, stderr=subprocess.STDOUT,
                       env=dict(os.environ, LIBGL_ALWAYS_SOFTWARE="1"))
    if not out.exists():
        sys.exit("symmetry probe failed, see " + str(d / "probe.log"))
    bad = 0
    print("| creature | parts checked | result (part #index: kind, worst miss cm / allowed cm, share off) |")
    print("|---|---|---|")
    for b in json.loads(out.read_text()):
        if "error" in b:
            print(f"| {b['body']} | - | ERROR {b['error']} |")
            bad += 1
            continue
        if b["plan"] == "radial":
            print(f"| {b['body']} | - | radial body: no midplane, not judged |")
            continue
        declared = json.loads((REPO / f"godot/game/data/{b['body']}.json").read_text()).get("asymmetric", [])
        single = {i for i, p in enumerate(json.loads((REPO / f"godot/game/data/{b['body']}.json").read_text())["parts"]) if p.get("single")}
        fails, allowed = [], []
        for r in b["rows"]:
            if r["share"] > SHARE:
                s = f"{r['type']} #{r['index']}: {r['kind']}, {100 * r['miss']:.1f}/{100 * r['tol']:.1f}, {100 * r['share']:.0f} %"
                (allowed if r["type"] in declared or r["index"] in single else fails).append(s)
        bad += len(fails)
        text = "ok" if not fails else "FAIL " + "; ".join(fails)
        if allowed:
            text += " (declared: " + "; ".join(allowed) + ")"
        print(f"| {b['body']} | {len(b['rows'])} | {text} |")
    print(f"{bad} asymmetric parts")
    sys.exit(0 if a.allow_fail or bad == 0 else 1)


if __name__ == "__main__":
    main()
