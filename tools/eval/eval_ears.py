#!/usr/bin/env python3
"""Ear validator (rules: tools/eval/looks/ears.json, same format as the generic look validator of the mouth-teeth branch; this runner is
the small private one until that one lands). Measures with godot/creature/tools/ear_probe.gd (headless), prints rule x {old, new}.

  python3 tools/eval/eval_ears.py [--tag now] [--family] [--allow-fail]

Rows: every creature that has ears wearing its own look, both tiers (and with --family the seven looks on the neutral head).
Cell: ok, or FAIL failing/total ears. Writes build/eval-looks/ears-<tag>.json. Exit 1 when the NEW ears fail a rule (0 with --allow-fail).
"""
import argparse, json, os, shutil, subprocess, sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
GODOT = os.environ.get("GODOT") or shutil.which("godot") or "/home/diego/.local/bin/godot"
RULES = json.load(open(REPO / "tools/eval/looks/ears.json"))["rules"]


def probe(mode, family):
    cmd = ["nice", "-n", "10", "timeout", "3000", GODOT, "--headless", "--audio-driver", "Dummy", "--path", str(REPO / "godot"),
           "--script", "res://creature/tools/ear_probe.gd", "--", mode, "high,low", "", "family" if family else ""]
    env = dict(os.environ, LIBGL_ALWAYS_SOFTWARE="1")
    p = subprocess.run(cmd, capture_output=True, text=True, env=env)
    return [json.loads(l[6:]) for l in (p.stdout + p.stderr).splitlines() if l.startswith("PROBE ")]


def measure(rule, row, ear):
    ctx = dict(ear)
    return float(eval(rule["measure"], {}, ctx)) if rule.get("scope") != "creature" else float(row.get(rule["measure"], 0.0))


def judge(rule, row, ear, val):
    lo = rule.get("min")
    hi = rule.get("max")
    if "max_by_tier" in rule:
        hi = rule["max_by_tier"][row["tier"]]
    if "per_look_from_row" in rule:
        a, b = rule["per_look_from_row"]
        t0, t1 = rule["tolerance"]
        lo = ear[a] * t0
        hi = min(ear[b] * t1, rule.get("max", 9))
    if lo is not None and val < lo:
        return False
    if hi is not None and val > hi:
        return False
    return True


def evaluate(rows):
    res = {}
    for r in RULES:
        bad = tot = 0
        fails = []
        for row in rows:
            ears = row["ears"] if r.get("scope") != "creature" else row["ears"][:1]
            for ear in ears:
                if r.get("scope") == "creature" and "symmetry" not in row:
                    continue
                v = measure(r, row, ear)
                if r.get("scope") == "creature":
                    v = row["symmetry"]
                tot += 1
                if not judge(r, row, ear, v):
                    bad += 1
                    fails.append(f'{row["id"]}/{row["tier"]}/{ear.get("look")}={v:.3f}')
        res[r["id"]] = {"bad": bad, "total": tot, "fails": fails}
    return res


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--tag", default="now")
    ap.add_argument("--family", action="store_true")
    ap.add_argument("--allow-fail", action="store_true")
    a = ap.parse_args()
    out = {}
    for mode in ("old", "new"):
        rows = probe(mode, a.family)
        out[mode] = {"rows": rows, "rules": evaluate(rows)}
    print(f'{"rule":5} {"statement":88} {"old":>12} {"new":>12}')
    new_fail = 0
    for r in RULES:
        cells = []
        for mode in ("old", "new"):
            x = out[mode]["rules"][r["id"]]
            cells.append("ok" if x["bad"] == 0 else f'FAIL {x["bad"]}/{x["total"]}')
        if cells[1] != "ok":
            new_fail += 1
        print(f'{r["id"]:5} {r["statement"][:88]:88} {cells[0]:>12} {cells[1]:>12}')
    # cost: draw calls and triangles per creature, old vs new (merged)
    cost = {}
    for mode in ("old", "new"):
        for row in out[mode]["rows"]:
            cost.setdefault((row["id"], row["tier"], row["forced_look"]), {})[mode] = (row["creature_tris"], row["creature_draws_merged"])
    print("\ncreature            tier  look      tris old -> new      merged draws old -> new")
    draws_up = 0
    for k, v in cost.items():
        if "old" in v and "new" in v:
            print(f'{k[0]:19} {k[1]:5} {k[2]:8} {v["old"][0]:7} -> {v["new"][0]:7}      {v["old"][1]:4} -> {v["new"][1]:4}')
            if v["new"][1] > v["old"][1]:
                draws_up += 1
    print(f"creatures with more merged draws than before: {draws_up}")
    Path(REPO / "build/eval-looks").mkdir(parents=True, exist_ok=True)
    json.dump({"rules": RULES, "result": {m: out[m]["rules"] for m in out}, "cost": {"|".join(k): v for k, v in cost.items()}, "rows": {m: out[m]["rows"] for m in out}},
              open(REPO / f"build/eval-looks/ears-{a.tag}.json", "w"), indent=1)
    sys.exit(0 if (new_fail == 0 and draws_up == 0) or a.allow_fail else 1)


if __name__ == "__main__":
    main()
