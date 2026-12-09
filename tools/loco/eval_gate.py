#!/usr/bin/env python3
"""movement-eval gate: runs the eval on the working tree and compares it with the committed baseline.
  tools/loco/eval_gate.py [--quick] [--shards N] [--base <ref>] [--eval-change] [--with-fresh]
  tools/loco/eval_gate.py --accept [--force "<reason>"]      move the BASELINE pointer to the current run (only when the gate passes)
Exit code 0 = PASS (a WARN still passes), 1 = FAIL or an error. Nothing here installs a hook or a timer: when it runs is the owner's decision.

Rules (the baseline is a ratchet; case = one body on one course; "set" = the owner's split, tools/loco/eval_sets.py):
  FAIL  a case of set (a) player-met or (b) zoo is newly broken on a check it passed in the baseline
  FAIL  the number of cases broken on any check goes up in set (a) or (b)
  FAIL  mean plausibility of any course drops by more than PLAUS_TOL (0.02) in set (a) or (b)
  WARN  the same regressions on set (c) the random bank only (for now: the bank is stress, not what the player meets)
  WARN  fresh bodies (--with-fresh, the baseline's own fresh seeds) get worse while the bank gets better: a sign of tuning to the bank
  FAIL  the diff against the base touches a file of the ruler (tools/loco/eval_protected.txt) without --eval-change: "RULER CHANGED"
--quick runs 13 bodies x every course (under 3 minutes) and compares only those cases; a quick run can never be accepted as a baseline."""
import argparse
import json
import os
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
EVAL = os.path.join(ROOT, "docs", "evidence", "loco", "movement-eval")
POINTER = os.path.join(EVAL, "BASELINE")
PROTECTED = os.path.join(HERE, "eval_protected.txt")
PLAUS_TOL = 0.02
CUR = "gate-current"
sys.path.insert(0, HERE)
from eval_sets import GROUPS, group_of, open_cases  # noqa: E402


def sh(*cmd):
    return subprocess.check_output(cmd, cwd=ROOT, text=True, stderr=subprocess.DEVNULL).strip()


def protected_list():
    out = []
    for ln in open(PROTECTED):
        ln = ln.strip()
        if ln and not ln.startswith("#"):
            out.append(ln)
    return out


def changed_files(base):
    """Files that differ from the merge base with `base`, committed or not."""
    try:
        mb = sh("git", "merge-base", "HEAD", base)
    except Exception:
        for alt in ("main", "origin/main"):
            try:
                mb = sh("git", "merge-base", "HEAD", alt)
                break
            except Exception:
                mb = None
        if mb is None:
            return None
    files = set(sh("git", "diff", "--name-only", mb).splitlines())
    files |= set(ln[3:] for ln in sh("git", "status", "--porcelain").splitlines() if ln[:2].strip())
    return files


def touched(files):
    prot = protected_list()
    return sorted(f for f in files if any(f == p or (p.endswith("/") and f.startswith(p)) for p in prot))


def read_pointer():
    if not os.path.exists(POINTER):
        return None
    for ln in open(POINTER):
        if ln.startswith("label:"):
            return ln.split(":", 1)[1].strip()
    return None


def load(label):
    with open_cases(os.path.join(EVAL, label)) as f:
        d = json.load(f)
    run = {}
    rp = os.path.join(EVAL, label, "run.json")
    if os.path.exists(rp):
        run = json.load(open(rp))
    return d, run


def broken_set(c):
    return {k for k, v in c["broken"].items() if v["broken"]}


def mean(a):
    a = [x for x in a if x is not None]
    return sum(a) / len(a) if a else None


def replay(body, course):
    return "godot --path godot -- --zoo-case=%s:%s" % (body.replace(":", "-", 1), course)


