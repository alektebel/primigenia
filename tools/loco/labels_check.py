#!/usr/bin/env python3
"""Validate docs/evidence/loco/labels/seed.jsonl (or a path given as argv[1]) and print counts.
Checks keys, enums, quote length (<= 200), no '@' and no '/home/' anywhere, unique ids. Exit 1 on any error. Stdlib only."""
import collections
import json
import os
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


OWNER_KEYS = ["schema", "id", "time", "build", "body", "course", "deck", "verdict", "where", "marks", "text", "speed_seen", "loops_seen",
              "seconds_watched", "repeat_of", "pair"]
OWNER_VERDICT = {"good", "off", "skip", "pair"}
OWNER_WHERE = {"legs", "feet", "start_stop", "turn", "speed", "body", "timing"}
OWNER_DECKS = {"fight", "all", "pairs"}


def check_owner(path):
    """The schema of the labelling tool (movement_labels.jsonl, docs/briefs/movement-label-tool.md): primigenia.movement_label/1."""
    errs, ids = [], {}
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
        extra = set(d) - set(OWNER_KEYS) - {"replaces"}
        if extra or set(OWNER_KEYS) - set(d):
            bad(f"keys differ: {sorted(extra | (set(OWNER_KEYS) - set(d)))}"); continue
        if d["schema"] != "primigenia.movement_label/1": bad(f"schema {d['schema']!r}")
        if d["id"] in ids: bad(f"duplicate id {d['id']}")
        ids[d["id"]] = d
        if d["verdict"] not in OWNER_VERDICT: bad(f"verdict {d['verdict']!r}")
        if d["deck"] not in OWNER_DECKS: bad(f"deck {d['deck']!r}")
        if not (isinstance(d["where"], list) and set(d["where"]) <= OWNER_WHERE): bad(f"where {d['where']!r}")
        if d["verdict"] != "off" and d["where"]: bad("where on a verdict that is not off")
        if not (isinstance(d["marks"], list) and all(isinstance(m, int) for m in d["marks"])): bad("marks")
        if (d["verdict"] == "pair") != (d["deck"] == "pairs" and d["pair"] is not None and d["pair"].get("choice") in ("this", "other")):
            if d["deck"] == "pairs" and d["verdict"] == "skip" and isinstance(d["pair"], dict): pass
            else: bad("pair line and verdict disagree")
        for k in ("replaces", "repeat_of"):
            if d.get(k) is not None and d[k] not in ids: bad(f"{k} {d[k]!r} names no earlier line")
        if "@" in line or "/home/" in line: bad("contains '@' or '/home/'")
    print(f"{path}: {n} owner labels")
    for e in errs: print("ERROR", e)
    print("OK" if not errs else f"FAILED: {len(errs)} errors")
    sys.exit(1 if errs else 0)


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else "docs/evidence/loco/labels/seed.jsonl"
    first = open(path, encoding="utf-8").readline() if os.path.exists(path) else ""
    if os.path.basename(path).startswith(("owner", "movement_labels")) or '"schema"' in first:
        check_owner(path)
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
