#!/usr/bin/env python3
"""Movement eval summary: tools/loco/eval_summary.py <eval dir> [--sheets-rel sheets]
Reads <dir>/cases.json (written by tools/loco/motion_eval.py) and writes <dir>/summary.md (body x course table, totals per check,
set-level checks, the 10 worst cases) and <dir>/worst.json (the worst cases with the frames a contact sheet should show).
Pure Python 3 standard library; a pure function of cases.json, so it can be rerun without the simulation."""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from eval_sets import GROUPS, group_of  # noqa: E402

BROKEN_ORDER = ["face_foe", "fight_slide", "windup_plant", "foot_under", "foot_float", "foot_slide", "knee_flip", "overstretch", "legs_cross", "leg_in_body", "body_in_terrain",
                "accel_spike", "stalled", "far_from_core", "nan", "hover", "dig_still", "dig_no_reach"]
LEGACY_UNCLIMBABLE = ["climb"]      # zoo_course.py ramps of 10-50 degrees: the 40 and 50 degree ramps no body can climb; reported apart from the headline numbers
COURSE_ORDER = ["walk", "gallop", "turn", "climb", "steps", "flat_walk", "flat_trot", "flat_run", "stopgo", "slope_up", "slope_down",
                "cross_slope", "rough", "drop", "jump", "turn90_walk", "turn90_run", "turn90_sprint", "turn180_walk", "turn180_run", "turn180_sprint",
                "zigzag_walk", "zigzag_run", "zigzag_sprint", "climb_up", "climb_down", "climb_side", "dig",
                "fight_approach", "fight_bite", "fight_guard", "fight_dodge", "fight_retreat", "fight_flee", "befriend_approach"]
NOT_COVERED = [
    ("swimming", "the C stage world has no swim state (water deeper than 0.7 m blocks a body, a jump over water above 0.3 m is refused) and the rig has no water behaviour"),
    ("dig with the real ground interaction", "the rig's dig animation is staged (dig_probe.gd drives it with the action dictionary); C has no dig effect on the terrain here, so what is measured is the rig: the head reaching down, or a limb working the ground"),
    ("the steepest grade a body can take (exact)", "C does not expose a per-body climb limit; the climb courses use 85 percent of C's own formula (steer.c cp_steer_body) for the body's leg count and size, so a body that is stronger or weaker than the formula's estimate is staged slightly off its true limit"),
    ("shallow-water wading", "no wading state in C or in the rig: a shallow course would measure plain walking"),
    ("shove", "no impulse operation in the C world (debug ops: teleport, spawn, kill, heal, clock, flags, param, grant); a teleport would test the teleport"),
    ("death ragdoll", "A213 is not built; the course name `death` is reserved and reports not covered"),
    ("flight", "the stage world has no flying body; wings are generated as decoration on walkers only"),
    ("one-sided legs", "the rig builds legs in mirrored pairs and ignores `single` on a leg, so the generator cannot make them"),
]


def load(path):
    d = path if os.path.isdir(path) else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "docs", "evidence", "loco", "movement-eval", path)
    from eval_sets import open_cases
    with open_cases(d) as f:
        return d, json.load(f)


def badness(c):
    """Severity: each broken check counts up to 1 (full weight once it shows in 5 % of the frames), plus (1 - plausibility)."""
    p = c.get("plausibility")
    n = max(1, c.get("frames", 1))
    sev = sum(min(1.0, v["frames"] / max(1.0, 0.05 * n)) for v in c.get("broken", {}).values() if v["broken"])
    return sev + (1.0 - (p if p is not None else 0.5))


def mean(a):
    a = [x for x in a if x is not None]
    return sum(a) / len(a) if a else None


def spearman(xs, ys):
    def rank(v):
        order = sorted(range(len(v)), key=lambda i: v[i])
        r = [0.0] * len(v)
        i = 0
        while i < len(order):
            j = i
            while j + 1 < len(order) and v[order[j + 1]] == v[order[i]]:
                j += 1
            for k in range(i, j + 1):
                r[order[k]] = (i + j) / 2.0 + 1
            i = j + 1
        return r
    if len(xs) < 5:
        return None
    rx, ry = rank(xs), rank(ys)
    mx, my = sum(rx) / len(rx), sum(ry) / len(ry)
    num = sum((a - mx) * (b - my) for a, b in zip(rx, ry))
    den = math.sqrt(sum((a - mx) ** 2 for a in rx) * sum((b - my) ** 2 for b in ry))
    return num / den if den > 0 else None


