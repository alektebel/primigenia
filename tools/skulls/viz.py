"""Side / top / front picture of skull pieces for picking cut lines and checking the converter (system python + PIL, no numpy).
  python3 -I tools/skulls/viz.py <debug.json> <out.jpg> [side|top|front|under]
debug.json is written by convert.py --debug: {"name", "meshes": [{"pos", "idx", "color"}], "overlays": [{"pts", "line", "color", "loops"}]}
in the mouth frame (+Z nose, +Y up, X lateral), units of the mouth's r."""
import sys, json, math
from PIL import Image, ImageDraw, ImageFont

AXES = {"side": (2, 1, 0), "top": (2, 0, 1), "front": (0, 1, 2), "under": (2, 0, 1)}   # horizontal, vertical, depth

def render(meshes, view="side", size=1300, pad=40, grid=True, overlays=None, title="", step=.1):
    ah, av, ad = AXES[view]
    hs, vs = [], []
    for m in meshes:
        for p in m["pos"]:
            hs.append(p[ah]); vs.append(p[av])
    for o in overlays or []:
        for p in o.get("pts", []):
            hs.append(p[ah]); vs.append(p[av])
    h0, h1, v0, v1 = min(hs), max(hs), min(vs), max(vs)
    s = (size - 2 * pad) / max(h1 - h0, v1 - v0, 1e-6)
    W = int((h1 - h0) * s + 2 * pad); H = int((v1 - v0) * s + 2 * pad)
    img = Image.new("RGB", (W, H), (38, 40, 46)); d = ImageDraw.Draw(img)
    flip = view == "under"
    def px(h, v):
        y = pad + (v - v0) * s if flip else H - pad - (v - v0) * s
        return (pad + (h - h0) * s, y)
    def P(p):
        return px(p[ah], p[av])
    if grid:
        f = ImageFont.load_default()
        g = math.ceil(h0 / step) * step
        while g <= h1:
            d.line([px(g, v0), px(g, v1)], fill=(64, 66, 74)); d.text(px(g, v0), "%.2f" % g, fill=(150, 150, 160), font=f); g += step
        g = math.ceil(v0 / step) * step
        while g <= v1:
            d.line([px(h0, g), px(h1, g)], fill=(64, 66, 74)); d.text(px(h0, g), "%.2f" % g, fill=(150, 150, 160), font=f); g += step
    tris = []
    for mi, m in enumerate(meshes):
        pos = m["pos"]; idx = m["idx"]
        for t in range(0, len(idx), 3):
            a, b, c = pos[idx[t]], pos[idx[t + 1]], pos[idx[t + 2]]
            depth = (a[ad] + b[ad] + c[ad]) / 3
            u = [b[i] - a[i] for i in range(3)]; w = [c[i] - a[i] for i in range(3)]
            n = [u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]]
            l = math.sqrt(sum(q * q for q in n)) or 1
            lit = .3 + .6 * abs(n[ad]) / l + .1 * abs(n[av]) / l
            tris.append((depth, mi, (P(a), P(b), P(c)), lit))
    tris.sort(key=lambda t: t[0] if not flip else -t[0])
    for depth, mi, pp, lit in tris:
        base = meshes[mi].get("color", (215, 205, 180))
        d.polygon(pp, fill=tuple(int(min(255, c * lit * 1.15)) for c in base))
    for o in overlays or []:
        col = tuple(o.get("color", (255, 80, 80)))
        for p in o.get("pts", []):
            x, y = P(p); d.ellipse([x - 3, y - 3, x + 3, y + 3], outline=col)
        if o.get("line") and o.get("pts"):
            d.line([P(p) for p in o["pts"]], fill=col, width=2)
        for loop in o.get("loops", []):
            d.line([P(p) for p in loop], fill=col, width=1)
    if title:
        d.text((6, 4), title, fill=(255, 235, 150))
    return img

if __name__ == "__main__":
    dbg = json.load(open(sys.argv[1]))
    view = sys.argv[3] if len(sys.argv) > 3 else "side"
    render(dbg["meshes"], view, overlays=dbg.get("overlays", []), title=dbg.get("name", "")).save(sys.argv[2], quality=88)
