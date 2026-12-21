#!/usr/bin/env python3
"""Print a probe result file: python3 tools/eval/collide_show.py <result.json> [limit]"""
import json, sys
d = json.load(open(sys.argv[1]))
lim = int(sys.argv[2]) if len(sys.argv) > 2 else 12
for i in d["infos"]:
    print({k: i[k] for k in ("body", "L", "T", "legs", "parts", "comps", "tris") if k in i})
for r in d["results"]:
    print(r["body"], r["motion"], r["n"], "samples", round(r["check_ms"] / max(r["n"], 1), 1), "ms/sample")
    for f in r["findings"][:lim]:
        print("   %-10s %-34s | %-30s %6.2f cm  rel %.3f  over %d run %d %s" % (f["cls"], f["a"], f["b"], f["worst"] * 100, f["rel"], f["over"], f["run"], "FAULT" if f["fault"] else ""))