def replay(body, course):
    return "godot --path godot -- --zoo-case=%s:%s" % (body.replace(":", "-", 1), course)


def case_report(c, body):
    """Small per-case report: the fault timeline (first frame, frames, worst value, leg), the replay command, the body."""
    L = ["# %s on %s\n" % (c["body"], c["course"]),
         "%s%s\n" % (body.get("desc", ""), ("; INVALID ON PURPOSE (%s)" % ", ".join(body["invalid"])) if body.get("invalid") else ""),
         "%d frames at 30 fps (%.1f s), plausibility %s, broken checks %d.\n" % (c["frames"], c["frames"] / 30.0, "-" if c["plausibility"] is None else "%.2f" % c["plausibility"], c["n_broken"]),
         "Replay: `%s`  (keys: Space pause, `.` `,` step, 1-4 slow motion, N / B next / previous fault, O overlay, L loop)\n" % replay(c["body"], c["course"]),
         "| check | broken | first frame | frames | worst | worst at frame | leg or part | runs of frames (from-to) |", "|---|---|---|---|---|---|---|---|"]
    for k in BROKEN_ORDER:
        v = c["broken"].get(k)
        if not v or not v["frames"]:
            continue
        L.append("| %s | %s | %d | %d | %s | %d | %s | %s |" % (k, "yes" if v["broken"] else "no (under the minimum run)", v["first"], v["frames"], v["worst"], v["at"], v["leg"],
                                                       ", ".join("%d-%d" % (a, b) for a, b in v["ranges"])))
    return "\n".join(L) + "\n"


def body_set(b):
    return {"a": "a player-met", "b": "b zoo", "c": "c bank"}[group_of(b)]


def set_level(cases):
    out = []
    by = {}
    for c in cases:
        by.setdefault(c["body"], {})[c["course"]] = c
    # start and stop times grow with size: rank correlation of the stop time against the hip height (Froude scaling: time ~ sqrt(h/g))
    hs, ts, tt = [], [], []
    for b, cs in by.items():
        s = cs.get("stopgo")
        if not s:
            continue
        v = s.get("plausible", {}).get("start_stop", {}).get("value")
        if v and v.get("stop_s") is not None and v.get("hip_height_m", 0) > 0:
            hs.append(v["hip_height_m"])
            ts.append(v["stop_s"])
            tt.append(v["start_s"])
    rho_stop = spearman(hs, ts)
    rho_start = spearman(hs, tt)
    out.append(("stop time grows with size", "rank correlation of stop time with hip height over %d bodies: %s (want above +0.3; Froude scaling says time grows as sqrt(height))" % (len(hs), "n/a" if rho_stop is None else "%+.2f" % rho_stop),
                None if rho_stop is None else (1.0 if rho_stop >= 0.3 else max(0.0, rho_stop / 0.3))))
    out.append(("start time grows with size", "rank correlation of start time with hip height over %d bodies: %s" % (len(hs), "n/a" if rho_start is None else "%+.2f" % rho_start),
                None if rho_start is None else (1.0 if rho_start >= 0.3 else max(0.0, rho_start / 0.3))))
    # on a slope the body does not crouch more: leg extension on the slope against the same body on the flat
    ok, tot = 0, 0
    for b, cs in by.items():
        flat = cs.get("flat_walk", {}).get("l0", {}).get("leg_extension")
        for sl in ("slope_up", "slope_down", "climb"):
            v = cs.get(sl, {}).get("l0", {}).get("leg_extension")
            if flat is not None and v is not None:
                tot += 1
                ok += 1 if v >= flat - 0.05 else 0
    out.append(("no extra crouch on a slope", "%d of %d (body, slope course) pairs keep the leg extension within 0.05 of flat walking" % (ok, tot), (ok / tot) if tot else None))
    return out


