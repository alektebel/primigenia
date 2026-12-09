#!/usr/bin/env python3
"""Movement eval driver (docs/briefs/motion-eval.md).

  tools/loco/motion_eval.py run --label <label> [--sets fixed,bank] [--fresh <seed>:<n>] [--shards 3] [--courses a,b] [--bodies id,id] [--sheets]
  tools/loco/motion_eval.py sheets <label>          make the contact sheets of the 10 worst cases (software GL)
  tools/loco/motion_eval.py case <body> <course>    one case, printed (replay of a case from cases.json by its id)

`run` starts SHARDS Godot processes (headless, niced, each with a timeout; their pids are kept and only those are waited on or killed),
merges their JSON lines into docs/evidence/loco/movement-eval/<label>/cases.json (cases in body order then course order: the file does not depend on the
number of shards), writes run.json (commit, wall time: these two are NOT part of the determinism claim), and runs eval_summary.py.
Python 3 standard library only."""
import argparse
import json
import os
import shutil
import subprocess
import sys
import time

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
EVAL = os.path.join(ROOT, "docs", "evidence", "loco", "movement-eval")
GODOT = os.environ.get("GODOT", "godot")
COURSES = ["walk", "gallop", "turn", "climb", "steps", "flat_walk", "flat_trot", "flat_run", "stopgo", "slope_up", "slope_down",
           "cross_slope", "rough", "drop", "jump", "turn90_walk", "turn90_run", "turn90_sprint", "turn180_walk", "turn180_run", "turn180_sprint",
           "zigzag_walk", "zigzag_run", "zigzag_sprint", "climb_up", "climb_down", "climb_side", "dig"]


def commit():
    try:
        return subprocess.check_output(["git", "-C", ROOT, "rev-parse", "--short", "HEAD"], text=True).strip()
    except Exception:
        return "unknown"


def godot_cmd(script, args, gl=False, timeout=1800):
    base = ["nice", "-n", "10", "timeout", str(timeout), GODOT, "--audio-driver", "Dummy", "--fixed-fps", "30", "--path", os.path.join(ROOT, "godot")]
    if gl:
        base = ["xvfb-run", "-a"] + base + ["--rendering-driver", "opengl3", "--resolution", "640x360"]
    else:
        base = base[:6] + ["--headless"] + base[6:]
    return base + ["--script", script, "--"] + args


# The --quick subset (under 3 minutes): 5 fixed bodies and the first 8 of the bank, every course (BANK_SEED0 + 7919 k, godot/devtools/zoo/motion_bodies.gd).
QUICK_BODIES = ["zoo:startB", "zoo:hero", "zoo:mite", "zoo:centipede", "canon:tragarenas"] + ["bank:%d" % (20261207 + 7919 * k) for k in range(8)]


def run(a):
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import eval_lock
    eval_lock.acquire(a.label)
    try:
        _run(a)
    finally:
        eval_lock.release()


def _run(a):
    if a.quick and not a.bodies:
        a.bodies = ",".join(QUICK_BODIES)
    out = os.path.join(EVAL, a.label)
    work = os.path.join(out, ".work")
    shutil.rmtree(work, ignore_errors=True)
    os.makedirs(work)
    t0 = time.time()
    common = ["out=" + work]
    if a.bodies:
        common.append("bodies=" + a.bodies)
    else:
        common.append("set=" + a.sets)
    if a.fresh:
        common.append("fresh=" + a.fresh)
    if a.courses:
        common.append("courses=" + a.courses)
    procs = []
    for k in range(a.shards):
        cmd = godot_cmd("res://devtools/zoo/motion_eval.gd", common + ["shard=%d/%d" % (k, a.shards)])
        log = open(os.path.join(work, "shard_%d.log" % k), "w")
        p = subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL)
        procs.append((p, log))
        with open(os.path.join(work, "shard_%d.pid" % k), "w") as f:
            f.write(str(p.pid))
    try:
        for p, log in procs:
            p.wait()
            log.close()
    except KeyboardInterrupt:
        for p, log in procs:
            p.terminate()          # only the processes started here
        raise
    wall = time.time() - t0
    bad = [i for i, (p, _) in enumerate(procs) if p.returncode != 0]
    if bad:
        print("shards failed:", bad, "see", work)
        sys.exit(1)
    bodies = json.load(open(os.path.join(work, "bodies.json")))
    cases = []
    for k in range(a.shards):
        for line in open(os.path.join(work, "cases_%d.jsonl" % k)):
            if line.strip():
                cases.append(json.loads(line))
    order = {b: i for i, b in enumerate(bodies)}
    corder = {c: i for i, c in enumerate(COURSES)}
    cases.sort(key=lambda c: (order.get(c["body"], 1 << 30), corder.get(c["course"], 1 << 30)))
    os.makedirs(out, exist_ok=True)
    with open(os.path.join(out, "cases.json"), "w") as f:
        f.write('{"version": 1,\n"bodies": ')
        json.dump(bodies, f, sort_keys=True, separators=(",", ":"))
        f.write(',\n"cases": [\n')
        f.write(",\n".join(json.dumps(c, sort_keys=True, separators=(",", ":")) for c in cases))
        f.write("\n]}\n")
    json.dump({"commit": commit(), "wall_s": round(wall, 1), "shards": a.shards, "sets": a.sets, "fresh": a.fresh, "quick": bool(a.quick), "cases": len(cases)},
              open(os.path.join(out, "run.json"), "w"), indent=1)
    shutil.rmtree(work, ignore_errors=True)
    subprocess.check_call([sys.executable, os.path.join(ROOT, "tools", "loco", "eval_summary.py"), out], stdout=subprocess.DEVNULL)
    print("motion eval %s: %d cases in %.0f s, summary %s" % (a.label, len(cases), wall, os.path.join(out, "summary.md")))
    if a.sheets:
        sheets(argparse.Namespace(label=a.label))


