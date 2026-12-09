#!/usr/bin/env python3
"""movement-eval triage: tools/loco/eval_triage.py <label>   (writes <dir>/triage.md; pure function of cases.json + bodies.json)
Groups the broken-check hits into likely root causes: which body traits predict each check, which checks fire on the same frames, the
smallest body that shows it, three replay commands, and a ranked list of root-cause HYPOTHESES (labelled as such) with the number of
cases each would clear if fixed. Nothing here is a verdict: the hypotheses are what the numbers point at, to be checked by a fix."""
import json
import math
import os
import sys
from collections import Counter, defaultdict

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from eval_summary import load, BROKEN_ORDER  # noqa: E402
from eval_sets import GROUPS, group_of  # noqa: E402

GAIT = {"walk": "walk", "flat_walk": "walk", "turn90_walk": "walk", "turn180_walk": "walk", "zigzag_walk": "walk",
        "gallop": "run", "flat_trot": "run", "turn90_run": "run", "turn180_run": "run", "zigzag_run": "run", "rough": "run", "jump": "run",
        "stopgo": "run", "flat_run": "sprint", "turn90_sprint": "sprint", "turn180_sprint": "sprint", "zigzag_sprint": "sprint"}


def replay(body, course):
    return "godot --path godot -- --zoo-case=%s:%s" % (body.replace(":", "-", 1), course)


def traits(body_id, b):
    """Numeric and categorical traits of one body, from its genome (bodies.json)."""
    g = b["genome"]
    nodes = g.get("nodes", [])
    zs = [n["z"] for n in nodes]
    ys = [n["y"] for n in nodes]
    rs = [n["r"] for n in nodes]
    legs = [p for p in g.get("parts", []) if p["type"] in ("pata", "zanca", "pezuna")]
    nlegs = 2 * len(legs)
    ll = [math.sqrt(sum(v * v for v in p["f"])) for p in legs]
    body_len = (max(zs) - min(zs)) if zs else 0.0
    body_h = (max(ys) + max(rs) - min(ys) + min(rs)) if ys else 0.0
    mass = sum(r ** 3 for r in rs)
    meta = b.get("meta", {})
    t = {
        "legs": nlegs,
        "leg_len_over_body_h": (sum(ll) / len(ll) / max(body_h, 1e-3)) if ll else None,
        "leg_len_m": (sum(ll) / len(ll)) if ll else None,
        "leg_t_mean": (sum(p["t"] for p in legs) / len(legs)) if legs else None,
        "body_len_m": body_len,
        "mass_proxy": mass,
        "neck": bool(meta["neck"]) if "neck" in meta else None,
        "tail": bool(meta["tail"]) if "tail" in meta else None,
        "lopsided": bool(meta["lopsided"]) if "lopsided" in meta else None,
        "heavy_head": bool(meta["heavy_head"]) if "heavy_head" in meta else None,
        "invalid": bool(b.get("invalid")),
        "invalid_why": ",".join(b.get("invalid", [])) or "-",
    }
    return t