def main():
    d, data = load(sys.argv[1])
    sheets = "sheets"
    allc = [c for c in data["cases"] if "error" not in c and "not_covered" not in c]
    legacy = [c for c in allc if c["course"] in LEGACY_UNCLIMBABLE]
    cases = [c for c in allc if c["course"] not in LEGACY_UNCLIMBABLE]
    bodies = data["bodies"]
    run = {}
    rp = os.path.join(d, "run.json")
    if os.path.exists(rp):
        run = json.load(open(rp))
    lines = []
    w = lines.append
    w("# Movement eval summary\n")
    w("label `%s`, commit `%s`, %d bodies x %d courses = %d cases (%d with an error or not covered)\n" % (
        os.path.basename(d.rstrip("/")), run.get("commit", "?"), len(bodies), len(COURSE_ORDER), len(allc), len(data["cases"]) - len(allc)))
    if run.get("wall_s") is not None:
        w("wall time %.0f s on %s shards\n" % (run["wall_s"], run.get("shards", "?")))
    # the owner's split first (2026-12-07: "the last creature movement was already pretty good": the judgement is about set a)
    w("## By body set: (a) what the player meets, (b) the zoo bodies, (c) the random bank\n")
    w("Set (a) is the one the owner's judgement is about; (b) and (c) are stress. Cases with a broken check, hits per check and mean plausibility per set:\n")
    w("| set | bodies | cases | cases with a broken check | mean plausibility | " + " | ".join(BROKEN_ORDER) + " |")
    w("|---|---|---|---|---|" + "---|" * len(BROKEN_ORDER))
    for gk, gname in GROUPS:
        gc = [c for c in cases if group_of(c["body"]) == gk]
        if not gc:
            continue
        gb = sum(1 for c in gc if c["n_broken"] > 0)
        mp = mean([c["plausibility"] for c in gc])
        w("| (%s) %s | %d | %d | %d (%.0f %%) | %s | %s |" % (gk, gname, len(set(c["body"] for c in gc)), len(gc), gb, 100.0 * gb / len(gc), "-" if mp is None else "%.3f" % mp,
                                                       " | ".join(str(sum(1 for c in gc if c["broken"][k]["broken"])) for k in BROKEN_ORDER)))
    ga = [c for c in cases if group_of(c["body"]) == "a"]
    if ga:
        w("\n### Set (a): its 5 worst cases\n")
        w("| # | body | course | broken | plausibility | replay |")
        w("|---|---|---|---|---|---|")
        for i, c in enumerate(sorted(ga, key=lambda c: (-badness(c), c["body"], c["course"]))[:5], 1):
            br = ", ".join("%s (%d)" % (k, c["broken"][k]["frames"]) for k in BROKEN_ORDER if c["broken"][k]["broken"]) or "-"
            w("| %d | %s | %s | %s | %s | `%s` |" % (i, c["body"], c["course"], br, "-" if c["plausibility"] is None else "%.2f" % c["plausibility"], replay(c["body"], c["course"])))
        w("\nSet (a) per course family (cases with a broken check / cases):\n")
        fam = [("walk and run", ["walk", "gallop", "flat_walk", "flat_trot", "flat_run", "stopgo", "rough"]),
               ("turns and zigzag", [c for c in COURSE_ORDER if c.startswith(("turn", "zigzag"))]),
               ("slopes and climbing", ["slope_up", "slope_down", "cross_slope", "climb_up", "climb_down", "climb_side", "steps"]),
               ("jump, drop, dig", ["jump", "drop", "dig"]), ("fight and befriend", [c for c in COURSE_ORDER if c.startswith(("fight", "befriend"))])]
        w("| family | cases broken | mean plausibility |")
        w("|---|---|---|")
        for fname, cs_ in fam:
            fc = [c for c in ga if c["course"] in cs_]
            if fc:
                mp = mean([c["plausibility"] for c in fc])
                w("| %s | %d / %d | %s |" % (fname, sum(1 for c in fc if c["n_broken"] > 0), len(fc), "-" if mp is None else "%.3f" % mp))
    w("")
    # totals
    nb = sum(1 for c in cases if c["n_broken"] > 0)
    w("## Totals\n")
    w("- cases with at least one broken check: **%d of %d** (%.0f %%)" % (nb, len(cases), 100.0 * nb / max(1, len(cases))))
    w("- mean plausibility over all cases: **%.3f**" % mean([c["plausibility"] for c in cases]))
    inv_b = [b for b in bodies if bodies[b].get("invalid")]
    inv_cases = [c for c in cases if bodies[c["body"]].get("invalid")]
    hits_all = sum(sum(v["frames"] > 0 and v["broken"] for v in [c["broken"][k] for k in BROKEN_ORDER]) for c in cases)
    hits_inv = sum(sum(v["frames"] > 0 and v["broken"] for v in [c["broken"][k] for k in BROKEN_ORDER]) for c in inv_cases)
    w("- bodies invalid on purpose (cannot stand or the creator would not allow them): **%d of %d**, %d cases; they cause **%d of %d broken-check hits (%.0f %%)**; the tables below keep them in (whether they count is the owner's decision), the last column of the check table counts them apart\n" % (
        len(inv_b), len(bodies), len(inv_cases), hits_inv, hits_all, 100.0 * hits_inv / max(1, hits_all)))
    if legacy:
        lb = sum(1 for c in legacy if c["n_broken"] > 0)
        w("- legacy `climb` course (ramps of 10-50 degrees; the 40 and 50 degree ramps are not climbable by any body): %d cases, %d with a broken check, mean plausibility %.3f. Kept out of every number above and below; the new `climb_up`, `climb_down` and `climb_side` courses stage the steepest grade each body can take.\n" % (
            len(legacy), lb, mean([c["plausibility"] for c in legacy]) or 0.0))
    w("### Broken checks (cases broken, by check and course)\n")
    cs_used = [c for c in COURSE_ORDER if any(x["course"] == c for x in cases)]
    w("| check | total | of which invalid bodies | " + " | ".join(cs_used) + " |")
    w("|---|---|---|" + "---|" * len(cs_used))
    for chk in BROKEN_ORDER:
        row = []
        tot = 0
        for co in cs_used:
            k = sum(1 for x in cases if x["course"] == co and x["broken"][chk]["broken"])
            tot += k
            row.append(str(k) if k else ".")
        inv = sum(1 for x in cases if x["broken"][chk]["broken"] and bodies[x["body"]].get("invalid"))
        w("| %s | %d | %d | %s |" % (chk, tot, inv, " | ".join(row)))
    row = []
    for co in cs_used:
        row.append(str(sum(1 for x in cases if x["course"] == co)))
    w("| (cases) | %d | %d | %s |" % (len(cases), len(inv_cases), " | ".join(row)))
    w("\n### Mean plausibility by course and by body set\n")
    sets = sorted(set(body_set(c["body"]) for c in cases))
    w("| course | all | " + " | ".join(sets) + " | scored cases |")
    w("|---|---|" + "---|" * (len(sets) + 1))
    for co in cs_used:
        cc = [x for x in cases if x["course"] == co]
        cells = ["%.3f" % mean([x["plausibility"] for x in cc if body_set(x["body"]) == s]) if mean([x["plausibility"] for x in cc if body_set(x["body"]) == s]) is not None else "-" for s in sets]
        m = mean([x["plausibility"] for x in cc])
        w("| %s | %s | %s | %d |" % (co, "%.3f" % m if m is not None else "-", " | ".join(cells), sum(1 for x in cc if x["plausibility"] is not None)))
    w("\n### Plausible checks (mean score where the check applied)\n")
    names = {}
    for c in cases:
        for k, v in c["plausible"].items():
            if k.startswith("_") or v["score"] is None:
                continue
            names.setdefault(k, []).append(v["score"])
    w("| check | cases scored | mean score | share at 1.0 | share under 0.5 |")
    w("|---|---|---|---|---|")
    for k, v in sorted(names.items()):
        w("| %s | %d | %.3f | %.0f %% | %.0f %% |" % (k, len(v), sum(v) / len(v), 100.0 * sum(1 for x in v if x >= 0.999) / len(v), 100.0 * sum(1 for x in v if x < 0.5) / len(v)))
    w("\n### Set-level checks (need several bodies)\n")
    for name, text, score in set_level(cases):
        w("- **%s**: %s%s" % (name, text, "" if score is None else " (score %.2f)" % score))
    # worst
    ranked = sorted(cases, key=lambda c: (-badness(c), c["body"], c["course"]))
    worst, per_course = [], {}
    for c in ranked:          # the ten worst, at most 3 per course so the sheets show different situations (the legacy climb course alone would fill the list)
        if per_course.get(c["course"], 0) < 3:
            worst.append(c)
            per_course[c["course"]] = per_course.get(c["course"], 0) + 1
        if len(worst) == 10:
            break
    w("\n## The 10 worst cases (at most 3 per course)\n")
    w("Ranked by severity (each broken check counts up to 1, full weight when it shows in 5 %% of the frames) + (1 - plausibility). Contact sheets are made by `make godot-motion-eval-full` (software GL) into `%s/`.\n" % sheets)
    w("| # | body | course | broken | plausibility | sheet | replay |")
    w("|---|---|---|---|---|---|---|")
    rd = os.path.join(d, "reports")
    os.makedirs(rd, exist_ok=True)
    wj = []
    for i, c in enumerate(worst, 1):
        br = ", ".join("%s (%d)" % (k, c["broken"][k]["frames"]) for k in BROKEN_ORDER if c["broken"][k]["broken"]) or "-"
        name = "%02d_%s_%s.jpg" % (i, c["body"].replace(":", "-"), c["course"])
        # the sheet is centred on where the check that shows in most frames starts (but not in the first 15 frames, the start-up: then it spreads over the window)
        top = sorted([k for k in BROKEN_ORDER if c["broken"][k]["broken"] and c["broken"][k]["first"] >= 0], key=lambda k: -c["broken"][k]["frames"])
        centre = c["broken"][top[0]]["first"] if top else -1
        if 0 <= centre < 15:
            centre = -1
        wj.append({"rank": i, "body": c["body"], "course": c["course"], "sheet": name, "centre": centre, "frames": c["frames"]})
        w("| %d | %s | %s | %s | %s | %s/%s | `%s` |" % (i, c["body"], c["course"], br, "-" if c["plausibility"] is None else "%.2f" % c["plausibility"], sheets, name, replay(c["body"], c["course"])))
        open(os.path.join(rd, name.replace(".jpg", ".md")), "w").write(case_report(c, bodies[c["body"]]))
    json.dump(wj, open(os.path.join(d, "worst.json"), "w"), indent=1)
    w("\n### Worst case of each course (no sheet; replay with the command shown, or `tools/loco/motion_eval.py report <label> <body> <course>`)\n")
    for co in cs_used:
        cc = sorted([x for x in cases if x["course"] == co], key=lambda c: (-badness(c), c["body"]))
        if cc:
            w("- %s: %s (severity %.1f, broken %d, plausibility %s)  `%s`" % (co, cc[0]["body"], badness(cc[0]), cc[0]["n_broken"], "-" if cc[0]["plausibility"] is None else "%.2f" % cc[0]["plausibility"], replay(cc[0]["body"], co)))
    # body x course table
    w("\n## Body x course (broken checks / plausibility)\n")
    w("Cell: `n/p` = number of broken checks / plausibility 0-1 (`-` = no scored check applied, blank = not run).\n")
    w("| body | what | " + " | ".join(cs_used) + " | broken | plaus |")   # (the `what` column ends with `; INVALID` for a body invalid on purpose)
    w("|---|---|" + "---|" * (len(cs_used) + 2))
    by = {}
    for c in cases:
        by.setdefault(c["body"], {})[c["course"]] = c
    for b in bodies:
        cs = by.get(b, {})
        cells = []
        for co in cs_used:
            c = cs.get(co)
            if c is None:
                cells.append("")
            else:
                p = c["plausibility"]
                cells.append("%d/%s" % (c["n_broken"], "-" if p is None else ("%.2f" % p).lstrip("0") if p < 1 else "1"))
        w("| %s | %s | %s | %d | %s |" % (b, bodies[b].get("desc", "") + ("; INVALID" if bodies[b].get("invalid") else ""), " | ".join(cells), sum(c["n_broken"] for c in cs.values()),
                                       "-" if mean([c["plausibility"] for c in cs.values()]) is None else "%.2f" % mean([c["plausibility"] for c in cs.values()])))
    w("\n## Not covered (and why)\n")
    for name, why in NOT_COVERED:
        w("- **%s**: %s." % (name, why))
    open(os.path.join(d, "summary.md"), "w").write("\n".join(lines) + "\n")
    print("\n".join(lines[:40]))


if __name__ == "__main__":
    main()