def sheets(a):
    out = os.path.join(EVAL, a.label)
    worst = json.load(open(os.path.join(out, "worst.json")))
    data = json.load(open(os.path.join(out, "cases.json")))
    sd = os.path.join(out, "sheets")
    shutil.rmtree(sd, ignore_errors=True)
    os.makedirs(sd)
    specs = []
    for w in worst:
        specs.append("%s@%s@%d@%d@%s" % (w["body"], w["course"], w["centre"], w["frames"], w["sheet"]))
    env = dict(os.environ, LIBGL_ALWAYS_SOFTWARE="1")
    cmd = godot_cmd("res://devtools/zoo/motion_sheet.gd", ["out=" + sd, "specs=" + ";".join(specs), "overlay=1"], gl=True, timeout=1200)
    p = subprocess.Popen(cmd, env=env, stdin=subprocess.DEVNULL, stdout=open(os.path.join(sd, "sheets.log"), "w"), stderr=subprocess.STDOUT)
    p.wait()
    print("sheets: %d written to %s (exit %d)" % (len([f for f in os.listdir(sd) if f.endswith(".jpg")]), sd, p.returncode))
    del data


def case(a):
    work = os.path.join("/tmp", "motion-eval-case-%d" % os.getpid())
    os.makedirs(work, exist_ok=True)
    cmd = godot_cmd("res://devtools/zoo/motion_eval.gd", ["out=" + work, "case=%s@%s" % (a.body, a.course), "bodies=" + a.body])
    p = subprocess.Popen(cmd, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    p.wait()
    for line in open(os.path.join(work, "cases_0.jsonl")):
        print(json.dumps(json.loads(line), indent=1, sort_keys=True))
    shutil.rmtree(work, ignore_errors=True)


def report(a):
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from eval_summary import load, case_report
    d, data = load(a.label)
    for c in data["cases"]:
        if c["body"] == a.body and c["course"] == a.course:
            sys.stdout.write(case_report(c, data["bodies"][c["body"]]))
            return
    sys.exit("no such case in %s" % d)


def main():
    ap = argparse.ArgumentParser()
    sp = ap.add_subparsers(dest="cmd", required=True)
    r = sp.add_parser("run")
    r.add_argument("--label", required=True)
    r.add_argument("--sets", default="fixed,bank")
    r.add_argument("--fresh", default="")
    r.add_argument("--shards", type=int, default=3)
    r.add_argument("--courses", default="")
    r.add_argument("--bodies", default="")
    r.add_argument("--sheets", action="store_true")
    r.add_argument("--quick", action="store_true", help="12 bodies x every course (under 3 minutes): for iterating on one fix")
    s = sp.add_parser("sheets")
    s.add_argument("label")
    rp = sp.add_parser("report", help="the fault timeline of one case of a finished run")
    rp.add_argument("label")
    rp.add_argument("body")
    rp.add_argument("course")
    c = sp.add_parser("case")
    c.add_argument("body")
    c.add_argument("course")
    a = ap.parse_args()
    {"run": run, "sheets": sheets, "case": case, "report": report}[a.cmd](a)


if __name__ == "__main__":
    main()
