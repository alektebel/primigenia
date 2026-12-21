#!/usr/bin/env python3
"""Self-collision checker (COLL-1, A250.2): creatures x motions, real posed meshes, no rendering.

  python3 tools/eval/eval_collide.py [--quick] [--set named,random,bank,controls] [--workers 8] [--motions all|reduced|a,b]
                                     [--bodies spec,spec] [--update-baseline] [--label run]
  make eval-collide            (exit 1 when faults exceed tools/eval/collide-baseline.json)
  make eval-collide-quick

Probe: godot/devtools/collide/collide_probe.gd (headless). Output: build/eval-collide/<label>/report.json + report.md.
Body specs: data:<p> review:<id>[:<look>] rand:<seed> bank:<seed> ctl:<name>  (see collide_probe.gd).
A FAULT = the checker's depth over the body's threshold on 2+ consecutive samples (thresholds in the probe, from the body length).
"""
import argparse, json, os, shutil, subprocess, sys, time
from collections import Counter, defaultdict
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
GODOT = os.environ.get("GODOT") or shutil.which("godot") or "/home/diego/.local/bin/godot"
BASELINE = REPO / "tools/eval/collide-baseline.json"

# the 15 review creatures of tools/media/criaturas.py (id, swap look of its second version or None)
REVIEW = [("rondo", "bear"), ("zanco", "horse"), ("espinodo", None), ("garfio", None), ("acechalunas", "croc"), ("babosa", "rodent"),
          ("brujula", None), ("corona", None), ("merodeador", None), ("hatchling", "rodent"), ("starters/a_grazer", "horse"),
          ("starters/b_runner", "wolf"), ("starters/c_sprawler", "croc"), ("starters/d_knuckle", "bear"), ("starters/e_first", None)]
EXTRA_DATA = ["cuarteta", "flyer"]          # other creature files of godot/game/data
BANK_SEED0, BANK_STEP, BANK_COUNT = 20261207, 7919, 60
RAND_SEED0, RAND_COUNT = 5000, 200
CONTROLS = ["clean_blob", "clean_snake", "clean_table", "legs_cross", "tail_through_body", "horn_in_body", "canine_long", "neck_180",
            "foot_under_ground", "leg_through_belly"]
QUICK = ["review:merodeador", "review:garfio", "review:zanco", "review:babosa", "rand:5001", "bank:%d" % BANK_SEED0]
QUICK_MOTIONS = ["idle", "walk", "run", "walk_turn_l", "back", "walk_up", "act:bite", "act:charge", "act:death", "act:roar"]


RB_SAMPLES = 100     # random/bank bodies: the reduced motion set, at most 100 samples each (keeps 260 bodies inside the time budget)


def bodies_for(sets):
    out = []
    if "named" in sets:
        for gid, swap in REVIEW:
            out.append(f"review:{gid}")
            if swap:
                out.append(f"review:{gid}:{swap}")
        out += [f"review:{g}" for g in EXTRA_DATA]
    if "random" in sets:
        out += [f"rand:{RAND_SEED0 + k}" for k in range(RAND_COUNT)]
    if "bank" in sets:
        out += [f"bank:{BANK_SEED0 + BANK_STEP * k}" for k in range(BANK_COUNT)]
    if "controls" in sets:
        out += [f"ctl:{c}" for c in CONTROLS]
    return out


def motions_for(body, arg):
    if arg not in ("all", "reduced"):
        return arg.split(",")
    if body.startswith(("rand:", "bank:")):
        return "reduced" if arg == "all" else arg
    return arg


def run_shard(idx, specs, motions, out_dir, new_mouth, max_samples):
    """One Godot process per (motion set) group; returns the Popen list."""
    procs = []
    groups = defaultdict(list)
    for s in specs:
        groups[json.dumps(motions_for(s, motions))].append(s)
    for gi, (m, ss) in enumerate(groups.items()):
        job = {"out": str(out_dir / f"shard{idx}_{gi}.json"), "bodies": ss, "motions": json.loads(m), "new_mouth": new_mouth, "max_samples": (min(max_samples, RB_SAMPLES) if json.loads(m) == "reduced" else max_samples)}
        jp = out_dir / f"job{idx}_{gi}.json"
        jp.write_text(json.dumps(job))
        log = open(out_dir / f"shard{idx}_{gi}.log", "w")
        cmd = ["nice", "-n", "10", "timeout", "3000", GODOT, "--headless", "--audio-driver", "Dummy", "--path", str(REPO / "godot"),
               "--script", "res://devtools/collide/collide_probe.gd", "--", str(jp)]
        procs.append((subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT, env=dict(os.environ, LIBGL_ALWAYS_SOFTWARE="1")), Path(job["out"])))
    return procs


