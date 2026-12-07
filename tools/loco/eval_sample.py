#!/usr/bin/env python3
"""Owner sample for a blind vote (docs/briefs/motion-eval.md step 5).

  tools/loco/eval_sample.py --label <eval label> --before <project root of the BEFORE build> [--after <root>] [--n 10] [--seed 7] [--out <dir>]

Picks N cases from <label>/cases.json (half the worst by broken checks + (1 - plausibility), half random with --seed), renders each in the BEFORE
and the AFTER build with godot/devtools/zoo/motion_sheet.gd (software GL), and stacks the two contact sheets into one JPG per case with the
builds hidden behind the labels X and Y (random order per case). The key (which letter is which build) is written to key.json next to the
images: do not show it to the voter. Both roots must contain this branch's devtools (motion_sheet.gd, motion_eval_core.gd, motion_courses.gd,
motion_bodies.gd, zoo.gd changes): to compare two motion builds, check each out in a worktree and copy godot/devtools/zoo/motion_*.gd,
zoo.gd and zoo_genomes.gd into the older one. The simulation is the same code, so the cases are identical in both.
Needs ImageMagick `convert`. Kills nothing; waits only on the Godot processes it starts."""
import argparse
import json
import os
import random
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
EVAL = os.path.join(ROOT, "docs", "evidence", "loco", "movement-eval")
GODOT = os.environ.get("GODOT", "godot")


def badness(c):
    p = c.get("plausibility")
    n = max(1, c.get("frames", 1))
    sev = sum(min(1.0, v["frames"] / max(1.0, 0.05 * n)) for v in c.get("broken", {}).values() if v["broken"])
    return sev + (1.0 - (p if p is not None else 0.5))


def render(project_root, specs, out):
    os.makedirs(out, exist_ok=True)
    cmd = ["xvfb-run", "-a", "nice", "-n", "10", "timeout", "1500", GODOT, "--audio-driver", "Dummy", "--rendering-driver", "opengl3", "--resolution", "640x360",
           "--fixed-fps", "30", "--path", os.path.join(project_root, "godot"), "--script", "res://devtools/zoo/motion_sheet.gd", "--",
           "out=" + out, "specs=" + ";".join(specs)]
    env = dict(os.environ, LIBGL_ALWAYS_SOFTWARE="1")
    p = subprocess.Popen(cmd, env=env, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    p.wait()
    return p.returncode


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--label", required=True)
    ap.add_argument("--before", required=True)
    ap.add_argument("--after", default=ROOT)
    ap.add_argument("--n", type=int, default=10)
    ap.add_argument("--seed", type=int, default=7)
    ap.add_argument("--out", default="")
    o = ap.parse_args()
    d = o.label if os.path.isdir(o.label) else os.path.join(EVAL, o.label)
    cases = [c for c in json.load(open(os.path.join(d, "cases.json")))["cases"] if "broken" in c]
    rng = random.Random(o.seed)
    ranked = sorted(cases, key=lambda c: (-badness(c), c["body"], c["course"]))
    half = o.n // 2
    pick = ranked[:half]
    rest = [c for c in cases if c not in pick]
    pick += rng.sample(rest, o.n - half)
    out = o.out or os.path.join(d, "sample")
    shutil.rmtree(out, ignore_errors=True)
    os.makedirs(out)
    specs, names = [], []
    for i, c in enumerate(pick, 1):
        name = "%02d_%s_%s.jpg" % (i, c["body"].replace(":", "-"), c["course"])
        names.append((name, c))
        specs.append("%s@%s@-1@%d@%s" % (c["body"], c["course"], c["frames"], name))
    for tag, root in (("before", o.before), ("after", o.after)):
        rc = render(root, specs, os.path.join(out, "_" + tag))
        if rc != 0:
            print("render %s failed (exit %d)" % (tag, rc))
            sys.exit(1)
    key = {}
    for name, c in names:
        a, b = os.path.join(out, "_before", name), os.path.join(out, "_after", name)
        if not (os.path.exists(a) and os.path.exists(b)):
            continue
        swap = rng.random() < 0.5
        x, y = (b, a) if swap else (a, b)
        key[name] = {"X": "after" if swap else "before", "Y": "before" if swap else "after", "case": "%s @ %s" % (c["body"], c["course"]),
                     "why": "worst" if c in pick[:o.n // 2] else "random"}
        subprocess.check_call(["convert", x, "-gravity", "NorthEast", "-pointsize", "56", "-fill", "yellow", "-stroke", "black", "-strokewidth", "2", "-annotate", "+20+10", "X",
                               "(", y, "-gravity", "NorthEast", "-pointsize", "56", "-fill", "yellow", "-stroke", "black", "-strokewidth", "2", "-annotate", "+20+10", "Y", ")",
                               "-append", "-quality", "85", os.path.join(out, name)])
    json.dump(key, open(os.path.join(out, "key.json"), "w"), indent=1)
    shutil.rmtree(os.path.join(out, "_before"))
    shutil.rmtree(os.path.join(out, "_after"))
    print("owner sample: %d blind sheets in %s (key.json holds the answer: keep it from the voter)" % (len(key), out))


if __name__ == "__main__":
    main()
