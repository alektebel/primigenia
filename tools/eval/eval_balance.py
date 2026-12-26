#!/usr/bin/env python3
"""Balance rule (SP-1b, A254.3): is the centre of mass over the feet?

  python3 tools/eval/eval_balance.py [--bodies data:zanco,...] [--label now] [--neck 1.0] [--genome-dir DIR] [--allow-fail]

Probe: godot/devtools/collide/balance_probe.gd (headless). Centre of mass = volume integral of the posed skin meshes (uniform density;
--neck 0.6 makes the neck and head lighter: a sensitivity run, a STARTING VALUE, air sacs lighten a bird's neck). Support = the ground
contact of the planted feet (convex hull, ground plane). Output: build/eval-balance/<label>.json and a markdown table on stdout.

Why: a two-legged runner stands with its centre of mass over its feet. In birds the mass is ahead of the hip, the femur is held near
horizontal and the foot comes forward under the mass (Allen, Bates, Li & Hutchinson 2013, Nature 497:104, doi:10.1038/nature12059).

RULE `balance` (margins are horizontal, divided by the leg length; all three limits are STARTING VALUES, judged by the owner on the page):
  rest  : the centre of mass falls inside the support polygon with margin >= REST_MIN
  walk  : |mean over the frames with a foot down of the fore-aft offset CoM - feet| <= CYCLE_MEAN   (during a stride the mass passes over
  run   : the foot, from behind it to ahead of it: a body that hangs ahead of its feet keeps a positive mean), and the same for run
The lateral offset in single support is left to the gait (a biped falls from foot to foot); it is reported, not judged.
"""
import argparse, json, os, shutil, subprocess, sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
GODOT = os.environ.get("GODOT") or shutil.which("godot") or "/home/diego/.local/bin/godot"
REST_MIN = 0.05
CYCLE_MEAN = 0.20
DATA = ["rondo", "zanco", "espinodo", "garfio", "acechalunas", "babosa", "brujula", "corona", "merodeador", "hatchling", "cuarteta", "flyer",
        "starters/a_grazer", "starters/b_runner", "starters/c_sprawler", "starters/d_knuckle", "starters/e_first"]
MOTIONS = ["static", "walk", "run"]


def hull(pts):
    pts = sorted({(round(x, 5), round(z, 5)) for x, z in pts})
    if len(pts) < 3:
        return pts

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    def half(seq):
        h = []
        for p in seq:
            while len(h) >= 2 and cross(h[-2], h[-1], p) <= 0:
                h.pop()
            h.append(p)
        return h[:-1]

    return half(pts) + half(pts[::-1])


def margin(p, poly):
    """Signed distance from p to the polygon edge: positive inside."""
    if not poly:
        return float("nan")
    d, inside = 1e9, len(poly) > 2
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        ab = (b[0] - a[0], b[1] - a[1])
        ap = (p[0] - a[0], p[1] - a[1])
        l2 = ab[0] ** 2 + ab[1] ** 2
        k = max(0.0, min(1.0, (ap[0] * ab[0] + ap[1] * ab[1]) / l2)) if l2 > 0 else 0.0
        d = min(d, ((ap[0] - ab[0] * k) ** 2 + (ap[1] - ab[1] * k) ** 2) ** 0.5)
        if ab[0] * ap[1] - ab[1] * ap[0] < 0:
            inside = False
    return d if inside else -d


def measure(body):
    L = body["leg_len"]
    out = {"name": body["name"], "legs": body["legs"], "leg_len": L}
    for m, samples in body["motions"].items():
        rows = []
        for s in samples:
            if not s["feet"]:
                continue  # flight phase
            poly = hull(s["feet"])
            cx, cz = s["com"][0], s["com"][2]
            fz = [p[1] for p in s["feet"]]
            mid = (min(fz) + max(fz)) / 2
            rows.append({"margin": margin((cx, cz), poly) / L, "fore": (cz - mid) / L, "com": s["com"],
                         "front": (max(fz) - cz) / L, "back": (cz - min(fz)) / L})
        if not rows:
            out[m] = None
            continue
        slip, prev = 0.0, {}
        for s in samples:  # foot slip: how far a planted foot's origin moves on the ground between two samples (1/30 s)
            now = {int(f[0]): (f[1], f[3]) for f in s["soles"]}
            for j, q in now.items():
                if j in prev:
                    slip = max(slip, ((q[0] - prev[j][0]) ** 2 + (q[1] - prev[j][1]) ** 2) ** 0.5)
            prev = now
        out[m] = {"slip_cm": 100 * slip, "margin": min(r["margin"] for r in rows), "fore_mean": sum(r["fore"] for r in rows) / len(rows),
                  "fore_min": min(r["fore"] for r in rows), "fore_max": max(r["fore"] for r in rows),
                  "front": rows[0]["front"], "back": rows[0]["back"], "n": len(rows), "com": rows[0]["com"]}
    fails = []
    st = out.get("static")
    if st is None or st["margin"] < REST_MIN:
        fails.append("rest")
    for m in ("walk", "run"):
        if out.get(m) is not None and abs(out[m]["fore_mean"]) > CYCLE_MEAN:
            fails.append(m)
    out["fails"] = fails
    return out


def run(bodies, label, neck=1.0):
    d = REPO / "build/eval-balance"
    d.mkdir(parents=True, exist_ok=True)
    job = d / f"job-{label}.json"
    out = d / f"raw-{label}.json"
    out.unlink(missing_ok=True)
    job.write_text(json.dumps({"out": str(out), "bodies": bodies, "motions": MOTIONS, "neck_density": neck}))
    with open(d / f"probe-{label}.log", "w") as log:
        subprocess.run(["nice", "-n", "10", "timeout", "1500", GODOT, "--headless", "--audio-driver", "Dummy", "--path", str(REPO / "godot"),
                        "--script", "res://devtools/collide/balance_probe.gd", "--", str(job)], stdout=log, stderr=subprocess.STDOUT,
                       env=dict(os.environ, LIBGL_ALWAYS_SOFTWARE="1"))
    if not out.exists():
        sys.exit("balance probe failed, see " + str(d / f"probe-{label}.log"))
    res = {b["body"]: measure(b) for b in json.loads(out.read_text()) if "error" not in b}
    (d / f"{label}.json").write_text(json.dumps(res, indent=1))
    return res


def table(res):
    lines = ["| creature | legs | rest margin | rest CoM-feet (fore+) | walk mean (min..max) | run mean (min..max) | balance |",
             "|---|---|---|---|---|---|---|"]
    for k, r in res.items():
        def cyc(m):
            v = r.get(m)
            return "-" if v is None else f"{v['fore_mean']:+.2f} ({v['fore_min']:+.2f}..{v['fore_max']:+.2f})"
        st = r.get("static")
        lines.append(f"| {k.split(':', 1)[1]} | {r['legs']} | " + (f"{st['margin']:+.2f} | {st['fore_mean']:+.2f}" if st else "- | -") +
                     f" | {cyc('walk')} | {cyc('run')} | " + ("ok" if not r["fails"] else "FAIL " + ",".join(r["fails"])) + " |")
    return "\n".join(lines)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--bodies", default=",".join("data:" + n for n in DATA))
    ap.add_argument("--label", default="now")
    ap.add_argument("--neck", type=float, default=1.0)
    ap.add_argument("--allow-fail", action="store_true")
    a = ap.parse_args()
    res = run(a.bodies.split(","), a.label, a.neck)
    print(table(res))
    sys.exit(0 if a.allow_fail or not any(r["fails"] for r in res.values()) else 1)


if __name__ == "__main__":
    main()
