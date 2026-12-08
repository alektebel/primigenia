#!/usr/bin/env python3
"""Validate docs/evidence/loco/labels/seed.jsonl (or a path given as argv[1]) and print counts.
Checks keys, enums, quote length (<= 200), no '@' and no '/home/' anywhere, unique ids. Exit 1 on any error. Stdlib only."""
import collections
import json
import sys

KEYS = ["id", "date", "source", "verdict", "where", "action", "creature", "quote", "build", "replay", "replay_confidence", "still_true", "note"]
ENUM = {
    "verdict": {"good", "off", "mixed"},
    "action": {"walk", "run", "turn", "slope", "climb", "jump", "dig", "bite", "dodge", "idle", "hatch", "other"},
    "replay_confidence": {"exact", "close", "none"},
    "still_true": {"yes", "no", "unknown"},
}
WHERE = {"feet", "legs", "body", "head", "turn", "start_stop", "timing", "contact", "pose", "other"}
SOURCES = {"note", "answer", "design", "transcript", "evidence"}


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else "docs/evidence/loco/labels/seed.jsonl"
    errs, ids = [], set()
    cnt = {k: collections.Counter() for k in ("verdict", "where", "action", "source", "still_true", "replay_confidence")}
    n = 0
    for ln, line in enumerate(open(path, encoding="utf-8"), 1):
        if not line.strip():
            continue
        n += 1
        def bad(m): errs.append(f"line {ln}: {m}")
        try:
            d = json.loads(line)
        except ValueError as e:
            bad(f"not JSON ({e})"); continue
        if list(d.keys()) != KEYS:
            bad(f"keys differ: {sorted(set(KEYS) ^ set(d.keys()))}"); continue
        if d["id"] in ids: bad(f"duplicate id {d['id']}")
        ids.add(d["id"])
        for k, allowed in ENUM.items():
            if d[k] not in allowed: bad(f"{k}={d[k]!r} not in enum")
        if not (isinstance(d["where"], list) and d["where"] and set(d["where"]) <= WHERE):
            bad(f"where={d['where']!r}")
        s = d["source"]
        if not (isinstance(s, dict) and set(s) == {"kind", "ref"} and s["kind"] in SOURCES and s["ref"]):
            bad(f"source={s!r}")
        if not (isinstance(d["quote"], str) and 0 < len(d["quote"]) <= 200): bad("quote empty or over 200 chars")
        if not (isinstance(d["date"], str) and len(d["date"]) == 10): bad("date")
        for k in ("creature", "build", "replay"):
            if d[k] is not None and not isinstance(d[k], str): bad(f"{k} must be string or null")
        if (d["replay"] is None) != (d["replay_confidence"] == "none"): bad("replay and replay_confidence disagree")
        if d["replay"] is not None and not str(d["replay"]).count(":") == 1: bad("replay must be <body>:<course>")
        if "@" in line: bad("contains '@'")
        if "/home/" in line: bad("contains '/home/'")
        cnt["verdict"][d["verdict"]] += 1
        for w in d["where"]: cnt["where"][w] += 1
        cnt["action"][d["action"]] += 1
        cnt["source"][s.get("kind") if isinstance(s, dict) else "?"] += 1
        cnt["still_true"][d["still_true"]] += 1
        cnt["replay_confidence"][d["replay_confidence"]] += 1
    print(f"{path}: {n} labels")
    for k, c in cnt.items():
        print(f"  {k}: " + ", ".join(f"{a} {b}" for a, b in c.most_common()))
    for e in errs: print("ERROR", e)
    print("OK" if not errs else f"FAILED: {len(errs)} errors")
    sys.exit(1 if errs else 0)


if __name__ == "__main__":
    main()