def collect(files):
    results, infos, bad = [], [], []
    for f in files:
        if not f.exists():
            bad.append(str(f))
            continue
        d = json.loads(f.read_text())
        results += d["results"]
        infos += d["infos"]
        if not d.get("done"):
            bad.append(str(f) + " (incomplete)")
    return results, infos, bad


def short(k):
    return k.replace("part-part", "pp").replace("part-body", "pb").replace("body-body", "bb")


def summarize(results, infos):
    faults = []
    for r in results:
        for f in r["findings"]:
            if f["fault"]:
                faults.append(dict(body=r["body"], motion=r["motion"], **f))
    by_class = Counter(f["cls"] for f in faults)
    bodies_with = sorted({f["body"] for f in faults})
    per_body = Counter(f["body"] for f in faults)
    return faults, by_class, bodies_with, per_body


GROUPS = [("quieto", lambda m: m == "idle" or m == "static"), ("andar", lambda m: m == "walk"), ("correr", lambda m: m in ("run", "sprint")),
          ("girar", lambda m: m.startswith(("turn_", "walk_turn", "run_turn"))), ("atrás/lado", lambda m: m == "back" or m.startswith("side_")),
          ("cuesta", lambda m: m.endswith(("_up", "_down"))), ("acciones", lambda m: m.startswith("act:"))]


def write_report(out, results, infos, bad, wall, args):
    faults, by_class, bodies_with, per_body = summarize(results, infos)
    L = {i["body"]: i for i in infos}
    lines = [f"# eval-collide report ({args.label})", "",
             f"{len(infos)} bodies, {len(results)} body x motion runs, {sum(r['n'] for r in results)} samples, wall {wall/60:.1f} min. "
             f"Fault = depth over the body threshold on 2+ consecutive samples.", ""]
    if bad:
        lines += ["**Incomplete shards:** " + ", ".join(bad), ""]
    lines += [f"## Totals", "", f"- faults (body x motion x pair): **{len(faults)}**", f"- bodies with a fault: **{len(bodies_with)} of {len(infos)}**",
              "- by class: " + ", ".join(f"{k} {v}" for k, v in by_class.most_common()), ""]
    lines += ["## Top 30 faults (by depth relative to body length)", "", "| # | body | motion | class | a | b | depth cm | % length | samples over |", "|--|--|--|--|--|--|--:|--:|--:|"]
    top = sorted(faults, key=lambda f: -f["rel"])[:30]
    for i, f in enumerate(top, 1):
        lines.append(f"| {i} | {f['body']} | {f['motion']} | {f['cls']} | {f['a']} | {f['b']} | {f['worst']*100:.1f} | {f['rel']*100:.2f} | {f['over']} |")
    lines += ["", "## Creature x motion (worst fault depth in cm, class and pair; `-` clean)", ""]
    named = [i for i in infos if not i["body"].startswith(("rand:", "bank:"))]
    cols = [g for g, _ in GROUPS]
    lines += ["| body | " + " | ".join(cols) + " |", "|--|" + "--|" * len(cols)]
    for info in named:
        cells = []
        for g, pred in GROUPS:
            best = None
            for r in results:
                if r["body"] != info["body"] or not pred(r["motion"]):
                    continue
                for f in r["findings"]:
                    if f["fault"] and (best is None or f["rel"] > best[0]["rel"]):
                        best = (f, r["motion"])
            cells.append("-" if best is None else f"{best[0]['worst']*100:.1f} {short(best[0]['cls'])} {best[0]['a']}/{best[0]['b']} ({best[1]})")
        lines.append(f"| {info['body']} | " + " | ".join(cells) + " |")
    rand = [i for i in infos if i["body"].startswith(("rand:", "bank:"))]
    if rand:
        nf = sum(1 for i in rand if per_body.get(i["body"]))
        lines += ["", f"Random bodies (rand + bank): {len(rand)}, with a fault: {nf}. Their rows are in report.json.", ""]
    cm = Counter()
    for f in faults:
        cm[(f["cls"], f["a"].split("_")[0].split(".")[0].split("/")[0])] += 1
    lines += ["## Commonest fault kinds (class, part type)", "", "| class | part | faults |", "|--|--|--:|"]
    for (c, p), n in cm.most_common(25):
        lines.append(f"| {c} | {p} | {n} |")
    (out / "report.md").write_text("\n".join(lines) + "\n")
    (out / "report.json").write_text(json.dumps({"infos": infos, "results": results, "faults": faults, "incomplete": bad, "wall_s": wall}))


def baseline_of(faults, infos):
    named = {i["body"] for i in infos}
    cls = Counter(f["cls"] for f in faults)
    per = Counter(f["body"] for f in faults)
    return {"total": len(faults), "by_class": dict(cls), "per_body": dict(per), "bodies": sorted(named)}


