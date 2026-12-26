#!/usr/bin/env python3
"""Writes the outline tables (BW, HT, and PP / MW scaled with them) of craneo.gd's looks from looks/skull-measured.json. One skull per look; run
after changing PLAN or the measurements (PP and MW start from looks/skull-base.json, so running it again changes nothing):   python3 tools/eval/skull_tables.py

bw / ht: the specimen each table comes from (a mandible gives only the outline from above). L, zn: skull length and muzzle length in head radii (design
values: how big the skull is on this neck). wmax: the widest half-width is set to this share of L, so the skull's cheekbones meet the head (a shorter L than the
bone's keeps the outline's shape along the skull and widens it). tip: crown height taken off `ht` when the row was read at the tooth tips. Flesh, by eye:
`lips` widens the first 20 % (soft muzzle), `nose` is the least height of the first 20 % as a share of the height at .32 (cartilage over the open nose of any mammal, most in a
deer or a horse). `fill`: cheek flesh, the concave envelope of the half-widths from the nose to the cheekbones. `v`: V angle of
the lower jaw in degrees (rule J11, from the measured mandibles), a straight body from um .35 back. `ramp` (height, u): the bridge rises in a straight line from
u .1 to this height at this u (skin and muscle over a step in the bone, and the way up to this body's taller head)."""
import json, math, re
from pathlib import Path
R = Path(__file__).resolve().parents[2]
M = {s["id"]: s for s in json.load(open(R / "tools/eval/looks/skull-measured.json"))["specimens"]}
BASE = json.load(open(R / "tools/eval/looks/skull-base.json"))["looks"]
PLAN = {
    "cat": dict(bw="lion", ht="lion", L=2.95, zn=1.05, wmax=.33, tip=.0, lips=1.12, nose=.95),
    "hyena": dict(bw="hyena", ht="hyena", L=3.05, zn=1.25, wmax=.325, tip=.03, lips=1.08, nose=.85, v=26),
    "omnivore": dict(bw="bear", ht="bear", L=3.3, zn=1.5, wmax=.29, tip=.0, lips=1.05, nose=.68),
    "hippo": dict(bw="elk", ht="elk", L=3.45, zn=1.8, wmax=.30, tip=.03, lips=1.45, nose=.9),
    "horse": dict(bw="horse", ht="horse", L=4.8, zn=2.9, wmax=.2, tip=.03, lips=1.2, nose=.7),
    "browser": dict(bw="moose", ht="moose", L=5.4, zn=4.9, wmax=.18, tip=.03, lips=1.15, nose=.75),
    "coloso": dict(bw="caribou", ht="moose", L=4.3, zn=2.5, wmax=.235, tip=.03, lips=1.6, nose=1.0),
    "ape": dict(bw="gorilla", ht="gorilla", L=3.2, zn=1.4, wmax=.30, tip=.03, lips=1.12, nose=.72, fill=True, ramp=(.42, .34)),
    "lizard": dict(bw="komodo", ht="caiman", L=3.2, zn=1.35, wmax=.30, tip=.0, lips=1.0, nose=.0, ramp=(.31, .42), v=10.5),
    "boar": dict(bw="babirusa", ht="archaeotherium", L=3.3, zn=1.6, wmax=.29, tip=.03, lips=1.0, nose=.5, v=1),
    "rodent": dict(bw="beaver", ht="beaver", L=2.7, zn=1.1, wmax=.35, tip=.05, lips=1.1, nose=.0),
    "croc": dict(bw="caiman", ht="caiman", L=3.8, zn=2.25, wmax=.26, tip=.0, lips=1.0, nose=.0),
}


def tab(t, x):
    if x <= t[0][0]:
        return t[0][1]
    for a, b in zip(t, t[1:]):
        if x <= b[0]:
            return a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0])
    return t[-1][1]


def fmt(t):
    return "[" + ", ".join("[%g, %.3g]" % (u, v) for u, v in t) + "]"


p = R / "godot/creature/craneo.gd"
s = p.read_text()
for name, c in PLAN.items():
    i = s.index('\t"%s": {\n' % name); j = s.index('"low": [', i); t = s[i:j]
    old = num = BASE[name]
    b, h = M[c["bw"]], M[c["ht"]]
    front = [v for u, v in zip(b["u"], b["bw"]) if u <= .75]
    f = c["wmax"] / max(front)
    fh = c["wmax"] / max(v for u, v in zip(h["u"], h["bw"]) if u <= .75)
    soft = lambda u: 1 + (c["lips"] - 1) * max(0.0, min(1.0, (.32 - u) / .12))
    BW = [[u, v * f * soft(u)] for u, v in zip(b["u"], b["bw"]) if u <= .75] + [[1.0, c["wmax"] * .9]]
    H = [[u, max(.05, (v - c["tip"]) * fh)] for u, v in zip(h["u"], h["ht"]) if u <= .75]
    ref = tab(H, .32)
    HT = [[u, max(v, c["nose"] * ref * (.8 + 1.0 * u) if u < .2 else 0)] for u, v in H] + [[1.0, max(v for _, v in H)]]
    if c.get("fill"):
        for q in BW[:-1]:   # the concave envelope: no pinch and no step
            q[1] = max([q[1]] + [a[1] + (b[1] - a[1]) * (q[0] - a[0]) / (b[0] - a[0]) for a in BW[:-1] for b in BW[:-1] if a[0] < q[0] < b[0]])
    if "ramp" in c:
        h1, u1 = c["ramp"]; h0 = tab(HT, .1)
        HT = [[u, v if u <= .1 else (h0 + (h1 - h0) * (u - .1) / (u1 - .1) if u <= u1 else max(v, h1))] for u, v in HT]
    ratio = lambda u: tab(BW, u) / tab(old["BW"], u)
    PP = [[u, v * ratio(u)] for u, v in old["PP"]]
    zm0 = num["zn"] - .045 * num["L"]; Lm = num["Lm"] * num["L"]
    MW = [[um, v * ratio((num["zn"] - (zm0 - um * Lm)) / num["L"])] for um, v in old["MW"]]
    if "v" in c:
        w0 = tab(MW, .35); sl = math.tan(math.radians(c["v"] / 2)) * num["Lm"]
        MW = [[um, w if um <= .35 else w0 + sl * (min(um, .9) - .35)] for um, w in MW]
    for k, v in (("BW", BW), ("HT", HT), ("PP", PP), ("MW", MW)):
        t = re.sub(r'"%s": \[\[.*?\]\]' % k, lambda m: '"%s": %s' % (k, fmt(v)), t, count=1)
    t = re.sub(r'"zn": [\d.]+', '"zn": %g' % c["zn"], t, count=1); t = re.sub(r'"L": [\d.]+', '"L": %g' % c["L"], t, count=1)
    t = re.sub(r', "skull": "[^"]*"', "", t)
    t = t.replace('"Lm":', '"skull": "%s", "Lm":' % (c["bw"] if c["bw"] == c["ht"] else c["bw"] + " + " + c["ht"]), 1) if '"skull"' not in t else re.sub(r'"skull": "[^"]*"', '"skull": "%s"' % (c["bw"] if c["bw"] == c["ht"] else c["bw"] + " + " + c["ht"]), t)
    s = s[:i] + t + s[j:]
    print("%-9s L %.2f zn %.2f  BW*L at .14: %.2f R  HT*L at .14: %.2f R, at .32: %.2f R" % (name, c["L"], c["zn"], tab(BW, .14) * c["L"], tab(HT, .14) * c["L"], tab(HT, .32) * c["L"]))
p.write_text(s)
