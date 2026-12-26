#!/usr/bin/env python3
"""Look validator: rules per part family (tools/eval/looks/<family>.json) measured on the built meshes and on renders.

  python3 tools/eval/eval_looks.py [--family teeth] [--tag now] [--looks wolf,cat] [--no-images] [--no-geometry] [--old-teeth] [--allow-fail]

Geometry, colour and motion rules: godot/creature/tools/look_probe.gd (headless) builds every look on its natural creature plus a thick and a thin head, both tiers.
Image rules: devtools/tools/criaturas.gd (software GL under xvfb, silent) renders stills of the natural creature, closed and open, close range and game distance;
the runner masks the mouth region and measures pixels (Pillow only).
Prints a table (rule x look: ok or FAIL failing/total configs) and writes build/eval-looks/<family>-<tag>.json. Exit 1 on any failure (0 with --allow-fail).
Starting-value ranges: see the rule files. The rules are a screen, not the judge.
"""
import argparse, json, math, os, subprocess, sys, shutil, random
from pathlib import Path
from PIL import Image

REPO = Path(__file__).resolve().parents[2]
GODOT = os.environ.get("GODOT") or shutil.which("godot") or "/home/diego/.local/bin/godot"
LOOKS = ["starter", "wolf", "cat", "croc", "horse", "boar", "rodent", "bear"]


def lum(c):
    return .2126 * c[0] + .7152 * c[1] + .0722 * c[2]


def dist(a, b):
    return math.sqrt(sum((x - y) ** 2 for x, y in zip(a, b)))


def godot_env(extra=None):
    e = dict(os.environ, LIBGL_ALWAYS_SOFTWARE="1", CPORE_NEW_MOUTH="1")
    if extra:
        e.update(extra)
    return e


def run_probe(looks, old):
    cmd = ["nice", "-n", "10", "timeout", "3000", GODOT, "--headless", "--audio-driver", "Dummy", "--path", str(REPO / "godot"),
           "--script", "res://creature/tools/look_probe.gd", "--", ",".join(looks), "high,low"]
    p = subprocess.run(cmd, capture_output=True, text=True, env=godot_env({"MOUTH_OLDTEETH": "1"} if old else None))
    rows = []
    for ln in (p.stdout + p.stderr).splitlines():
        if ln.startswith("PROBE "):
            rows.append(json.loads(ln[6:]))
    return rows


# ---------------------------------------------------------------- images

def classify(px):
    r, g, b = px
    mx, mn = max(px), min(px)
    l = .2126 * r + .7152 * g + .0722 * b
    s = (mx - mn) / mx if mx else 0
    return l, s


def region_pixels(img, rect, pad=2):
    x0, y0, x1, y1 = [int(v) for v in rect]
    x0, y0 = max(x0 - pad, 0), max(y0 - pad, 0)
    x1, y1 = min(x1 + pad, img.width), min(y1 + pad, img.height)
    if x1 - x0 < 4 or y1 - y0 < 4:
        return None
    crop = img.crop((x0, y0, x1, y1)).convert("RGB")
    return crop, crop.width, crop.height