def tercile_edges(vals):
    v = sorted(x for x in vals if x is not None)
    if len(v) < 6:
        return None
    return v[len(v) // 3], v[2 * len(v) // 3]


def bin_of(x, edges):
    if x is None or edges is None:
        return None
    return "low" if x < edges[0] else ("mid" if x < edges[1] else "high")


NUM = ["leg_len_over_body_h", "leg_len_m", "leg_t_mean", "body_len_m", "mass_proxy"]
CAT = ["legs", "neck", "tail", "lopsided", "heavy_head", "invalid"]


def main():
    d, data = load(sys.argv[1])
    cases = data["cases"]
    bodies = data["bodies"]
    tr = {k: traits(k, v) for k, v in bodies.items()}
    edges = {k: tercile_edges([t[k] for t in tr.values()]) for k in NUM}
    run = json.load(open(os.path.join(d, "run.json"))) if os.path.exists(os.path.join(d, "run.json")) else {}
    cases = [c for c in cases if "broken" in c and c["body"] in tr]
    legacy = {"climb"}                                         # the legacy ramps no body can climb: reported apart, not in triage
    cases = [c for c in cases if c["course"] not in legacy]
    out = []
    P = out.append
    P("# movement-eval triage: %s\n" % os.path.basename(d.rstrip("/")))
    P("Pure function of `cases.json` and `bodies.json` (`python3 tools/loco/eval_triage.py %s`). %d cases (%d bodies); the legacy `climb` course (ramps of 40 and 50 degrees that no body climbs) is left out, see summary.md." % (os.path.basename(d.rstrip("/")), len(cases), len(tr)))
    P("Rates are cases with the check broken over cases in the group. Traits come from the genome (`bodies.json`); `neck/tail/lopsided/heavy_head` exist only for generated bodies (bank/fresh). `mass_proxy` is the sum of node radii cubed (the real mass lives in C and is not exposed to the eval).\n")
    flagged = [c for c in cases if c["n_broken"] > 0]
    P("Cases with at least one broken check: **%d of %d (%.0f %%)**.\n" % (len(flagged), len(cases), 100.0 * len(flagged) / max(1, len(cases))))
    P("### Split by body set (the owner's three ways; (a) is what the player meets)\n")
    P("| set | cases | cases with a broken check | top checks (cases) |")
    P("|---|---|---|---|")
    for gk, gname in GROUPS:
        gc = [c for c in cases if group_of(c["body"]) == gk]
        if gc:
            cnt = Counter(k for c in gc for k, v in c["broken"].items() if v["broken"])
            P("| (%s) %s | %d | %d (%.0f %%) | %s |" % (gk, gname, len(gc), sum(1 for c in gc if c["n_broken"] > 0), 100.0 * sum(1 for c in gc if c["n_broken"] > 0) / len(gc),
                                                     ", ".join("%s %d" % (k, n) for k, n in cnt.most_common(6))))
    P("")
    # per check
    sets = {}                                                # check -> set of (body, course)
    for c in cases:
        for k, v in c["broken"].items():
            if v["broken"]:
                sets.setdefault(k, set()).add((c["body"], c["course"]))
    order = [k for k in sorted(sets, key=lambda k: -len(sets[k]))]
    for chk in order:
        S = sets[chk]
        P("## %s: %d cases (%.0f %%)\n" % (chk, len(S), 100.0 * len(S) / len(cases)))
        # traits: rate by group
        rows = []
        for t in CAT + NUM:
            grp = defaultdict(lambda: [0, 0])
            for c in cases:
                tv = tr[c["body"]][t]
                if t in NUM:
                    tv = bin_of(tv, edges[t])
                if tv is None:
                    continue
                g = grp[str(tv)]
                g[1] += 1
                if (c["body"], c["course"]) in S:
                    g[0] += 1
            for course_trait in ():
                pass
            cand = {k: v for k, v in grp.items() if v[1] >= 25}
            if len(cand) >= 2:
                rates = {k: v[0] / v[1] for k, v in cand.items()}
                hi = max(rates, key=rates.get)
                lo = min(rates, key=rates.get)
                rows.append((rates[hi] - rates[lo], t, grp, hi, lo))
        # course and gait as traits
        grp = defaultdict(lambda: [0, 0])
        for c in cases:
            g = grp[GAIT.get(c["course"], "other")]
            g[1] += 1
            if (c["body"], c["course"]) in S:
                g[0] += 1
        rates = {k: v[0] / v[1] for k, v in grp.items() if v[1] >= 25}
        if len(rates) >= 2:
            rows.append((max(rates.values()) - min(rates.values()), "gait", grp, max(rates, key=rates.get), min(rates, key=rates.get)))
        rows.sort(key=lambda r: -r[0])
        P("Traits that predict it (spread of the rate between the highest and lowest group, groups of 25 or more cases):\n")
        P("| trait | spread | groups: cases with it / cases (rate) |")
        P("|---|---|---|")
        for sp, t, grp, hi, lo in rows[:6]:
            cells = ", ".join("%s: %d/%d (%.0f %%)" % (k, v[0], v[1], 100.0 * v[0] / v[1]) for k, v in sorted(grp.items()) if v[1] >= 25)
            P("| %s | %.0f points | %s |" % (t, 100.0 * sp, cells))
        # by course
        bc = Counter(c for _, c in S)
        P("\nBy course: " + ", ".join("%s %d" % (k, v) for k, v in bc.most_common(8)) + ".\n")
        # fires together
        co = Counter()
        for c in cases:
            v = c["broken"].get(chk)
            if not v or not v["broken"]:
                continue
            for k2, v2 in c["broken"].items():
                if k2 == chk or not v2["broken"]:
                    continue
                if any(not (a[1] < b[0] or b[1] < a[0]) for a in v["ranges"] for b in v2["ranges"]):
                    co[k2] += 1
        P("Fires on the same frames as: " + (", ".join("%s (%d of %d cases, %.0f %%)" % (k, n, len(S), 100.0 * n / len(S)) for k, n in co.most_common(4)) or "nothing in particular") + ".\n")
        # smallest body
        hit_bodies = {}
        for c in cases:
            v = c["broken"].get(chk)
            if v and v["broken"]:
                hit_bodies.setdefault(c["body"], []).append(c)
        def simple(b):
            t = tr[b]
            return (t["legs"], t["body_len_m"], t["mass_proxy"])
        sb = min(hit_bodies, key=simple)
        sc = sorted(hit_bodies[sb], key=lambda c: -c["broken"][chk]["frames"])[0]
        P("Smallest body that shows it: `%s` (%s; %d legs, body %.2f m long) on `%s`, %d frames, worst %s (leg %s)." % (
            sb, bodies[sb]["desc"], tr[sb]["legs"], tr[sb]["body_len_m"], sc["course"], sc["broken"][chk]["frames"], sc["broken"][chk]["worst"], sc["broken"][chk]["leg"]))
        P("\nReplay:\n")
        seen = set()
        n = 0
        ranked = sorted((c for c in cases if c["broken"].get(chk, {}).get("broken")), key=lambda c: -c["broken"][chk]["frames"])
        for c in ranked:
            if c["body"] in seen:
                continue
            seen.add(c["body"])
            P("- `%s`  (%d frames, first frame %d)" % (replay(c["body"], c["course"]), c["broken"][chk]["frames"], c["broken"][chk]["first"]))
            n += 1
            if n == 3:
                break
        P("")
    # hypotheses (rules over cases)
    P("## Root-cause candidates (hypotheses, not verdicts)\n")
    P("Each candidate names the checks it would remove and the cases it matches. `cases fully cleared` = matching cases whose every broken check is one the candidate addresses; `cases improved` = matching cases that would lose at least one broken check. Candidates overlap: the numbers are not additive.\n")
    hyps = hypotheses()
    rows = []
    for name, why, checks, pred in hyps:
        match = [c for c in flagged if pred(c, tr[c["body"]], bodies[c["body"]])]
        imp = [c for c in match if any(c["broken"].get(k, {}).get("broken") for k in checks)]
        full = [c for c in imp if all((k in checks) for k, v in c["broken"].items() if v["broken"])]
        fa = sum(1 for c in full if group_of(c["body"]) == "a")
        ia = sum(1 for c in imp if group_of(c["body"]) == "a")
        rows.append((len(full), len(imp), name, why, checks, fa, ia))
    rows.sort(key=lambda r: (-r[0], -r[1]))
    P("| rank | candidate | cases fully cleared | cases improved | of which set (a): cleared / improved | checks |")
    P("|---|---|---|---|---|---|")
    for i, (full, imp, name, why, checks, fa, ia) in enumerate(rows):
        P("| %d | %s | %d | %d | %d / %d | %s |" % (i + 1, name, full, imp, fa, ia, ", ".join(checks)))
    P("")
    for i, (full, imp, name, why, checks, fa, ia) in enumerate(rows):
        P("%d. **%s** (hypothesis): %s" % (i + 1, name, why))
    open(os.path.join(d, "triage.md"), "w").write("\n".join(out) + "\n")
    print("wrote", os.path.join(d, "triage.md"))


def hypotheses():
    """(name, why, checks addressed, predicate(case, traits, body)). Edited by hand after reading the numbers; the script only counts."""
    return HYPS


def _fam(c, *prefixes):
    return c["course"].startswith(prefixes)


def _has(c, chk, first_under=None):
    v = c["broken"].get(chk, {})
    return bool(v.get("broken")) and (first_under is None or v["first"] < first_under)


HYPS = [
    ("H1 many-legged stance logic (6 and 8 legs)",
     "feet of 6- and 8-legged bodies are reported in stance while off the ground or moving: foot_float and foot_slide are 80-90 % on those bodies against 30-45 % on 4 legs, and they fire together. The suspect is how the controller schedules swing and stance for more than four legs, or how its contact flag is built for them.",
     ["foot_float", "foot_slide", "legs_cross", "leg_in_body", "knee_flip", "overstretch"], lambda c, t, b: t["legs"] >= 6),
    ("H2 turning: yaw change moves feet across the body",
     "legs_cross, foot_slide and far_from_core pile up on the 90 and 180 degree turns, the zigzags and the dodge, at every speed: the root turns faster than the feet are re-placed.",
     ["legs_cross", "foot_slide", "far_from_core", "foot_under"], lambda c, t, b: _fam(c, "turn", "zigzag", "fight_dodge", "fight_retreat")),
    ("H3 slopes: the sole is not aligned with the ground",
     "foot_under (2-4 cm, steady for the whole climb) on climb_up, climb_down, climb_side and the slope courses: the foot pitch or the sole offset does not follow the ground grade.",
     ["foot_under", "body_in_terrain"], lambda c, t, b: _fam(c, "climb_", "slope_", "cross_slope")),
    ("H4 start-up from rest",
     "accel_spike with its first frame in the first second (the body starts or the order changes): the root jumps when the gait starts.",
     ["accel_spike"], lambda c, t, b: _has(c, "accel_spike", 30)),
    ("H5 legless bodies have no ground model",
     "a body with no legs hovers over the ground (the new hover check) and its root spikes: the rig floats it instead of laying it on the ground.",
     ["hover", "accel_spike", "body_in_terrain", "far_from_core"], lambda c, t, b: t["legs"] == 0),
    ("H6 the visible body lags the C position in fast and climbing moves",
     "far_from_core: the rig's smoothing keeps the body more than a quarter of its length from where C says it is, on sprints, climbs and retreats.",
     ["far_from_core"], lambda c, t, b: _has(c, "far_from_core")),
    ("H7 fight stance: not facing the foe, feet moving in the wind-up",
     "face_foe, windup_plant and fight_slide on the fight and befriend courses: the rig's body does not turn to the foe fast enough and does not freeze its feet in the wind-up (the body-first work of A215 is what should change this).",
     ["face_foe", "windup_plant", "fight_slide"], lambda c, t, b: _fam(c, "fight", "befriend")),
    ("H8 leg geometry inside the body",
     "leg_in_body: knees and feet inside the body radius on short, thick bodies and on bodies whose legs attach inside the hull.",
     ["leg_in_body"], lambda c, t, b: _has(c, "leg_in_body")),
    ("H9 knee flip at speed",
     "knee_flip in stance on run and sprint courses on 4-legged bodies: the knee solver flips when the leg reaches full extension.",
     ["knee_flip"], lambda c, t, b: t["legs"] in (2, 4) and GAIT.get(c["course"]) in ("run", "sprint")),
]

if __name__ == "__main__":
    main()
