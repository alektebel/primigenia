"""Jaw rules (tools/eval/looks/jaw.json, limits from jaw-measured.json) measured on our generated lower jaws, with the same code that measured the real mandibles.
  python3 tools/eval/eval_jaw.py [--tag now] [--old-jaw] [--allow-fail]
godot jaw_dump.gd -> blender measure_jaw.py ours -> rules. Writes build/eval-looks/jaw-<tag>.json. Exit 1 on any failed rule (0 with --allow-fail)."""
import argparse, json, os, shutil, subprocess, sys
from pathlib import Path
REPO = Path(__file__).resolve().parents[2]
GODOT = os.environ.get("GODOT") or shutil.which("godot") or "/home/diego/.local/bin/godot"
BLENDER = os.environ.get("BLENDER") or shutil.which("blender") or "/home/diego/.local/bin/blender"
LOOKS = ["starter", "wolf", "cat", "croc", "horse", "boar", "rodent", "bear", "omnivore", "hyena", "hippo", "lizard", "ape", "browser"]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--tag", default="now")
    ap.add_argument("--old-jaw", action="store_true")
    ap.add_argument("--allow-fail", action="store_true")
    ap.add_argument("--tiles", default="")
    ap.add_argument("--v3", action="store_true", help="mouth v3: measure the BONE mandible of craneo.gd (Merodeador, cat look) instead of the skin")
    a = ap.parse_args()
    out_dir = REPO / "build" / "eval-looks"
    out_dir.mkdir(parents=True, exist_ok=True)
    dump = out_dir / ("jaw-dump-%s.json" % a.tag)
    ours = out_dir / ("jaw-ours-%s.json" % a.tag)
    env = dict(os.environ, CPORE_NEW_MOUTH="1", LIBGL_ALWAYS_SOFTWARE="1")
    if a.old_jaw:
        env["MOUTH_OLDJAW"] = "1"
    if a.v3:
        env["MOUTH_V3"] = "1"
    subprocess.run(["nice", "-n", "10", "timeout", "1800", GODOT, "--headless", "--audio-driver", "Dummy", "--path", str(REPO / "godot"), "--script",
                    "res://creature/tools/jaw_dump3.gd" if a.v3 else "res://creature/tools/jaw_dump.gd", "--", str(dump)], env=env, capture_output=True, text=True)
    cmd = ["nice", "-n", "10", BLENDER, "-b", "--python-use-system-env", "-P", str(REPO / "tools/eval/measure_jaw.py"), "--", "ours", str(dump), str(ours)]
    if a.tiles:
        cmd.append(a.tiles)
    subprocess.run(cmd, capture_output=True, text=True)
    items = json.load(open(ours))["items"]
    rules = json.load(open(REPO / "tools/eval/looks/jaw.json"))
    res = {}
    for r in rules["rules"]:
        row = {}
        for look in LOOKS:
            lim = r["limits"][rules["look_type"][look]]
            cfgs = [i for i in items if i["look"] == look]
            bad = [i["key"] for i in cfgs if i["numbers"].get(r["measure"]) is None or not (lim["lo"] <= i["numbers"][r["measure"]] <= lim["hi"])]
            row[look] = {"failed": len(bad), "total": len(cfgs), "keys": bad}
        res[r["id"]] = row
    ex = rules["extra"][0]
    row = {}
    for look in LOOKS:
        cfgs = [i for i in items if i["look"] == look]
        bad = [i["key"] for i in cfgs if i.get("rooted") is None or i["rooted"] < ex["min_share"]]
        row[look] = {"failed": len(bad), "total": len(cfgs), "keys": bad}
    res[ex["id"]] = row
    json.dump({"tag": a.tag, "old_jaw": a.old_jaw, "results": res}, open(out_dir / ("jaw-%s.json" % a.tag), "w"), indent=1)
    failing_rules = 0
    failed_checks = total = 0
    print("%-5s %s" % ("rule", " ".join("%-8s" % l for l in LOOKS)))
    for rid, row in res.items():
        cells = []
        for look in LOOKS:
            c = row[look]
            total += c["total"]
            failed_checks += c["failed"]
            cells.append("%-8s" % ("ok" if c["failed"] == 0 else "FAIL %d/%d" % (c["failed"], c["total"])))
        if any(row[l]["failed"] for l in LOOKS):
            failing_rules += 1
        print("%-5s %s" % (rid, " ".join(cells)))
    print("jaw rules: %d, rules failing: %d; checks: %d, failures: %d" % (len(res), failing_rules, total, failed_checks))
    sys.exit(1 if (failed_checks and not a.allow_fail) else 0)


main()
