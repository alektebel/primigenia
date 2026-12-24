#!/usr/bin/env python3
"""The three icon candidates of A266.7, drawn from the game's own shapes: the egg's profile (godot/game/island/egg.gd), the colours of the
starter's skin (game/data/starters/e_first.json) and of the interface (ui/palette.gd), and the starter's outline (devtools/tools/icon_shapes.gd).
  python3 tools/ship/icon/make.py <starter-black.png>     writes huevo.svg, cria.svg, nido.svg beside this file, and *-small.svg for 16-32 px
tools/ship/icon.sh makes the sizes."""
import math, os, random, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
SHELL, SHADE, SPECK = "#eadfc4", "#cdb98f", "#5a4026"       # e_first.json cC, its shade, cB
NIGHT, LEAF, STRAW, STRAW2, COPPER, BONE = "#17281f", "#3d5a38", "#ebcb7a", "#a97b3c", "#e09a5f", "#f4ede0"

def profile(y):                                               # egg.gd profile(): unit egg, blunt end up
    s = max(-1.0, min(1.0, y * 2)); return 0.36 * math.sqrt(max(0, 1 - s * s)) * (1 + 0.17 * s) / 1.015

def egg(cx, cy, h, tilt=0):
    pts = [(profile(y), y) for y in (-.5 * math.cos(math.pi * i / 60) for i in range(61))]
    pts += [(-x, y) for x, y in reversed(pts)]
    a = math.radians(tilt)
    return "M" + "L".join("%.1f %.1f" % (cx + h * (x * math.cos(a) + y * math.sin(a)), cy + h * (x * math.sin(a) - y * math.cos(a))) for x, y in pts) + "Z"

def specks(cx, cy, h, n, seed, big):
    r = random.Random(seed); out = []; done = []
    while len(done) < n:
        y = r.uniform(-.42, .46); x = r.uniform(-1, 1) * profile(y) * .86
        if r.random() > .35 + .65 * (y + .5): continue          # the blunt end holds most of the pattern
        s = r.uniform(.45, 1) * big
        if any(math.hypot(x - a, y - b) < (s + c) * 1.25 for a, b, c in done): continue
        done.append((x, y, s))
        out.append('<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" transform="rotate(%d %.1f %.1f)"/>' % (cx + h * x, cy - h * y, h * s, h * s * .72, r.randrange(180), cx + h * x, cy - h * y))
    return "".join(out)

def tile(body, bg=NIGHT, hill=True):
    h = '<path d="M0 196Q128 150 256 196V256H0Z" fill="%s"/>' % LEAF if hill else ""
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256"><clipPath id="t"><rect width="256" height="256" rx="52"/></clipPath>'
            '<g clip-path="url(#t)"><rect width="256" height="256" fill="%s"/>%s%s</g></svg>\n' % (bg, h, body))

def egg_body(cx, cy, h, n, seed, big, tilt=0, k="e"):
    d = egg(cx, cy, h)
    return ('<g transform="rotate(%d %.1f %.1f)"><clipPath id="%s"><path d="%s"/></clipPath><path d="%s" fill="%s"/><g clip-path="url(#%s)"><path d="%s" fill="%s" fill-rule="evenodd"/><g fill="%s">%s</g></g></g>'
            % (tilt, cx, cy, k, d, d, SHELL, k, "M0 0H256V256H0Z" + egg(cx - h * .07, cy - h * .05, h * .98), SHADE, SPECK, specks(cx, cy, h, n, seed, big)))

def straw(seed, n, front):
    r = random.Random(seed); out = []
    for i in range(n):                                        # twigs along the rim of a bowl
        t = r.uniform(-1, 1); x = 128 + 104 * t; y = (178 if front else 160) + 26 * (1 - t * t) * (1 if front else -.5) + r.uniform(-6, 20 if front else 6)
        l = r.uniform(34, 62); a = math.radians(r.uniform(-24, 24) - 26 * t)
        out.append('<path d="M%.0f %.0fL%.0f %.0f" stroke="%s"/>' % (x - l * math.cos(a), y + l * math.sin(a), x + l * math.cos(a), y - l * math.sin(a), r.choice([STRAW, STRAW, "#d2a95b", STRAW2])))
    return '<g stroke-width="7" stroke-linecap="round">%s</g>' % "".join(out)

def outline(png):
    with tempfile.TemporaryDirectory() as t:                  # the outline as rows of the alpha channel: contour by marching, then thinned
        p = os.path.join(t, "a.gray"); subprocess.run(["magick", png, "-alpha", "extract", "-depth", "8", "gray:" + p], check=True)
        d = open(p, "rb").read()
    w = 1024; on = lambda x, y: 0 <= x < w and 0 <= y < w and d[y * w + x] > 127
    start = next((x, y) for y in range(w) for x in range(w) if on(x, y))
    dirs = [(1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1)]
    path = [start]; k = 6; p = start
    while True:
        for i in range(8):
            j = (k + 5 + i) % 8 if len(path) > 1 else i
            q = (p[0] + dirs[j][0], p[1] + dirs[j][1])
            if on(*q): break
        p = q; k = j
        if p == start or len(path) > 20000: break
        path.append(p)
    return path[::3]

def main():
    write = lambda n, s: open(os.path.join(HERE, n + ".svg"), "w").write(s)
    write("huevo", tile(egg_body(128, 128, 196, 26, 5, .058, 14)))
    write("huevo-small", tile(egg_body(128, 128, 226, 7, 8, .1, 14)))
    write("nido", tile(straw(3, 26, False) + egg_body(128, 118, 158, 18, 5, .06, 8) + '<path d="M22 172Q128 214 234 172Q224 244 128 246Q32 244 22 172Z" fill="%s"/>' % STRAW2 + straw(9, 54, True)))
    write("nido-small", tile(egg_body(128, 108, 184, 6, 8, .1, 8) + '<path d="M10 150Q128 196 246 150Q236 244 128 246Q20 244 10 150Z" fill="%s"/><g fill="none" stroke="%s" stroke-width="16" stroke-linecap="round"><path d="M30 176Q128 216 226 176M52 212Q128 236 204 212"/></g>' % (STRAW, STRAW2), hill=False))
    pts = outline(sys.argv[1]); xs = [p[0] for p in pts]; ys = [p[1] for p in pts]
    def fit(width, cx, foot):
        k = width / (max(xs) - min(xs)); mx = (max(xs) + min(xs)) / 2
        return "M" + "L".join("%.1f %.1f" % (cx + (x - mx) * k, foot + (y - max(ys)) * k) for x, y in pts) + "Z"
    sun = '<circle cx="150" cy="104" r="%d" fill="%s"/>'
    write("cria", tile(sun % (70, COPPER) + '<path d="M0 196Q128 172 256 196V256H0Z" fill="%s"/><path d="%s" fill="%s" stroke="%s" stroke-width="3" stroke-linejoin="round"/>' % (LEAF, fit(206, 128, 206), BONE, BONE), hill=False))
    write("cria-small", tile('<path d="%s" fill="%s" stroke="%s" stroke-width="9" stroke-linejoin="round"/>' % (fit(226, 128, 214), BONE, BONE), bg="#8a4f2c", hill=False))

main()
