#!/usr/bin/env python3
"""Summarise build/soak/runs.jsonl (see run_soak.py)."""
import json, os, re, statistics as st, sys
W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
R = [json.loads(l) for l in open(W + "/build/soak/runs.jsonl")]
GRP = {"wait at start": ["egg_wait"], "egg chase": ["egg_coming", "egg_scout", "egg_dropped", "egg_mound", "egg_gone"], "mound": ["mound_go", "mound_bite"],
       "approach": ["herd_walk", "herd_stay", "herd_scared", "friend_raid"], "reed": ["herd_reed", "herd_regrow", "herd_give"], "song": ["herd_listen", "herd_answer"],
       "settle": ["friend_slot", "friend_join"], "grow": ["grow_go", "grow_edit", "grow_dna"], "giant": ["pass_go"], "herd empty": ["herd_dawn", "herd_empty"]}

def pct(v, p):
    v = sorted(v)
    k = (len(v) - 1) * p
    a = int(k)
    return v[a] + (v[min(a + 1, len(v) - 1)] - v[a]) * (k - a)

def row(name, v):
    print(f"| {name} | {min(v):.1f} | {pct(v, .5):.1f} | {pct(v, .9):.1f} | {max(v):.1f} |")

for g in ("goals", "saveload", "saveload2", "goals10", "firststeps", "savetie", "idle", "goals25", "meet25", "firststeps15", "idle3"):
    rs = [r for r in R if r["group"] == g]
    if not rs:
        continue
    bad = [r for r in rs if r["exit"] != 0]
    print(f"\n== {g}: {len(rs)} runs, exit!=0: {len(bad)}  rss MB max {max(r['rss_mb'] for r in rs)} median {st.median(r['rss_mb'] for r in rs):.0f}  wall s median {st.median(r['wall'] for r in rs):.0f} max {max(r['wall'] for r in rs):.0f}")
    for r in bad:
        print("  BAD", r["name"], r["exit"], r["cmd"].split(" -- ")[1], r["log"])
        for l in r.get("tail", []):
            if re.search(r"FAIL|SCRIPT|crash|handle_crash|signal|goals seed|e2e:", l):
                print("      ", l[:300])
    issues = {}
    for r in rs:
        for k, n in r["issues"].items():
            a = issues.setdefault(k, [0, 0, r["name"]])
            a[0] += n
            a[1] += 1
    for k, a in sorted(issues.items(), key=lambda x: -x[1][1]):
        print(f"  issue x{a[0]} in {a[1]} runs (e.g. {a[2]}): {k[:260]}")
    if g in ("goals", "saveload", "saveload2", "goals25", "meet25"):
        ok = [r for r in rs if r["soak"] and r["soak"].get("end_card")]
        print("  reached end card:", len(ok), "of", len(rs))
        S = [r["soak"] for r in rs if r["soak"]]
        print("  runs with a death:", sum(1 for s in S if s.get("deaths")), "total deaths", sum(len(s.get("deaths", [])) for s in S))
        print("  runs with eggs_min < eggs_start:", sum(1 for s in S if s["eggs_min"] < s["eggs_start"]), "eggs_end values", sorted({s["eggs_end"] for s in S}),
              "lineage lost", sum(1 for s in S if s["lost"]), "mound broken", sum(1 for s in S if s.get("mound") == "broken"),
              "friends_max", {k: sum(1 for s in S if s["friends_max"] == k) for k in sorted({s["friends_max"] for s in S})})
        for o in ("friend_first", "nest_first", None):
            T = [r["soak"] for r in ok if o is None or r["soak"]["order"] == o]
            if not T:
                continue
            steps = {k: [] for k in GRP}
            tasks = {}
            total = []
            for s in T:
                tl = s["timeline"]
                end = s["tasks"].get("giant", s["tasks"].get("evolve", s["card_tick"]))
                acc = {}
                for (a, _, k), nxt in zip(tl, tl[1:] + [[end, "", ""]]):
                    acc[k] = acc.get(k, 0) + max(0, min(nxt[0], end) - a)
                for gk, ks in GRP.items():
                    steps[gk].append(sum(acc.get(k, 0) for k in ks) / 10)
                for k, v in s["tasks"].items():
                    tasks.setdefault(k, []).append(v / 10)
                total.append(end / 10)
            print(f"\n  timing, {o or 'both orders'} (n={len(T)}), game seconds | min | median | p90 | max |")
            for k in GRP:
                row(k, steps[k])
            row("TOTAL (to last task)", total)
            for k, v in tasks.items():
                row("done at: " + k, v)
            worst = sorted(T, key=lambda s: -s["tasks"].get("giant", s["tasks"].get("evolve", s["card_tick"])))[:3]
            print("  slowest:", [(s["seed"], s["order"], s["tasks"].get("giant", s["tasks"].get("evolve", 0)) / 10) for s in worst])
    if g in ("saveload", "saveload2"):
        base = {(r["soak"]["seed"], r["soak"]["order"]): r["soak"] for r in R if r["group"] == "goals" and r["soak"]}
        for r in rs:
            s = r["soak"]
            if not s:
                print(" ", r["name"], "no SOAK line")
                continue
            b = base.get((s["seed"], s["order"]), {})
            print(f"  {r['name']}: saves={len(s['saves'])} err={[x['at'] for x in s['saves'] if x['err']]} immediate-diffs={[(x['at'], x['diff']) for x in s['saves'] if x['diff']]} end_card={s.get('end_card')}"
                  f" evolve {b.get('tasks', {}).get('evolve')} -> {s.get('tasks', {}).get('evolve')} card_tick {b.get('card_tick')} -> {s.get('card_tick')} hash_equal={b.get('hash') == s.get('hash')}")
    if g == "savetie":
        for r in rs:
            for l in r["keep"]:
                if "FAIL" in l or "continued" in l or "written" in l:
                    print("  ", r["name"], l)
    if g in ("idle", "idle3"):
        for r in rs:
            print("  ", r["name"], json.dumps({k: v for k, v in (r["soak"] or {}).items() if k not in ("positions", "nest_log")}))
