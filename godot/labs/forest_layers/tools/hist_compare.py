#!/usr/bin/env python3
"""Colour/value histogram distance between our captures and the reference frames (references are never committed).
usage: hist_compare.py <evidence dir> <refs dir> <out json> <compare dir>
Distance = 1-D earth mover's distance of the luminance histogram (0..1) + hue histogram L1/2 (16 bins, saturation weighted)."""
import sys, json, glob, os, colorsys
from PIL import Image

def prep(path, crop_top=None):
    im = Image.open(path).convert("RGB")
    if crop_top:
        im = im.crop((0, 0, im.width, int(im.height * crop_top)))
    return im.resize((160, int(160 * im.height / im.width)))

def hists(im):
    lum = [0] * 64
    hue = [0.0] * 16
    px = list(im.getdata())
    for r, g, b in px:
        l = 0.2126 * r + 0.7152 * g + 0.0722 * b
        lum[min(63, int(l / 4))] += 1
        h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
        hue[min(15, int(h * 16))] += s * v
    n = len(px)
    lum = [x / n for x in lum]
    t = sum(hue) or 1.0
    hue = [x / t for x in hue]
    return lum, hue

def emd(a, b):
    c = 0.0
    tot = 0.0
    for x, y in zip(a, b):
        c += x - y
        tot += abs(c)
    return tot / len(a)

def dist(p, q):
    (l1, h1), (l2, h2) = hists(p), hists(q)
    return emd(l1, l2), 0.5 * sum(abs(x - y) for x, y in zip(h1, h2))

def mean(im):
    px = list(im.getdata())
    n = len(px)
    return [round(sum(p[i] for p in px) / n, 1) for i in range(3)]

ev, refs, outj, cmpdir = sys.argv[1:5]
os.makedirs(cmpdir, exist_ok=True)
R = {
    "meadow": (sorted(glob.glob(refs + "/frames/meadow_0[1-6].jpg")), None),
    "air": (sorted(glob.glob(refs + "/frames/fly_*.jpg")), 0.42),      # above the ship and the HUD
    "night": ([refs + "/night-ridge-lisyarus.jpg"], None),
}
res = {}
for look, (rf, crop) in R.items():
    rims = [prep(f, crop) for f in rf]
    for mode in ("layers", "today"):
        for f in sorted(glob.glob("%s/%s_%s_*.jpg" % (ev, look, mode))):
            if "report" in f:
                continue
            ours = prep(f, crop)
            ds = [dist(ours, r) for r in rims]
            best = min(range(len(ds)), key=lambda i: ds[i][0] + ds[i][1])
            key = os.path.basename(f)[:-4]
            res[key] = {"lum_emd": round(ds[best][0], 4), "hue_l1": round(ds[best][1], 4), "closest_ref": os.path.basename(rf[best]),
                        "our_mean_rgb": mean(ours), "ref_mean_rgb": mean(rims[best])}
            a = Image.open(f).convert("RGB").resize((800, 450))
            b = Image.open(rf[best]).convert("RGB")
            b = b.resize((800, int(800 * b.height / b.width)))
            sheet = Image.new("RGB", (1600, max(450, b.height)))
            sheet.paste(a, (0, 0))
            sheet.paste(b, (800, 0))
            sheet.save("%s/%s_vs_ref.jpg" % (cmpdir, key), quality=90)
json.dump(res, open(outj, "w"), indent=1)
for k, v in res.items():
    print(k, v["lum_emd"], v["hue_l1"], v["closest_ref"])
