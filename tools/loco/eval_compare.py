#!/usr/bin/env python3
"""Compare two movement eval runs: tools/loco/eval_compare.py <labelA> <labelB> [--eps 0.05] [--top 15]
Prints markdown: totals per broken check (A, B), the cases that got newly broken, the cases that got fixed, and the plausibility
change per course and per case (B against A; only cases present in both runs). A label is a directory under docs/evidence/loco/movement-eval or a path.
Python 3 standard library only."""
import argparse
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
EVAL = os.path.join(HERE, "..", "..", "docs", "evidence", "loco", "movement-eval")
CHECKS = ["foot_under", "foot_float", "foot_slide", "knee_flip", "overstretch", "legs_cross", "leg_in_body", "body_in_terrain",
          "accel_spike", "stalled", "far_from_core", "nan", "hover", "dig_still", "dig_no_reach", "face_foe", "fight_slide", "windup_plant"]


def load(label):
    d = label if os.path.isdir(label) else os.path.join(EVAL, label)
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from eval_sets import open_cases
    with open_cases(d) as f:
        data = json.load(f)
    return {(c["body"], c["course"]): c for c in data["cases"] if "broken" in c}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("a")
    ap.add_argument("b")
    ap.add_argument("--eps", type=float, default=0.05)
    ap.add_argument("--top", type=int, default=15)
    o = ap.parse_args()
    A, B = load(o.a), load(o.b)
    both = sorted(set(A) & set(B))
    print("# Movement eval: %s -> %s\n" % (o.a, o.b))
    print("cases in both: %d (only in %s: %d, only in %s: %d)\n" % (len(both), o.a, len(set(A) - set(B)), o.b, len(set(B) - set(A))))
    nb_a = sum(1 for k in both if A[k]["n_broken"] > 0)
    nb_b = sum(1 for k in both if B[k]["n_broken"] > 0)
    print("cases with a broken check: %d -> %d; broken checks in total: %d -> %d\n" % (nb_a, nb_b, sum(A[k]["n_broken"] for k in both), sum(B[k]["n_broken"] for k in both)))
    print("| check | %s | %s | delta |\n|---|---|---|---|" % (o.a, o.b))
    for chk in CHECKS:
        x = sum(1 for k in both if A[k]["broken"][chk]["broken"])
        y = sum(1 for k in both if B[k]["broken"][chk]["broken"])
        print("| %s | %d | %d | %+d |" % (chk, x, y, y - x))
    newly, fixed = [], []
    for k in both:
        for chk in CHECKS:
            a, b = A[k]["broken"][chk]["broken"], B[k]["broken"][chk]["broken"]
            if b and not a:
                newly.append((k, chk, B[k]["broken"][chk]["frames"]))
            if a and not b:
                fixed.append((k, chk, A[k]["broken"][chk]["frames"]))
    print("\n## Newly broken (%d)\n" % len(newly))
    for k, chk, f in newly[:200]:
        print("- %s @ %s: %s (%d frames)" % (k[0], k[1], chk, f))
    print("\n## Fixed (%d)\n" % len(fixed))
    for k, chk, f in fixed[:200]:
        print("- %s @ %s: %s (was %d frames)" % (k[0], k[1], chk, f))
    print("\n## Plausibility by course (mean over cases scored in both)\n")
    print("| course | %s | %s | delta | better | worse |\n|---|---|---|---|---|---|" % (o.a, o.b))
    courses = sorted(set(k[1] for k in both))
    deltas = []
    for co in courses:
        ks = [k for k in both if k[1] == co and A[k]["plausibility"] is not None and B[k]["plausibility"] is not None]
        if not ks:
            continue
        ma = sum(A[k]["plausibility"] for k in ks) / len(ks)
        mb = sum(B[k]["plausibility"] for k in ks) / len(ks)
        better = sum(1 for k in ks if B[k]["plausibility"] - A[k]["plausibility"] > o.eps)
        worse = sum(1 for k in ks if A[k]["plausibility"] - B[k]["plausibility"] > o.eps)
        print("| %s | %.3f | %.3f | %+.3f | %d | %d |" % (co, ma, mb, mb - ma, better, worse))
        for k in ks:
            deltas.append((B[k]["plausibility"] - A[k]["plausibility"], k))
    deltas.sort()
    print("\n## Biggest plausibility drops\n")
    for d, k in deltas[:o.top]:
        if d < -o.eps:
            print("- %s @ %s: %+.2f" % (k[0], k[1], d))
    print("\n## Biggest plausibility gains\n")
    for d, k in deltas[::-1][:o.top]:
        if d > o.eps:
            print("- %s @ %s: %+.2f" % (k[0], k[1], d))


if __name__ == "__main__":
    main()
