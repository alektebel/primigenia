#!/usr/bin/env python3
"""Limb validator: rules of tools/eval/looks/legs.json measured on the built meshes and on a walk (godot/creature/tools/probe_legs.gd, headless).

  python3 tools/eval/eval_legs.py [--tag now] [--types zanca] [--configs old,ratite,paw,hoof] [--allow-fail]

Same file format as tools/eval/looks/<family>.json of the look validator (eval_looks.py); this runner is separate so the legs do not wait for that tool.
Configs: old = the pre-redesign zanca (ZancaLeg.legacy), ratite / paw / hoof = the three feet of the new one. Every config is measured on flat ground
(and, for the contact rules, on a 12 % slope). Prints rule x config x creature (ok or FAIL) and writes build/eval-looks/legs-<tag>.json. Exit 1 on a failure of a NEW config.
"""
import argparse, json, os, shutil, subprocess, sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
GODOT = os.environ.get("GODOT") or shutil.which("godot") or "/home/diego/.local/bin/godot"
CONF = {"standard": (0, -1), "old": (1, -1), "ratite": (0, 0), "paw": (0, 1), "hoof": (0, 2)}


def probe(ids, legacy, form, types, walk, slope, quality, out):
    cmd = ["nice", "-n", "10", "timeout", "1800", GODOT, "--headless", "--audio-driver", "Dummy", "--path", str(REPO / "godot"),
           "--script", "res://creature/tools/probe_legs.gd", "--", str(out), ",".join(ids), str(legacy), str(form), types, str(walk), str(slope), quality]
    p = subprocess.run(cmd, capture_output=True, text=True, env=dict(os.environ, LIBGL_ALWAYS_SOFTWARE="1"))
    if not Path(out).exists():
        sys.exit("probe failed:\n" + p.stdout[-2000:] + p.stderr[-2000:])
    return json.loads(Path(out).read_text())


def get(row, path):
    cur = row
    for k in path.split("."):
        if not isinstance(cur, dict) or k not in cur:
            return None
        cur = cur[k]
    return cur


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--tag", default="now")
    ap.add_argument("--types", default="zanca")
    ap.add_argument("--configs")
    ap.add_argument("--allow-fail", action="store_true")
    a = ap.parse_args()
    spec = json.loads((REPO / "tools/eval/looks/legs.json").read_text())
    if a.types == "pata":
        data = REPO / "godot/game/data"
        spec["creatures"] = {}
        for path in sorted(data.rglob("*.json")):
            g = json.loads(path.read_text())
            if isinstance(g, dict) and any(isinstance(p, dict) and p.get("type") == "pata" for p in g.get("parts", [])):
                key = path.relative_to(data).with_suffix("").as_posix()
                spec["creatures"][key] = {"id": key}
    if not a.configs:
        a.configs = "standard" if a.types == "pata" else "old,ratite,paw,hoof"
    ids = [c["id"] for c in spec["creatures"].values()]
    names = list(spec["creatures"])
    tmp = REPO / "build/eval-looks"
    tmp.mkdir(parents=True, exist_ok=True)
    results = {}
    for cfg in a.configs.split(","):
        legacy, form = CONF[cfg]
        flat = probe(ids, legacy, form, a.types, 1, 0, "high", tmp / f"legs-{cfg}-flat.json")
        slope = probe(ids, legacy, form, a.types, 1, 1, "high", tmp / f"legs-{cfg}-slope.json")
        low = probe(ids, legacy, form, a.types, 0, 0, "low", tmp / f"legs-{cfg}-low.json")
        rows = {}
        for i, nm in enumerate(names):
            hi = next(r for r in flat if r["id"] == ids[i])
            sl = next(r for r in slope if r["id"] == ids[i])
            lw = next(r for r in low if r["id"] == ids[i])
            for key in ("walk", "run"):
                for src, tag in ((hi, "flat"), (sl, "slope")):
                    w = src[key]
                    src[key]["contact_height_cm"] = 100 * max(abs(w["lowest_min"]), abs(w["lowest_max"]))
                    src[key]["slip_cm"] = 100 * w["slip_max"]
            # the worse of flat and slope for the contact rules
            for key in ("walk", "run"):
                hi[key]["contact_height_cm"] = max(hi[key]["contact_height_cm"], sl[key]["contact_height_cm"])
                hi[key]["slip_cm"] = max(hi[key]["slip_cm"], sl[key]["slip_cm"])
            rows[nm] = {"high": hi, "low": lw}
        results[cfg] = rows
    table = []
    fails = {}
    for r in spec["rules"]:
        line = {"rule": r["id"]}
        for cfg, rows in results.items():
            for nm, tiers in rows.items():
                v = get(tiers[r["tier"]], r["metric"])
                ok = v is not None and (("min" not in r or v >= r["min"]) and ("max" not in r or v <= r["max"]))
                line[f"{cfg}/{nm}"] = {"value": v, "ok": ok}
                if not ok:
                    fails.setdefault(cfg, []).append(f"{r['id']}/{nm}")
        table.append(line)
    cols = [f"{c}/{n}" for c in results for n in names]
    print("%-22s" % "rule" + "".join("%-18s" % c for c in cols))
    for line in table:
        out = "%-22s" % line["rule"]
        for c in cols:
            cell = line[c]
            v = cell["value"]
            out += "%-18s" % (("ok   " if cell["ok"] else "FAIL ") + ("%.3g" % v if isinstance(v, (int, float)) else "n/a"))
        print(out)
    (tmp / f"legs-{a.tag}.json").write_text(json.dumps({"rules": spec["rules"], "table": table, "results": results}, indent=1))
    bad = {c: f for c, f in fails.items() if c != "old"}
    print("old config fails:", sorted(set(f.split("/")[0] for f in fails.get("old", []))))
    print("new configs fail:", bad or "none")
    sys.exit(0 if (not bad or a.allow_fail) else 1)


if __name__ == "__main__":
    main()
