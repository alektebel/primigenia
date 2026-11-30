#!/usr/bin/env python3
"""MT7: the intended vs felt table, from docs/evidence/fight-matrix/labels.json and data/fight-matrix/scenarios.json (plan 12.7).

  python3 tools/fightmatrix/felt_table.py [labels.json]

Rows are the intended tiers (A194), columns what the owner felt (1 easy, 2 fair, 3 hard, 4 hopeless). Below it: the scenarios whose felt word is not the
intended one, the scenarios rated looks 1 (an animation note, not a balance task) or feels 1, the A/B picks, and the promotion candidates (looks 2+, feels 2+,
felt = intended). Standard library only."""
import json
import os
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
FELT = ["easy", "fair", "hard", "hopeless"]
TIER_FELT = {"easy": "easy", "fair": "fair", "hard": "hard", "must_flee": "hopeless"}
TIER_NAME = {"easy": "Easy", "fair": "Fair", "hard": "Hard / techy", "must_flee": "Must flee"}


def table(rows, tiers):
    counts = {t: [0, 0, 0, 0] for t in TIER_NAME}
    same = total = 0
    for r in rows:
        t = tiers.get(r.get("id", ""))
        felt = int(r.get("felt", 0) or 0)
        if t not in counts or not 1 <= felt <= 4:
            continue
        counts[t][felt - 1] += 1
        total += 1
        same += TIER_FELT[t] == FELT[felt - 1]
    out = ["intended \\ felt   easy  fair  hard  hopeless"]
    for t in TIER_NAME:
        c = counts[t]
        out.append("%-17s %4d  %4d  %4d  %8d" % (TIER_NAME[t], c[0], c[1], c[2], c[3]))
    out.append("felt = intended: %d of %d" % (same, total))
    return "\n".join(out)


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "docs", "evidence", "fight-matrix", "labels.json")
    rows = json.load(open(path)).get("rows", []) if os.path.exists(path) else []
    sc = json.load(open(os.path.join(ROOT, "data", "fight-matrix", "scenarios.json")))
    tiers = {s["id"]: s["tier"] for s in sc["fight"]}
    print(table(rows, tiers))
    off = [r for r in rows if r.get("felt") and tiers.get(r["id"]) and TIER_FELT[tiers[r["id"]]] != FELT[int(r["felt"]) - 1]]
    if off:
        print("\nfelt is not the intended tier (a tuning task names the numbers; the pre-pass shows which):")
        for r in off:
            print("  %s  intended %s, felt %s, seed %s, %s  %s" % (r["id"], TIER_NAME[tiers[r["id"]]], FELT[int(r["felt"]) - 1], r.get("seed"), r.get("mode"), r.get("note", "")))
    low = [r for r in rows if r.get("looks") == 1 or r.get("feels") == 1]
    if low:
        print("\nlooks 1 (an animation note) or feels 1:")
        for r in low:
            print("  %s  looks %s feels %s  %s" % (r["id"], r.get("looks"), r.get("feels"), r.get("note", "")))
    ab = [r for r in rows if r.get("ab")]
    if ab:
        print("\nA/B picks:")
        for r in ab:
            print("  %s  %s  (%s)" % (r["id"], r["ab"], r.get("tuning", "")))
    good = [r for r in rows if r.get("felt") and r.get("looks", 0) >= 2 and r.get("feels", 0) >= 2 and tiers.get(r["id"]) and TIER_FELT[tiers[r["id"]]] == FELT[int(r["felt"]) - 1]]
    print("\nworth keeping (looks 2+, feels 2+, felt = intended): %d" % len({r["id"] for r in good}))


if __name__ == "__main__":
    main()
