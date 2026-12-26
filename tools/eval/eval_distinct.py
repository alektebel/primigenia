#!/usr/bin/env python3
"""Rule `distinct` (owner 2026-12-22: "everyone is getting the same cranium. we have plenty of craniums to try"): no two CREATURES share a skull.

  python3 tools/eval/eval_distinct.py DIR [NAMES]      # DIR from build/v3/distinct.sh: looks.json (craneo.gd LOOKS, V3_BY_NAME) and <look>/sil.png

Every pair of creatures that wear v3 (looks nobody wears yet are printed but do not count):
  S  skull: each creature has its own look and its look names its own measured specimens (the `skull` field, tools/eval/skull_tables.py).
  D1 anatomy: muzzle length and width (head radii), mandible depth at mid-length / length (J1), hinge height (J7), upper canine / jaw depth,
     cheek-tooth flatness (blade 0, cone .3, bunodont .8, grinder 1), teeth in the mouth, gape (rad). Each over its span below; root mean square.
     Limit >= .15 (starting value).
  D2 silhouette: the closed head, side view at game distance, on ONE body (Merodeador), so only the skull differs. 1 - IoU of the masks.
     Limit >= .06 (starting value).
  D3 outline: half-width and top height of the bone in head radii, every .1 R from the join to the tip of the longer muzzle; root mean square.
     Limit >= .08 R (starting value).
All limits are checked by the owner on the grey row "cada cabeza, su calavera". Exit 1 if a pair fails any.
"""
import json, math, sys
from pathlib import Path
from PIL import Image

D = Path(sys.argv[1])
DUMP = json.load(open(D / "looks.json"))
LOOKS, WEAR = DUMP["looks"], DUMP["by_name"]
if len(sys.argv) > 2:   # only these creatures, e.g. "Merodeador,Garfio,Rondo,Starter E: First loop"
    WEAR = {k: v for k, v in WEAR.items() if k in sys.argv[2].split(",")}; assert len(WEAR) == len(sys.argv[2].split(","))
SHOWN = {"cat": "cat", "hyena": "wolf", "omnivore": "starter", "horse": "horse", "hippo": "hippo", "browser": "browser", "ape": "ape", "lizard": "lizard", "rodent": "rodent", "boar": "boar", "croc": "croc", "garza": "garza", "ancho": "ancho", "casco": "casco"}   # v3 look -> the mouth_looks name the renders used
FLAT = {"carnassial": 0.0, "premolar": .3, "cone": .3, "molar": .8, "grinder": 1.0}
SPAN = {"muzzle": 1.0, "width": .4, "J1": .2, "J7": .4, "canine": .5, "flat": 1.0, "teeth": 40.0, "gape": .6}
D1_MIN, D2_MIN, D3_MIN = .15, .06, .08


def tab(t, x):
    if x <= t[0][0]:
        return t[0][1]
    for a, b in zip(t, t[1:]):
        if x <= b[0]:
            return a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0])
    return t[-1][1]


def vector(P):
    F = P["form"]
    cheek = F["up"]["cheek"] + F["lo"]["cheek"]
    n = 2 * sum(len(F[j]["inc"]) + (1 if F[j]["can"] else 0) + len(F[j]["cheek"]) for j in ("up", "lo"))
    md = tab(P["MD"], .5)
    can = F["up"]["can"][0] / md if F["up"]["can"] else 0.0
    return {"muzzle": P["zn"], "width": tab(P["BW"], .14) * P["L"], "J1": md, "J7": P["con"], "canine": can, "flat": sum(FLAT[c[0]] for c in cheek) / max(len(cheek), 1), "teeth": n, "gape": P["gape"]}


def mask(p):
    # the creature's pixels: where the render differs from the same frame with the creature hidden (bg.png)
    im, bg = Image.open(p).convert("RGB"), Image.open(p.parent / "bg.png").convert("RGB")
    return {(x, y) for y in range(im.height) for x in range(im.width) if sum(abs(u - v) for u, v in zip(im.getpixel((x, y)), bg.getpixel((x, y)))) > 30}


def outline(P, x):
    # (half-width, top height) of the bone x head radii in front of the join; nothing in front of the nose
    u = (P["zn"] - x) / P["L"]
    return (0.0, 0.0) if u < 0 else (tab(P["BW"], u) * P["L"], tab(P["HT"], u) * P["L"])


def d3(A, B):
    n = int(max(A["zn"], B["zn"]) * 10) + 1
    s = sum((p - q) ** 2 for i in range(n) for p, q in zip(outline(A, i * .1), outline(B, i * .1)))
    return math.sqrt(s / (2 * n))


vec = {k: vector(LOOKS[k]) for k in SHOWN if k in LOOKS}
sil = {k: mask(D / SHOWN[k] / "sil.png") for k in vec if (D / SHOWN[k] / "sil.png").exists()}
who = {}
bad = 0
for n, k in WEAR.items():
    who.setdefault(k, []).append(n)
for k, ns in who.items():
    if len(ns) > 1:
        bad += 1; print("FAIL S: %s share the look %s" % (" and ".join(ns), k))
print("heads:")
for k, v in vec.items():
    print("  %-9s %-28s skull %-26s %s" % (k, ", ".join(who.get(k, ["(nobody yet)"])), LOOKS[k].get("skull", "NONE"), "  ".join("%s %.3g" % (a, b) for a, b in v.items())))
print("pairs: D1 (>= %.2f)  D2 silhouette 1-IoU (>= %.2f)  D3 outline in R (>= %.2f)" % (D1_MIN, D2_MIN, D3_MIN))
ks = list(vec); low = {"D1": (9, ""), "D2": (9, ""), "D3": (9, "")}
for i in range(len(ks)):
    for j in range(i + 1, len(ks)):
        a, b = ks[i], ks[j]
        d1 = math.sqrt(sum(((vec[a][t] - vec[b][t]) / SPAN[t]) ** 2 for t in SPAN) / len(SPAN))
        if (a not in sil or b not in sil) and not (a in who and b in who):
            continue   # a look nobody asked about wears, and no render of it
        if a not in sil or b not in sil:
            print("missing silhouette:", a if a not in sil else b); sys.exit(2)
        d2 = 1 - len(sil[a] & sil[b]) / len(sil[a] | sil[b])
        o = d3(LOOKS[a], LOOKS[b])
        same = LOOKS[a].get("skull", "") == LOOKS[b].get("skull", "")
        both = a in who and b in who
        ok = d1 >= D1_MIN and d2 >= D2_MIN and o >= D3_MIN and not same
        bad += (not ok) and both
        if both:
            for t, x in (("D1", d1), ("D2", d2), ("D3", o)):
                low[t] = min(low[t], (x, a + "/" + b))
        print("  %-9s %-9s D1 %.3f  D2 %.3f  D3 %.3f  %s%s" % (a, b, d1, d2, o, "ok" if ok else "FAIL", "" if both else " (not worn: does not count)"))
print("closest worn pairs:", "  ".join("%s %.3f %s" % (t, x[0], x[1]) for t, x in low.items()))
n = len(who)
print("distinct:", "FAILED" if bad else "ok", "(%d creatures, %d pairs)" % (len(WEAR), n * (n - 1) // 2))
sys.exit(1 if bad else 0)