def metric(name, img, mask, rect):
    """img: the render; mask: the same view with teeth white on black (None: not available); rect: the mouth region (lips, teeth, tongue)."""
    got = region_pixels(img, rect)
    if got is None:
        return None
    crop, w, h = got
    n = w * h
    if name in ("white_share", "white_run", "tooth_blobs"):
        mk = region_pixels(mask, rect) if mask is not None else None
        if mk is None:
            return None
        tooth = [px > 110 for px in mk[0].convert("L").getdata()]
        if name == "white_share":
            return sum(tooth) / n
        if name == "white_run":
            best = 0
            for y in range(h):
                run = 0
                for x in range(w):
                    if tooth[y * w + x]:
                        run += 1
                        best = max(best, run)
                    else:
                        run = 0
            return best / w
        seen = [False] * n
        blobs = 0
        for i in range(n):
            if not tooth[i] or seen[i]:
                continue
            stack = [i]
            seen[i] = True
            size = 0
            while stack:
                j = stack.pop()
                size += 1
                x, y = j % w, j // w
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    xx, yy = x + dx, y + dy
                    if 0 <= xx < w and 0 <= yy < h:
                        k = yy * w + xx
                        if tooth[k] and not seen[k]:
                            seen[k] = True
                            stack.append(k)
            if size >= 4:
                blobs += 1
        return blobs
    L = [(.2126 * r + .7152 * g + .0722 * b) for (r, g, b) in crop.getdata()]
    if name == "dark_share":
        return sum(1 for l in L if l < 70) / n
    if name == "line_contrast":
        srt = sorted(L)
        return (srt[n // 2] - srt[int(.05 * (n - 1))]) / 255.0
    raise KeyError(name)


def render(look, cfg, out, old):
    out.mkdir(parents=True, exist_ok=True)
    port = random.randint(300, 900)
    for seg, size in (("dientes_stills", [960, 540]), ("game", [1920, 1080])):
        d = out / seg
        if (d / "regions.json").exists():
            continue
        d.mkdir(parents=True, exist_ok=True)
        jf = out / f"{seg}.json"
        jf.write_text(json.dumps({"out": str(d), "id": cfg["id"], "segment": seg, "swap": cfg["swap"], "new_mouth": True, "frames": 1, "size": size}))
        cmd = ["nice", "-n", "10", "timeout", "1500", "xvfb-run", "-a", "-s", "-screen 0 1280x720x24", GODOT, "--rendering-driver", "opengl3",
               "--audio-driver", "Dummy", "--path", str(REPO / "godot"), "--script", "res://devtools/tools/criaturas.gd", "--", str(jf)]
        env = godot_env({"MOUTH_OLDTEETH": "1"} if old else None)
        subprocess.run(cmd, capture_output=True, text=True, env=env)


# ---------------------------------------------------------------- rules

SAFE = {"min": min, "max": max, "abs": abs, "lum": lum, "dist": dist, "any": any, "sum": sum}


def measure_expr(expr, m):
    env = dict(SAFE)
    env.update(m)
    env["nose_colour"] = m["colours"]["nose"]["b"] if "nose" in m.get("colours", {}) and m["colours"]["nose"]["a"] != m["colours"]["nose"]["b"] else m["colours"]["nose"]["a"]
    return eval(expr, {"__builtins__": {}}, env)


def limits(rule, look):
    lim = {"min": rule.get("min"), "max": rule.get("max")}
    lim.update(rule.get("per_look", {}).get(look, {}))
    return lim


def judge(val, lim):
    if val is None:
        return False
    if lim.get("min") is not None and val < lim["min"] - 1e-9:
        return False
    if lim.get("max") is not None and val > lim["max"] + 1e-9:
        return False
    return True


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--family", default="teeth")
    ap.add_argument("--tag", default="now")
    ap.add_argument("--looks", default=",".join(LOOKS))
    ap.add_argument("--no-images", action="store_true")
    ap.add_argument("--no-geometry", action="store_true")
    ap.add_argument("--old-teeth", action="store_true", help="measure the previous teeth (baseline)")
    ap.add_argument("--allow-fail", action="store_true")
    a = ap.parse_args()
    spec = json.loads((REPO / "tools/eval/looks" / f"{a.family}.json").read_text())
    looks = a.looks.split(",")
    outdir = REPO / "build/eval-looks"
    outdir.mkdir(parents=True, exist_ok=True)
    results = []   # {rule, look, config, tier, value, ok, limits}
    rules = spec["rules"]
    if not a.no_geometry:
        rows = run_probe(looks, a.old_teeth)
        if len(rows) != len(looks) * 6:
            print("probe returned %d rows, expected %d" % (len(rows), len(looks) * 6), file=sys.stderr)
        for m in rows:
            if "error" in m:
                print("probe error", m, file=sys.stderr)
                continue
            for r in rules:
                if "measure" not in r:
                    continue
                try:
                    v = measure_expr(r["measure"], m)
                except Exception as ex:
                    v = None
                    print("rule %s failed on %s/%s/%s: %s" % (r["id"], m["look"], m["config"], m["tier"], ex), file=sys.stderr)
                lim = limits(r, m["look"])
                if r["id"] == "B1" and m["look"] == "rodent":
                    lim["max"] = None
                results.append({"rule": r["id"], "look": m["look"], "config": m["config"], "tier": m["tier"], "value": v, "ok": judge(v, lim), "limits": lim})
        (outdir / f"{a.family}-{a.tag}-probe.json").write_text(json.dumps(rows))
    if not a.no_images:
        for look in looks:
            cfg = spec["creatures"][look]
            rd = outdir / f"img-{a.tag}" / look
            render(look, cfg, rd, a.old_teeth)
            regions = {}
            for seg in ("dientes_stills", "game"):
                f = rd / seg / "regions.json"
                if f.exists():
                    regions[seg] = json.loads(f.read_text())
            for r in rules:
                if "image" not in r:
                    continue
                lim = limits(r, look)
                for view in r["image"]["views"]:
                    seg = "game" if view.startswith("game") else "dientes_stills"
                    rect = regions.get(seg, {}).get(view)
                    path = rd / seg / f"{view}.jpg"
                    v = None
                    mpath = rd / seg / f"{view}_mask.jpg"
                    if rect and path.exists():
                        v = metric(r["image"]["metric"], Image.open(path), Image.open(mpath) if mpath.exists() else None, rect)
                    results.append({"rule": r["id"], "look": look, "config": "natural:" + view, "tier": "high", "value": v, "ok": judge(v, lim), "limits": lim})
    (outdir / f"{a.family}-{a.tag}.json").write_text(json.dumps(results, indent=1))
    # ---- table
    ids = [r["id"] for r in rules if any(x["rule"] == r["id"] for x in results)]
    print("%-4s %-52s" % ("rule", "statement") + "".join("%-9s" % l[:8] for l in looks))
    bad_rules = 0
    for r in rules:
        if r["id"] not in ids:
            continue
        cells = []
        for l in looks:
            rs = [x for x in results if x["rule"] == r["id"] and x["look"] == l]
            nbad = sum(1 for x in rs if not x["ok"])
            cells.append("ok" if nbad == 0 else "FAIL %d/%d" % (nbad, len(rs)))
        if any(c != "ok" for c in cells):
            bad_rules += 1
        print("%-4s %-52s" % (r["id"], r["statement"][:50]) + "".join("%-9s" % c for c in cells))
    total_bad = sum(1 for x in results if not x["ok"])
    print("\n%d rules, %d failing (%d of %d checks fail) [%s]" % (len(ids), bad_rules, total_bad, len(results), a.tag))
    sys.exit(0 if (total_bad == 0 or a.allow_fail) else 1)


if __name__ == "__main__":
    main()