def compare(base, cur):
    bm = {(c["body"], c["course"]): c for c in base["cases"] if "broken" in c}
    cm = {(c["body"], c["course"]): c for c in cur["cases"] if "broken" in c}
    common = [k for k in cm if k in bm and k[1] != "climb"]         # the legacy climb course (unclimbable ramps) is not a gate course
    res = {}
    for gk, _ in GROUPS:
        keys = [k for k in common if group_of(k[0]) == gk]
        newly, fixed = [], []
        tot_b, tot_c = {}, {}
        for k in keys:
            b, c = broken_set(bm[k]), broken_set(cm[k])
            for chk in c - b:
                newly.append((k[0], k[1], chk, cm[k]["broken"][chk]))
            for chk in b - c:
                fixed.append((k[0], k[1], chk))
            for chk in b:
                tot_b[chk] = tot_b.get(chk, 0) + 1
            for chk in c:
                tot_c[chk] = tot_c.get(chk, 0) + 1
        courses = sorted(set(k[1] for k in keys))
        dplaus = {}
        for co in courses:
            pb = mean([bm[k]["plausibility"] for k in keys if k[1] == co])
            pc = mean([cm[k]["plausibility"] for k in keys if k[1] == co])
            if pb is not None and pc is not None:
                dplaus[co] = pc - pb
        res[gk] = {"n": len(keys), "newly": newly, "fixed": fixed, "tot_b": tot_b, "tot_c": tot_c, "dplaus": dplaus,
                   "broken_b": sum(1 for k in keys if bm[k]["n_broken"] > 0), "broken_c": sum(1 for k in keys if cm[k]["n_broken"] > 0),
                   "plaus_b": mean([bm[k]["plausibility"] for k in keys]), "plaus_c": mean([cm[k]["plausibility"] for k in keys])}
    return res


def regressions(r):
    """What is wrong in one set's comparison: [] when nothing."""
    out = []
    if r["newly"]:
        out.append("%d case(s) newly broken" % len(r["newly"]))
    up = sorted(k for k in r["tot_c"] if r["tot_c"][k] > r["tot_b"].get(k, 0))
    if up:
        out.append("more cases broken on " + ", ".join("%s (%d to %d)" % (k, r["tot_b"].get(k, 0), r["tot_c"][k]) for k in up))
    down = sorted(co for co, d in r["dplaus"].items() if d < -PLAUS_TOL)
    if down:
        out.append("plausibility fell over %.2f on " % PLAUS_TOL + ", ".join("%s (%+.3f)" % (co, r["dplaus"][co]) for co in down))
    return out


def run_eval(args, label, fresh=""):
    cmd = [sys.executable, os.path.join(HERE, "motion_eval.py"), "run", "--label", label, "--sets", "fixed,bank", "--shards", str(args.shards)]
    if args.quick:
        cmd.append("--quick")
    if fresh:
        cmd += ["--fresh", fresh]
    return subprocess.call(cmd, cwd=ROOT)


def bootstrap(a):
    """The very first baseline: there is nothing to compare with, so --accept needs --force "<reason>" and --no-run (the run is gate-current)."""
    sha = sh("git", "rev-parse", "--short", "HEAD")
    new = "baseline-" + sha
    dst = os.path.join(EVAL, new)
    os.makedirs(dst, exist_ok=True)
    for fn in ("run.json", "summary.md", "worst.json", "triage.md"):
        src = os.path.join(EVAL, CUR, fn)
        if os.path.exists(src):
            subprocess.check_call(["cp", src, dst])
    subprocess.check_call("gzip -n -9 -c %s > %s" % (os.path.join(EVAL, CUR, "cases.json"), os.path.join(dst, "cases.json.gz")), shell=True)
    with open(POINTER, "w") as f:
        f.write("label: %s\n# first baseline, accepted %s at %s\n# force: %s\n" % (new, time.strftime("%Y-%m-%d"), sha, a.force.replace("\n", " ")))
    print("BASELINE created: %s. Commit docs/evidence/loco/movement-eval/BASELINE and %s." % (new, new))
    return 0


