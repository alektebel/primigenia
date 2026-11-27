#!/usr/bin/env python3
"""painted-2 palette check: sample a painted-meadow still against the plan's hex colours (CIE76 delta E).

Usage: painted_palette_check.py probe.png [--row Y] [--x light=50 base=200 shade=470]
The probe still comes from `CPORE_PAINT_DEBUG=6 ... painted_stills.gd -- grass=0 cam=probe:-10:10:1.7:-10:4:0:60 spots=probe`: 8 m stripes of the
light-patch albedo, the base albedo and the base in shade, drawn by the real terrain shader, painted light, exposure and tonemap (Linear 1.0).
Targets: light patch #A6DE5E, base #73BE62, shade #427C53 (docs/plans/painted-world.md 4.1). Needs Pillow.
"""
import sys
from PIL import Image

TARGETS = {"light": "#A6DE5E", "base": "#73BE62", "shade": "#427C53"}


def lab(rgb):
    def lin(v):
        v /= 255.0
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
    r, g, b = (lin(v) for v in rgb)
    x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
    y = 0.2126 * r + 0.7152 * g + 0.0722 * b
    z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883
    f = lambda t: t ** (1 / 3) if t > 0.008856 else 7.787 * t + 16 / 116
    fx, fy, fz = f(x), f(y), f(z)
    return (116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz))


def hexrgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def delta_e(a, b):
    return sum((p - q) ** 2 for p, q in zip(lab(a), lab(b))) ** 0.5


def main():
    path = sys.argv[1]
    row = 200
    xs = {"light": 50, "base": None, "shade": 470}
    args = sys.argv[2:]
    i = 0
    while i < len(args):
        if args[i] == "--row":
            row = int(args[i + 1])
            i += 2
        elif args[i] == "--x":
            i += 1
            while i < len(args) and "=" in args[i]:
                k, v = args[i].split("=")
                xs[k] = int(v)
                i += 1
        else:
            i += 1
    im = Image.open(path).convert("RGB")
    ok = True
    for name, hx in TARGETS.items():
        x = xs.get(name)
        if x is None:
            continue
        px = im.getpixel((x, row))
        de = delta_e(px, hexrgb(hx))
        ok = ok and de <= 8.0
        print("%-6s pixel #%02x%02x%02x target %s  dE %.2f %s" % (name, *px, hx, de, "ok" if de <= 8.0 else "OVER 8"))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