def gate(faults, infos):
    if not BASELINE.exists():
        print("no baseline committed (run with --update-baseline)")
        return 0
    b = json.loads(BASELINE.read_text())
    now = baseline_of(faults, infos)
    scope = set(b["bodies"]) & set(now["bodies"])
    if not scope:
        print("baseline and this run share no body: gate skipped")
        return 0
    bad = []
    for body in scope:
        if now["per_body"].get(body, 0) > b["per_body"].get(body, 0):
            bad.append(f"{body}: {now['per_body'].get(body, 0)} faults, baseline {b['per_body'].get(body, 0)}")
    tot_now = sum(now["per_body"].get(x, 0) for x in scope)
    tot_b = sum(b["per_body"].get(x, 0) for x in scope)
    print(f"faults {tot_now} on {len(scope)} bodies of the baseline (baseline {tot_b})")
    if bad:
        print("WORSE than the baseline:\n  " + "\n  ".join(bad))
        return 1
    return 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--quick", action="store_true")
    ap.add_argument("--set", default="named,random,bank")
    ap.add_argument("--bodies", default="")
    ap.add_argument("--motions", default="all")
    ap.add_argument("--workers", type=int, default=int(os.environ.get("COLLIDE_WORKERS", "8")))
    ap.add_argument("--label", default="run")
    ap.add_argument("--no-new-mouth", action="store_true")
    ap.add_argument("--max-samples", type=int, default=400)
    ap.add_argument("--update-baseline", action="store_true")
    ap.add_argument("--no-gate", action="store_true")
    ap.add_argument("--wall", type=float, default=0.0, help="wall seconds to print in a merged report")
    ap.add_argument("--merge", default="", help="comma list of labels under build/eval-collide: combine their shard files into --label (no run)")
    a = ap.parse_args()
    if a.quick:
        specs, motions = QUICK, ",".join(QUICK_MOTIONS)
        a.label = "quick" if a.label == "run" else a.label
    else:
        specs = a.bodies.split(",") if a.bodies else bodies_for(set(a.set.split(",")))
        motions = a.motions
    if a.merge:
        files = []
        for lb in a.merge.split(","):
            files += sorted((REPO / "build/eval-collide" / lb).glob("shard*_*.json"))
        out = REPO / "build/eval-collide" / a.label
        out.mkdir(parents=True, exist_ok=True)
        results, infos, bad = collect(files)
        seen = {}
        for i in infos:
            seen[i["body"]] = i          # a later label replaces an earlier run of the same body
        keep = set(seen)
        # drop results of bodies re-run in a later label
        last = {}
        for lb in a.merge.split(","):
            for f in sorted((REPO / "build/eval-collide" / lb).glob("shard*_*.json")):
                for r in json.loads(f.read_text())["results"]:
                    last[r["body"]] = lb
        results = []
        for lb in a.merge.split(","):
            for f in sorted((REPO / "build/eval-collide" / lb).glob("shard*_*.json")):
                results += [r for r in json.loads(f.read_text())["results"] if last[r["body"]] == lb]
        infos = list(seen.values())
        write_report(out, results, infos, bad, a.wall, a)
        faults, by_class, bodies_with, per_body = summarize(results, infos)
        print(f"merged {len(infos)} bodies, {len(results)} runs; faults {len(faults)} ({dict(by_class)}) on {len(bodies_with)} bodies")
        if a.update_baseline:
            BASELINE.write_text(json.dumps(baseline_of(faults, infos), indent=1, sort_keys=True))
            print("baseline written", BASELINE)
            return 0
        return 0 if a.no_gate else gate(faults, infos)
    out = REPO / "build/eval-collide" / a.label
    if out.exists():
        shutil.rmtree(out)
    out.mkdir(parents=True)
    t0 = time.time()
    # heavy bodies first, round robin over workers
    chunks = [specs[i::a.workers] for i in range(a.workers)]
    procs = []
    for i, ch in enumerate(chunks):
        if ch:
            procs += run_shard(i, ch, motions, out, not a.no_new_mouth, a.max_samples)
    for p, _ in procs:
        p.wait()
    results, infos, bad = collect([f for _, f in procs])
    wall = time.time() - t0
    write_report(out, results, infos, bad, wall, a)
    faults, by_class, bodies_with, per_body = summarize(results, infos)
    print(f"{len(infos)} bodies, {len(results)} runs, wall {wall/60:.1f} min; faults {len(faults)} ({dict(by_class)}) on {len(bodies_with)} bodies")
    print(f"report: {out/'report.md'}")
    if bad:
        print("incomplete:", bad)
    if a.update_baseline:
        BASELINE.write_text(json.dumps(baseline_of(faults, infos), indent=1, sort_keys=True))
        print("baseline written", BASELINE)
        return 0
    if a.no_gate or "controls" in a.set:
        return 0
    return gate(faults, infos)


if __name__ == "__main__":
    sys.exit(main())