def sorted_newly(newly):
    """The newly-broken tuples (set, body, course, check, verdict) by set, then most frames first."""
    return sorted(newly, key=lambda n: (n[0], -n[4]["frames"]))


def print_newly(newly):
    if not newly:
        return
    print("\nNewly broken (set, body, course, check, frames, worst):")
    for gk, body, course, chk, v in newly[:40]:
        print("  (%s) %s %s %s: %d frames, worst %s, first frame %d\n      %s" % (gk, body, course, chk, v["frames"], v["worst"], v["first"], replay(body, course)))
    if len(newly) > 40:
        print("  ... and %d more" % (len(newly) - 40))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--quick", action="store_true")
    ap.add_argument("--shards", type=int, default=6)
    ap.add_argument("--base", default="claude/v0.1-restore")
    ap.add_argument("--eval-change", action="store_true", help="this branch changes the eval itself (its checks, thresholds, courses or seeds)")
    ap.add_argument("--with-fresh", action="store_true")
    ap.add_argument("--accept", action="store_true")
    ap.add_argument("--force", default="")
    ap.add_argument("--no-run", action="store_true", help="compare the existing gate-current run (tests)")
    ap.add_argument("--sheets", type=int, default=5)
    a = ap.parse_args()
    label = read_pointer()
    if label is None and a.accept and a.force and a.no_run:
        return bootstrap(a)
    if label is None or not (os.path.exists(os.path.join(EVAL, label, "cases.json")) or os.path.exists(os.path.join(EVAL, label, "cases.json.gz"))):
        print("GATE ERROR: no baseline (docs/evidence/loco/movement-eval/BASELINE missing or its folder is gone)")
        return 1
    # 1. the ruler
    files = changed_files(a.base)
    hit = touched(files) if files is not None else []
    if hit and not a.eval_change:
        print("GATE FAIL (RULER CHANGED): this diff touches the eval's own checks, thresholds, courses or seeds, which a fix branch must not change:")
        for f in hit:
            print("  " + f)
        print("If the eval itself is what this branch changes, say so: --eval-change, then re-take the baseline (--accept --force \"<reason>\").")
        return 1
    # 2. the run
    t0 = time.time()
    fresh = ""
    if a.with_fresh:
        fresh = (json.load(open(os.path.join(EVAL, label, "run.json"))).get("fresh") or "")
    if not a.no_run:
        rc = run_eval(a, CUR, fresh)
        if rc != 0:
            print("GATE ERROR: the eval run failed (exit %d)" % rc)
            return 1
    base, brun = load(label)
    cur, crun = load(CUR)
    if cur.get("cases") and not a.quick and crun.get("quick"):
        a.quick = True
    res = compare(base, cur)
    # 3. the verdict
    fails, warns = [], []
    for gk, gname in GROUPS:
        r = res[gk]
        if not r["n"]:
            continue
        why = regressions(r)
        if why:
            (fails if gk in ("a", "b") else warns).append("(%s) %s: %s" % (gk, gname.split(":")[0], "; ".join(why)))
    if a.with_fresh and fresh:
        fb = [c for c in base["cases"] if c["body"].startswith("fresh:") and "broken" in c]
        fc = [c for c in cur["cases"] if c["body"].startswith("fresh:") and "broken" in c]
        if fb and fc:
            fw = sum(1 for c in fc if c["n_broken"] > 0) / len(fc) - sum(1 for c in fb if c["n_broken"] > 0) / len(fb)
            cbetter = res["c"]["broken_c"] < res["c"]["broken_b"] if res["c"]["n"] else False
            if fw > 0 and cbetter:
                warns.append("fresh bodies got worse (+%.1f points of cases broken) while the bank got better: tuning to the bank?" % (100.0 * fw))
    verdict = "FAIL" if fails else ("WARN" if warns else "PASS")
    mode = "quick (%d cases compared)" % sum(r["n"] for r in res.values()) if a.quick else "full (%d cases compared)" % sum(r["n"] for r in res.values())
    print("GATE %s: %s; baseline %s; %.0f s. Rule: a regression on set (a) or (b) fails, on the random bank (c) only it warns." % (verdict, mode, label, time.time() - t0))
    for f in fails:
        print("  FAIL " + f)
    for w in warns:
        print("  WARN " + w)
    if a.eval_change:
        print("  note: --eval-change: the ruler differs from the baseline's, so this comparison is information only; re-take the baseline with --accept --force \"<reason>\".")
    print("")
    print("| set | cases | broken cases (baseline, now) | mean plausibility (baseline, now) | newly broken | fixed |")
    print("|---|---|---|---|---|---|")
    for gk, gname in GROUPS:
        r = res[gk]
        if r["n"]:
            print("| (%s) %s | %d | %d, %d | %s, %s | %d | %d |" % (gk, gname.split(":")[0], r["n"], r["broken_b"], r["broken_c"],
                  "-" if r["plaus_b"] is None else "%.3f" % r["plaus_b"], "-" if r["plaus_c"] is None else "%.3f" % r["plaus_c"], len(r["newly"]), len(r["fixed"])))
    newly = [(gk,) + n for gk, _ in GROUPS for n in res[gk]["newly"]]
    print_newly(newly)
    if verdict == "FAIL" and newly and a.sheets > 0:
        sd = os.path.join(EVAL, CUR, "sheets")
        os.makedirs(sd, exist_ok=True)
        seen, specs = set(), []
        for gk, body, course, chk, v in sorted_newly(newly):
            if (body, course) in seen:
                continue
            seen.add((body, course))
            centre = v["first"] if v["first"] >= 15 else -1
            specs.append("%s@%s@%d@%d@%02d_%s_%s.jpg" % (body, course, centre, 300, len(specs) + 1, body.replace(":", "-"), course))
            if len(specs) >= a.sheets:
                break
        sys.path.insert(0, HERE)
        import motion_eval as me
        cmd = me.godot_cmd("res://devtools/zoo/motion_sheet.gd", ["out=" + sd, "specs=" + ";".join(specs), "overlay=1"], gl=True, timeout=900)
        subprocess.call(cmd, env=dict(os.environ, LIBGL_ALWAYS_SOFTWARE="1"), cwd=ROOT, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        print("\nSheets (with the overlay) of %d of them: %s" % (len(specs), sd))
    # 4. accept
    if a.accept:
        if a.quick or crun.get("quick"):
            print("ACCEPT REFUSED: a quick run cannot become the baseline (run the full gate).")
            return 1
        if verdict == "FAIL" and not a.force:
            print("ACCEPT REFUSED: the gate fails; --force \"<reason>\" writes the reason into the pointer file.")
            return 1
        sha = sh("git", "rev-parse", "--short", "HEAD")
        new = "baseline-" + sha
        dst = os.path.join(EVAL, new)
        os.makedirs(dst, exist_ok=True)
        for fn in ("run.json", "summary.md", "worst.json", "triage.md"):
            src = os.path.join(EVAL, CUR, fn)
            if os.path.exists(src):
                subprocess.check_call(["cp", src, dst])
        subprocess.check_call("gzip -n -9 -c %s > %s" % (os.path.join(EVAL, CUR, "cases.json"), os.path.join(dst, "cases.json.gz")), shell=True)
        with open(POINTER, "w") as f:
            f.write("label: %s\n# accepted %s at %s; gate verdict %s\n" % (new, time.strftime("%Y-%m-%d"), sha, verdict))
            if a.force:
                f.write("# force: %s\n" % a.force.replace("\n", " "))
        print("ACCEPTED: BASELINE now names %s. Commit docs/evidence/loco/movement-eval/BASELINE and %s." % (new, new))
        return 0
    return 1 if verdict == "FAIL" else 0


if __name__ == "__main__":
    sys.exit(main())
