#!/usr/bin/env python3
"""EV-1 eval-dna: lifetime DNA when each task of the first chain becomes active, against what it needs.

  python3 tools/eval/eval_dna.py [--raw build/eval_clumsy.txt.raw] [--seeds 10] [--budget 16000]

The runs are the ones eval-clumsy plays (competent and clumsy bots; their raw result lines). With no --raw file, the runs are played here (--seeds per bot).
The need of the body-change task ("Grow with the spines") is read FROM THE CORE by prologue_threshold.gd (the real nest edit, bisected), not copied:
it is 100 on this branch and 60 once A242.11 lands. The other tasks have no DNA gate: their need is "none" and the table only shows what the player holds.
FAIL when the weakest run is below the need at the moment the body-change task becomes active.
"""
import argparse, os, statistics, subprocess, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import eval_clumsy as ec

ROOT = ec.ROOT
TASKS = ec.TASKS


def threshold(godot):
    tmp = tempfile.mkdtemp(prefix="evdna")
    env = dict(os.environ, XDG_DATA_HOME=os.path.join(tmp, "xdg"), XDG_CONFIG_HOME=os.path.join(tmp, "xdgc"), LIBGL_ALWAYS_SOFTWARE="1")
    p = subprocess.run(["nice", "-n", "10", "timeout", "600", godot, "--headless", "--audio-driver", "Dummy", "--path", os.path.join(ROOT, "godot"),
                        "--script", "res://game/tests/prologue_threshold.gd"], capture_output=True, text=True, env=env)
    for l in (p.stdout + p.stderr).splitlines():
        if l.startswith("THRESHOLD "):
            return int(l.split()[1]) if l.split()[1].isdigit() else None
    return None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--raw", default=os.path.join(ROOT, "build", "eval_clumsy.txt.raw"))
    ap.add_argument("--seeds", type=int, default=10)
    ap.add_argument("--budget", type=int, default=16000)
    ap.add_argument("--jobs", type=int, default=3)
    ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    a = ap.parse_args()
    need = threshold(a.godot)
    if need is None:
        print("EVAL-DNA FAILED: could not read the threshold from the core")
        return 1
    if os.path.exists(a.raw):
        results = ec.parse_raw(open(a.raw).read().splitlines())
        print("eval-dna: runs read from %s (played by eval-clumsy)" % a.raw)
    else:
        results, _ = ec.collect(ec.BOTS, a.seeds, a.budget, a.jobs, a.godot)
        print("eval-dna: %d seeds per bot played here" % a.seeds)
    print("the core's first body change needs %d lifetime DNA (read by bisection on the real nest edit)" % need)
    print("")
    print("| bot | runs | " + " | ".join("DNA when '%s' opens: min / median / max" % t for t in TASKS) + " |")
    print("|---|---|" + "---|" * len(TASKS))
    weakest = None
    short = []
    for b, rows in results.items():
        cells = []
        for t in TASKS:
            v = [int(r["dna_at_" + t]) for r in rows if int(r["dna_at_" + t]) >= 0]
            cells.append("%d / %d / %d (%d runs)" % (min(v), statistics.median(v), max(v), len(v)) if v else "never opened")
        print("| %s | %d | %s |" % (b, len(rows), " | ".join(cells)))
        for r in rows:
            v = int(r["dna_at_evolve"])
            if v >= 0 and (weakest is None or v < weakest[0]):
                weakest = (v, b, r["seed"])
            if v >= 0 and v < need:
                short.append((b, r["seed"], v))
    print("")
    print("task needs: " + "; ".join("%s: %s" % (t, ("%d lifetime DNA" % need) if t == "evolve" else "no DNA gate") for t in TASKS))
    if weakest is None:
        print("EVAL-DNA FAILED: no run opened the body-change task")
        return 1
    print("weakest player at the body-change task: %d DNA (%s, seed %s); need %d; margin %+d" % (weakest[0], weakest[1], weakest[2], need, weakest[0] - need))
    if short:
        print("RUNS BELOW THE NEED when the task opened (%d): " % len(short) + ", ".join("%s seed %s: %d" % s for s in short[:12]))
        print("EVAL-DNA FAILED")
        return 1
    print("EVAL-DNA OK")
    return 0


sys.exit(main())
