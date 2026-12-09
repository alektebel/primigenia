#!/usr/bin/env python3
"""False-alarm audit of the movement-eval checks.
  tools/loco/eval_audit.py sample <label> [--n 30] [--seed 20261207]   pick flagged (case, check) pairs at random (seeded, spread over the checks),
                                                                         render the frame of each one's first fault with the overlay (software GL),
                                                                         write audit/NN_*.jpg, audit/montage_K.jpg (6 per picture) and audit/sample.json
  tools/loco/eval_audit.py report <label>                               read audit/verdicts.json ({"NN": {"verdict": "real|false|unclear", "note": "..."}}) written by whoever
                                                                         looked at the pictures, and write audit.md: the false-alarm rate per check
A false alarm = the picture shows no visible fault at the flagged limb in that frame. 'unclear' counts as neither: it is reported on its own."""
import argparse
import json
import os
import random
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from eval_summary import load, BROKEN_ORDER  # noqa: E402
import motion_eval as me  # noqa: E402


def sample(a):
    d, data = load(a.label)
    pool = {}
    for c in data["cases"]:
        if "broken" not in c or c["course"] == "climb":
            continue
        for k, v in c["broken"].items():
            if v["broken"] and v["first"] >= 0:
                pool.setdefault(k, []).append((c["body"], c["course"], k, v["first"], v["frames"], v["worst"], v["leg"], c["frames"]))
    rng = random.Random(a.seed)
    checks = sorted(pool)
    for k in checks:
        rng.shuffle(pool[k])
    picked = []
    i = 0
    while len(picked) < a.n and any(pool.values()):
        k = checks[i % len(checks)]
        i += 1
        if pool[k]:
            p = pool[k].pop()
            if not any(q[0] == p[0] and q[1] == p[1] for q in picked):         # one picture per case
                picked.append(p)
    out = os.path.join(d, "audit")
    os.makedirs(out, exist_ok=True)
    specs, meta = [], {}
    for n, (body, course, chk, first, frames, worst, leg, total) in enumerate(picked, 1):
        name = "%02d_%s_%s_%s.jpg" % (n, body.replace(":", "-"), course, chk)
        specs.append("%s@%s@%d@%d@%s" % (body, course, first, total, name))
        meta["%02d" % n] = {"body": body, "course": course, "check": chk, "first_frame": first, "frames": frames, "worst": worst, "leg": leg, "image": name,
                            "replay": "godot --path godot -- --zoo-case=%s:%s --fault=%s" % (body.replace(":", "-", 1), course, chk)}
    json.dump(meta, open(os.path.join(out, "sample.json"), "w"), indent=1)
    cmd = me.godot_cmd("res://devtools/zoo/motion_sheet.gd", ["out=" + out, "specs=" + ";".join(specs), "overlay=1", "cols=1", "rows=1", "label=audit"], gl=True, timeout=3000)
    subprocess.call(cmd, env=dict(os.environ, LIBGL_ALWAYS_SOFTWARE="1"), stdin=subprocess.DEVNULL, stdout=open(os.path.join(out, "audit.log"), "w"), stderr=subprocess.STDOUT)
    imgs = [os.path.join(out, m["image"]) for m in meta.values() if os.path.exists(os.path.join(out, m["image"]))]
    for k in range(0, len(imgs), 6):
        subprocess.call(["montage"] + imgs[k:k + 6] + ["-tile", "2x3", "-geometry", "800x450+2+2", os.path.join(out, "montage_%d.jpg" % (k // 6 + 1))])
    print("audit: %d cases rendered into %s" % (len(imgs), out))


def report(a):
    d, data = load(a.label)
    out = os.path.join(d, "audit")
    meta = json.load(open(os.path.join(out, "sample.json")))
    ver = json.load(open(os.path.join(out, "verdicts.json")))
    per = {}
    for n, m in meta.items():
        v = ver.get(n)
        if not v:
            continue
        per.setdefault(m["check"], []).append((n, m, v))
    L = ["# movement-eval false-alarm audit: %s\n" % os.path.basename(d.rstrip("/")),
         "%d flagged (case, check) pairs sampled at random (seed in sample.json), spread over the checks, one picture each: the frame of the check's first fault with the overlay (foot state, target, home, support polygon, the faulting limb marked). A verdict is what the picture shows at the marked limb: `real` (a visible fault), `false` (nothing visibly wrong), `unclear` (cannot tell from one frame).\n" % len(meta),
         "| check | sampled | real | false | unclear | false-alarm rate |", "|---|---|---|---|---|---|"]
    tr = tf = 0
    for k in BROKEN_ORDER:
        rows = per.get(k)
        if not rows:
            continue
        r = sum(1 for _, _, v in rows if v["verdict"] == "real")
        f = sum(1 for _, _, v in rows if v["verdict"] == "false")
        u = sum(1 for _, _, v in rows if v["verdict"] == "unclear")
        tr += r
        tf += f
        L.append("| %s | %d | %d | %d | %d | %s |" % (k, len(rows), r, f, u, ("%.0f %% (%d of %d decided)" % (100.0 * f / (r + f), f, r + f)) if r + f else "-"))
    L.append("| all | %d | %d | %d | | %.0f %% |" % (tr + tf, tr, tf, 100.0 * tf / max(1, tr + tf)))
    L.append("\nSmall samples (2 to 4 per check): the rates are indications, not measurements.\n\n## Cases\n")
    L.append("| # | body | course | check | first frame | worst | leg | verdict | note | replay |")
    L.append("|---|---|---|---|---|---|---|---|---|---|")
    for n in sorted(meta):
        m = meta[n]
        v = ver.get(n, {"verdict": "-", "note": ""})
        L.append("| %s | %s | %s | %s | %d | %s | %s | %s | %s | `%s` |" % (n, m["body"], m["course"], m["check"], m["first_frame"], m["worst"], m["leg"], v["verdict"], v.get("note", ""), m["replay"]))
    open(os.path.join(d, "audit.md"), "w").write("\n".join(L) + "\n")
    print("\n".join(L[:20]))


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    sp = ap.add_subparsers(dest="cmd", required=True)
    s = sp.add_parser("sample")
    s.add_argument("label")
    s.add_argument("--n", type=int, default=30)
    s.add_argument("--seed", type=int, default=20261207)
    r = sp.add_parser("report")
    r.add_argument("label")
    a = ap.parse_args()
    {"sample": sample, "report": report}[a.cmd](a)
