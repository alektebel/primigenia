#!/usr/bin/env python3
"""EV-1 eval-clumsy: scripted bad players in the real first-loop world (headless Godot, the C core, the real quest.gd).

  python3 tools/eval/eval_clumsy.py [--seeds 20] [--budget 16000] [--jobs 3] [--bots a,b] [--out FILE]

Each bot plays a bad stretch with real verbs (godot/game/tests/prologue_clumsy.gd), then the competent bot takes over (prologue_bots.gd).
PASS = every run of every bot reaches the last task ("Grow with the spines") within the tick budget, and no run ends in a dead-end state of the model
(the dead-end classes the model finds, read from the real state: no live herd leader to make the call, or too few live grazers left to befriend).
Prints one table (bot, seeds finished, median tick of each task) and the failing runs with their reason. Exit 1 on any failure.
"""
import argparse, os, re, statistics, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BOTS = ["competent", "scout-far", "scout-mound", "dies-in-raid", "ignore-3000", "friend-first", "never-dash", "wrong-targets"]
TASKS = ["egg_back", "friend", "recruit", "nest", "evolve"]


def run_chunk(bot, seeds, budget, godot, tmp):
    env = dict(os.environ, XDG_DATA_HOME=os.path.join(tmp, "xdg"), XDG_CONFIG_HOME=os.path.join(tmp, "xdgc"), LIBGL_ALWAYS_SOFTWARE="1")
    sp = "%d-%d" % (seeds[0], seeds[-1])
    cmd = ["nice", "-n", "10", "timeout", str(60 * 60), godot, "--headless", "--audio-driver", "Dummy", "--path", os.path.join(ROOT, "godot"),
           "--script", "res://game/tests/prologue_eval.gd", "--", "bot=" + bot, "seeds=" + sp, "budget=%d" % budget]
    p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, env=env)   # our own process: killed by its pid below if we are interrupted
    try:
        out, _ = p.communicate()
    except KeyboardInterrupt:
        p.kill()
        raise
    rows = []
    for line in out.splitlines():
        if line.startswith("EVAL "):
            d = dict(kv.split("=", 1) for kv in line[5:].split(" | ")[0].split() if "=" in kv)
            rows.append(d)
    return bot, rows, out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--seeds", type=int, default=20)
    ap.add_argument("--budget", type=int, default=16000)
    ap.add_argument("--jobs", type=int, default=3)
    ap.add_argument("--bots", default=",".join(BOTS))
    ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    ap.add_argument("--out", default="")
    a = ap.parse_args()
    tmp = tempfile.mkdtemp(prefix="evclumsy")
    bots = a.bots.split(",")
    jobs = []
    per = 5
    for b in bots:
        for s in range(1, a.seeds + 1, per):
            jobs.append((b, list(range(s, min(s + per, a.seeds + 1)))))
    results = {b: [] for b in bots}
    logs = []
    with ThreadPoolExecutor(max_workers=a.jobs) as ex:
        futs = [ex.submit(run_chunk, b, s, a.budget, a.godot, tmp) for b, s in jobs]
        for f in futs:
            b, rows, out = f.result()
            results[b] += rows
            logs.append(out)
    lines = []
    lines.append("eval-clumsy: %d seeds per bot, budget %d ticks (10 ticks = 1 s of play)" % (a.seeds, a.budget))
    lines.append("")
    lines.append("| bot | seeds finished | lineage lost | dead end | not finished | " + " | ".join("median tick: " + t for t in TASKS) + " |")
    lines.append("|---|---|---|---|---|" + "---|" * len(TASKS))
    fails = []
    for b in bots:
        rows = results[b]
        fin = [r for r in rows if r["finished"] == "1"]
        lost = [r for r in rows if r["lost"] == "1"]
        dead = [r for r in rows if r.get("dead_end", "none") != "none"]
        stuck = [r for r in rows if r["finished"] != "1" and r["lost"] != "1" and r.get("dead_end", "none") == "none"]
        cells = []
        for t in TASKS:
            v = [int(r[t]) for r in rows if int(r[t]) >= 0]
            cells.append("%d (%d/%d)" % (statistics.median(v), len(v), len(rows)) if v else "-")
        lines.append("| %s | %d/%d | %d | %d | %d | %s |" % (b, len(fin), len(rows), len(lost), len(dead), len(stuck), " | ".join(cells)))
        if len(rows) != a.seeds:
            fails.append("%s: only %d of %d runs reported (the Godot run failed?)" % (b, len(rows), a.seeds))
        for r in rows:
            if r["finished"] != "1":
                why = "lineage lost (three deaths)" if r["lost"] == "1" else ("model dead end: " + r["dead_end"] if r.get("dead_end", "none") != "none" else "budget used up")
                fails.append("%s seed %s: not finished after %s ticks, %s; tasks done at egg_back=%s friend=%s recruit=%s nest=%s evolve=%s, deaths %s, eggs %s" % (
                    b, r["seed"], r["ticks"], why, r["egg_back"], r["friend"], r["recruit"], r["nest"], r["evolve"], r["deaths"], r["eggs"]))
    lines.append("")
    lines.append("(a cell is the median tick over the runs that reached that task, with how many did)")
    lines.append("")
    if fails:
        lines.append("FAILED RUNS (%d):" % len(fails))
        lines += ["  " + f for f in fails]
        lines.append("")
        lines.append("EVAL-CLUMSY FAILED")
    else:
        lines.append("EVAL-CLUMSY OK: every run of every bot reached the last task within the budget")
    text = "\n".join(lines)
    print(text)
    if a.out:
        open(a.out, "w").write(text + "\n")
        open(a.out + ".raw", "w").write("\n".join(l for out in logs for l in out.splitlines() if l.startswith("EVAL ")) + "\n")
    sys.exit(1 if fails else 0)


main()
