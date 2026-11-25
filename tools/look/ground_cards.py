#!/usr/bin/env python3
"""Ground cards (docs/briefs/ground-cards.md, A125). Prepares a SCRATCH copy of the Godot project, runs the captures, measures, builds sheets.

  python3 tools/look/ground_cards.py prep  <scratch dir>        copy godot/ there; palette constants become global shader uniforms; debug mode 20 (class masks)
  python3 tools/look/ground_cards.py sites <scratch dir>        run the site finder  (writes <scratch>/out/sites.json)
  python3 tools/look/ground_cards.py shoot <scratch dir> <version> [lights] [biomes] [masks]
  python3 tools/look/ground_cards.py measure <scratch dir> <version> ...

The shipped shaders are never edited: all patches are applied to the copy. Software GL only (AGENTS.md machine rules).
"""
import json, os, re, shutil, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
GODOT = shutil.which("godot") or "godot"
# palette constants that become global uniforms in the scratch copy: name -> (file, today's linear value)
CONSTS = ["G0", "G1", "R0", "R1", "R2", "SCREE", "SNOW", "SAND", "VOLCANIC_R0", "VOLCANIC_R1", "PH_SOIL_PAL"]
FILES = {"land.gdshaderinc": CONSTS[:-1], "rock_photo.gdshaderinc": ["PH_SOIL_PAL"]}


def read_today():
    out = {}
    for fn, names in FILES.items():
        t = open(os.path.join(ROOT, "godot/game/shaders", fn)).read()
        for n in names:
            m = re.search(r"const vec3 %s = vec3\(([^)]*)\);" % n, t)
            out[n] = [float(x) for x in m.group(1).split(",")]
    return out


def prep(scratch):
    proj = os.path.join(scratch, "proj")
    if os.path.exists(proj):
        shutil.rmtree(proj)
    shutil.copytree(os.path.join(ROOT, "godot"), proj, ignore=shutil.ignore_patterns(".godot"))
    today = read_today()
    for fn, names in FILES.items():
        p = os.path.join(proj, "game/shaders", fn)
        t = open(p).read()
        for n in names:
            t, k = re.subn(r"const vec3 %s = vec3\([^)]*\);" % n, "global uniform vec3 %s;" % n, t)
            assert k == 1, n
        open(p, "w").write(t)
    # debug mode 20: one-hot class colour in EMISSION (rock 1,0,0 / scree 1,1,0 / soil 0,1,0 / meadow 0,0,1 / sand 0,1,1 / snow 1,0,1)
    p = os.path.join(proj, "game/shaders/terrain_body.gdshaderinc")
    t = open(p).read()
    assert "if (rock_debug > 0) {" in t
    t = t.replace("if (rock_debug > 0) {", "if (rock_debug > 0 && rock_debug != 20) {", 1)
    anchor = "ALBEDO = scene_out(land, wp, CAMERA_POSITION_WORLD);"
    assert t.count(anchor) == 1
    cls = """
		if (rock_debug == 20) {
			float gk = 1.0 - sb.g;
			float sc[6] = float[6]((w_rock + w[3]) * gk, w[2] * gk, w_soil * gk, max(w_meadow, sb.g), w[4] * gk, w[5] * gk);
			vec3 cc[6] = vec3[6](vec3(1.0, 0.0, 0.0), vec3(1.0, 1.0, 0.0), vec3(0.0, 1.0, 0.0), vec3(0.0, 0.0, 1.0), vec3(0.0, 1.0, 1.0), vec3(1.0, 0.0, 1.0));
			int bi = 0;
			for (int q = 1; q < 6; q++) {
				if (sc[q] > sc[bi]) { bi = q; }
			}
			ALBEDO = vec3(0.0);
			EMISSION = cc[bi];
		}"""
    t = t.replace(anchor, anchor + cls, 1)
    open(p, "w").write(t)
    # project.godot: shader globals with today's values
    p = os.path.join(proj, "project.godot")
    t = open(p).read()
    add = "".join('%s={\n"type": "vec3",\n"value": Vector3(%s, %s, %s)\n}\n' % (n, *today[n]) for n in CONSTS)
    t = t.replace("[shader_globals]\n\n", "[shader_globals]\n\n" + add, 1)
    open(p, "w").write(t)
    os.makedirs(os.path.join(proj, "bin"), exist_ok=True)
    src = os.path.join(ROOT, "godot/bin/libcpore.linux.template_debug.x86_64.so")
    shutil.copy(src, os.path.join(proj, "bin"))
    json.dump(today, open(os.path.join(scratch, "today.json"), "w"), indent=1)
    print("prepared", proj)


def godot(scratch, args, timeout):
    proj = os.path.join(scratch, "proj")
    env = dict(os.environ, LIBGL_ALWAYS_SOFTWARE="1")
    cmd = ["nice", "-n", "19", "timeout", str(timeout), "xvfb-run", "-a", "-s", "-screen 0 1280x720x24", GODOT, "--audio-driver", "Dummy", "--rendering-driver", "opengl3",
           "--fixed-fps", "30", "--resolution", "1280x720", "--path", proj, "--script", "res://game/tests/ground_cards_shots.gd", "--"] + args
    print(" ".join(cmd))
    return subprocess.call(cmd, env=env)


if __name__ == "__main__":
    cmd, scratch = sys.argv[1], os.path.abspath(sys.argv[2])
    if cmd == "prep":
        prep(scratch)
    elif cmd == "sites":
        sys.exit(godot(scratch, ["mode=sites", "out=" + os.path.join(scratch, "out")] + sys.argv[3:], 1500))
    elif cmd == "shoot":
        version = sys.argv[3]
        extra = sys.argv[4:]
        a = ["mode=shoot", "out=" + os.path.join(scratch, "out"), "version=" + version, "palettes=" + os.path.join(scratch, "palettes_%s.json" % version)]
        for k, v in zip(["lights", "biomes", "masks"], extra):
            if v:
                a.append("%s=%s" % (k, v))
        sys.exit(godot(scratch, a, 3300))


# ---------------------------------------------------------------- measurement and sheets (no Godot) ----
def srgb_to_lin(c):
    c = c / 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def lin_to_srgb(v):
    v = max(0.0, min(1.0, v))
    return 255.0 * (12.92 * v if v <= 0.0031308 else 1.055 * v ** (1 / 2.4) - 0.055)


def rgb_to_lab(rgb):
    """sRGB 0..255 -> CIE Lab (D65, 2 degree)."""
    r, g, b = [srgb_to_lin(x) for x in rgb]
    X = 0.4124564 * r + 0.3575761 * g + 0.1804375 * b
    Y = 0.2126729 * r + 0.7151522 * g + 0.0721750 * b
    Z = 0.0193339 * r + 0.1191920 * g + 0.9503041 * b
    def f(t):
        return t ** (1 / 3) if t > 216 / 24389 else (24389 / 27 * t + 16) / 116
    fx, fy, fz = f(X / 0.95047), f(Y), f(Z / 1.08883)
    return [116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz)]


def lab_to_rgb(lab):
    L, a, b = lab
    fy = (L + 16) / 116
    fx, fz = fy + a / 500, fy - b / 200
    def finv(t):
        return t ** 3 if t ** 3 > 216 / 24389 else (116 * t - 16) / (24389 / 27)
    X, Y, Z = 0.95047 * finv(fx), finv(fy), 1.08883 * finv(fz)
    r = 3.2404542 * X - 1.5371385 * Y - 0.4985314 * Z
    g = -0.9692660 * X + 1.8760108 * Y + 0.0415560 * Z
    bb = 0.0556434 * X - 0.2040259 * Y + 1.0572252 * Z
    return [lin_to_srgb(v) for v in (r, g, bb)]


def de76(a, b):
    return sum((x - y) ** 2 for x, y in zip(a, b)) ** 0.5


def de2000(l1, l2):
    import math
    L1, a1, b1 = l1
    L2, a2, b2 = l2
    C1, C2 = math.hypot(a1, b1), math.hypot(a2, b2)
    Cm = (C1 + C2) / 2
    G = 0.5 * (1 - math.sqrt(Cm ** 7 / (Cm ** 7 + 25 ** 7)))
    a1p, a2p = (1 + G) * a1, (1 + G) * a2
    C1p, C2p = math.hypot(a1p, b1), math.hypot(a2p, b2)
    h1p = math.degrees(math.atan2(b1, a1p)) % 360
    h2p = math.degrees(math.atan2(b2, a2p)) % 360
    dLp, dCp = L2 - L1, C2p - C1p
    if C1p * C2p == 0:
        dhp = 0
    else:
        dhp = h2p - h1p
        dhp += -360 if dhp > 180 else (360 if dhp < -180 else 0)
    dHp = 2 * math.sqrt(C1p * C2p) * math.sin(math.radians(dhp / 2))
    Lpm, Cpm = (L1 + L2) / 2, (C1p + C2p) / 2
    if C1p * C2p == 0:
        hpm = h1p + h2p
    elif abs(h1p - h2p) <= 180:
        hpm = (h1p + h2p) / 2
    else:
        hpm = (h1p + h2p + 360) / 2 if h1p + h2p < 360 else (h1p + h2p - 360) / 2
    T = 1 - 0.17 * math.cos(math.radians(hpm - 30)) + 0.24 * math.cos(math.radians(2 * hpm)) + 0.32 * math.cos(math.radians(3 * hpm + 6)) - 0.20 * math.cos(math.radians(4 * hpm - 63))
    dth = 30 * math.exp(-(((hpm - 275) / 25) ** 2))
    Rc = 2 * math.sqrt(Cpm ** 7 / (Cpm ** 7 + 25 ** 7))
    Sl = 1 + 0.015 * (Lpm - 50) ** 2 / math.sqrt(20 + (Lpm - 50) ** 2)
    Sc, Sh = 1 + 0.045 * Cpm, 1 + 0.015 * Cpm * T
    Rt = -math.sin(math.radians(2 * dth)) * Rc
    return math.sqrt((dLp / Sl) ** 2 + (dCp / Sc) ** 2 + (dHp / Sh) ** 2 + Rt * (dCp / Sc) * (dHp / Sh))


# Machado, Oliveira, Fernandes 2009 (IEEE TVCG 15(6)), severity 1.0, applied to LINEAR RGB (the authors' page, inf.ufrgs.br/~oliveira/pubs_files/CVD_Simulation)
CVD = {
    "protan": [[0.152286, 1.052583, -0.204868], [0.114503, 0.786281, 0.099216], [-0.003882, -0.048116, 1.051998]],
    "deutan": [[0.367322, 0.860646, -0.227968], [0.280085, 0.672501, 0.047413], [-0.011820, 0.042940, 0.968881]],
}


def cvd(rgb, kind):
    lin = [srgb_to_lin(x) for x in rgb]
    m = CVD[kind]
    return [lin_to_srgb(sum(m[i][j] * lin[j] for j in range(3))) for i in range(3)]


def hex_to_rgb(h):
    h = h.lstrip("#")
    return [int(h[i:i + 2], 16) for i in (0, 2, 4)]


def rgb_to_hex(rgb):
    return "#%02x%02x%02x" % tuple(int(round(max(0, min(255, v)))) for v in rgb)


def const_to_srgb(v):
    """A shader palette constant (linear scene colour) as the sRGB colour it reads as (0..255)."""
    return [lin_to_srgb(x) for x in v]


# what the one-hot class colours of debug mode 20 read as in the mask frame (the tone map and the light() leak lift the off channels a little; measured on the Star massif sites)
CENTROIDS = {"rock": (235, 10, 10), "scree": (235, 225, 100), "soil": (140, 230, 75), "meadow": (10, 10, 230), "sand": (140, 230, 230), "snow": (235, 35, 230)}
CLASSES = {"rock": (1, 0, 0), "scree": (1, 1, 0), "soil": (0, 1, 0), "meadow": (0, 0, 1), "sand": (0, 1, 1), "snow": (1, 0, 1)}


def class_means(ground_jpg, mask_png):
    """Mean sRGB / Lab per material class (pixels where the mask pass drew a one-hot class), and pixel shares."""
    from PIL import Image
    im = Image.open(ground_jpg).convert("RGB")
    mk = Image.open(mask_png).convert("RGB")
    W, H = im.size
    ip, mp = im.load(), mk.load()
    acc = {k: [0, 0.0, 0.0, 0.0] for k in CLASSES}
    for y in range(0, H, 2):
        for x in range(0, W, 2):
            m = mp[x, y]
            best, bd = None, 70.0 ** 2
            for k, c in CENTROIDS.items():
                dd = (m[0] - c[0]) ** 2 + (m[1] - c[1]) ** 2 + (m[2] - c[2]) ** 2
                if dd < bd:
                    best, bd = k, dd
            if best is not None:
                a = acc[best]
                p = ip[x, y]
                a[0] += 1
                a[1] += p[0]
                a[2] += p[1]
                a[3] += p[2]
    out = {}
    tot = (W // 2) * (H // 2)
    for k, a in acc.items():
        if a[0] >= 0.004 * tot:
            rgb = [a[1] / a[0], a[2] / a[0], a[3] / a[0]]
            out[k] = {"share": round(a[0] / tot, 4), "rgb": [round(v, 1) for v in rgb], "hex": rgb_to_hex(rgb), "lab": [round(v, 1) for v in rgb_to_lab(rgb)]}
    return out


def dist_metric(fg_jpg, bg_jpg, centre):
    """tools/look/score.py dist_contrast on a pair (creature shown / hidden): mask = pixels that change by > 12 (sum of RGB) in a 160 px box
    around the creature; contrast = |mean L creature - mean L of the 31 px ring around it| / 255."""
    from PIL import Image, ImageChops, ImageFilter
    a = Image.open(fg_jpg).convert("RGB")
    b = Image.open(bg_jpg).convert("RGB")
    W, H = a.size
    cx, cy = int(centre[0]), int(centre[1])
    box = (max(0, cx - 80), max(0, cy - 80), min(W, cx + 80), min(H, cy + 80))
    d = ImageChops.difference(a, b)
    s = ImageChops.add(ImageChops.add(d.getchannel(0), d.getchannel(1)), d.getchannel(2))
    m = s.point(lambda v: 255 if v > 12 else 0)
    box_mask = Image.new("L", (W, H), 0)
    box_mask.paste(m.crop(box), box[:2])
    lum = a.convert("L")
    mk = box_mask
    ring = ImageChops.subtract(mk.filter(ImageFilter.MaxFilter(31)).filter(ImageFilter.MaxFilter(31)), mk.filter(ImageFilter.MaxFilter(7)))
    hc, hr = lum.histogram(mask=mk), lum.histogram(mask=ring)
    nc, nr = sum(hc), sum(hr)
    if nc < 50 or nr < 50:
        return None
    mc = sum(i * c for i, c in enumerate(hc)) / nc
    mr = sum(i * c for i, c in enumerate(hr)) / nr
    return round(abs(mc - mr) / 255, 4)


GROUND = ["soil", "meadow", "scree", "sand", "snow"]


def measure(out, version, masks_from="out"):
    """Per biome and light: class means (Lab), rock-vs-ground contrast (dE76, dE2000, dL, also under deutan / protan) and dist_contrast."""
    res = {}
    for jf in sorted(os.listdir(out)):
        if not jf.startswith(version + "_") or not jf.endswith(".json"):
            continue
        biome = jf[len(version) + 1:-5]
        meta = json.load(open(os.path.join(out, jf)))
        mask = os.path.join(out, biome + "_mask.png")
        res[biome] = {}
        for light in ["noon", "dusk", "overcast"]:
            pre = os.path.join(out, "%s_%s_%s" % (version, biome, light))
            if not os.path.exists(pre + "_ground.jpg"):
                continue
            cm = class_means(pre + "_ground.jpg", mask)
            r = {"classes": cm}
            if "rock" in cm:
                others = [k for k in GROUND if k in cm]
                if others:
                    g = max(others, key=lambda k: cm[k]["share"])
                    a, b = cm["rock"]["lab"], cm[g]["lab"]
                    r["pair"] = {"rock_vs": g, "dE76": round(de76(a, b), 1), "dE2000": round(de2000(a, b), 1), "dL": round(abs(a[0] - b[0]), 1)}
                    for kind in CVD:
                        ca = rgb_to_lab(cvd(cm["rock"]["rgb"], kind))
                        cb = rgb_to_lab(cvd(cm[g]["rgb"], kind))
                        r["pair"]["dE2000_" + kind] = round(de2000(ca, cb), 1)
                if "soil" in cm and "rock" in cm:
                    a, b = cm["rock"]["lab"], cm["soil"]["lab"]
                    r["rock_soil"] = {"dE76": round(de76(a, b), 1), "dE2000": round(de2000(a, b), 1), "dL": round(abs(a[0] - b[0]), 1)}
            r["dist_contrast"] = dist_metric(pre + "_dist.jpg", pre + "_distbg.jpg", meta["creature_px"]) if os.path.exists(pre + "_distbg.jpg") else None
            r["dist_contrast_ground"] = dist_metric(pre + "_gdist.jpg", pre + "_gdistbg.jpg", meta["creature_px"]) if os.path.exists(pre + "_gdistbg.jpg") else None
            res[biome][light] = r
    return res


if __name__ == "__main__" and sys.argv[1] == "measure":
    scratch = os.path.abspath(sys.argv[2])
    out = os.path.join(scratch, "out")
    r = measure(out, sys.argv[3])
    json.dump(r, open(os.path.join(scratch, "measure_%s.json" % sys.argv[3]), "w"), indent=1)
    for b, ls in r.items():
        for l, v in ls.items():
            print(b, l, {k: v[k] for k in ("pair", "rock_soil", "dist_contrast", "dist_contrast_ground") if k in v}, {c: (x["share"], x["hex"]) for c, x in v["classes"].items()})


# ---------------------------------------------------------------- palettes: today / one step / two steps ----
# One step of "a step bolder than realistic" (A125), in CIE Lab on the realistic reference colour, per slot:
#   chroma x (1 + 0.25 s); lightness: rock +3 s, accent +2 s, shade -2 s, soil -3 s (so rock reads off soil and shade off rock), cover as is.
# s = 1 is "one step" (the recommendation), s = 2 is "two steps". Starting values; the tracker test checks them by eye.
DL = {"rock": 3.0, "accent": 2.0, "shade": -2.0, "soil": -3.0, "cover": 0.0, "snow": 0.0, "wet": -1.0}
SLOTS = ["soil", "rock", "shade", "cover", "accent"]


def stretch(hexv, slot, s):
    L, a, b = rgb_to_lab(hex_to_rgb(hexv))
    k = 1 + 0.25 * s
    L = max(6.0, min(97.0, L + DL.get(slot, 0.0) * s))
    return rgb_to_hex(lab_to_rgb([L, a * k, b * k]))


def card(spec, biome, s):
    """The slot -> hex card of a biome at s steps (s = 0 is the realistic reference)."""
    return {k: (stretch(v, k, s) if s else v) for k, v in spec[biome].items() if not k.startswith("_")}


def palette_consts(c, biome, today):
    """The shader constants (linear) one biome's card sets: soil, rock (R1), shade (R0), strata R2, talus SCREE, sand, cover G1/G0, SNOW."""
    lin = lambda h: [srgb_to_lin(x) for x in hex_to_rgb(h)]
    mixlab = lambda h1, h2, t: rgb_to_hex(lab_to_rgb([(1 - t) * p + t * q for p, q in zip(rgb_to_lab(hex_to_rgb(h1)), rgb_to_lab(hex_to_rgb(h2)))]))
    g = rgb_to_lab(hex_to_rgb(c["cover"]))
    g0 = rgb_to_hex(lab_to_rgb([g[0] - 10.4, g[1], g[2]]))   # today's G0 is 10.4 L darker than G1
    p = {
        "PH_SOIL_PAL": lin(c["soil"]), "R1": lin(c["rock"]), "R0": lin(c["shade"]),
        "R2": lin(c.get("strata", mixlab(c["rock"], c["soil"], 0.5))),
        "SCREE": lin(c["accent"]), "SAND": lin(c.get("sand", c["accent"])),
        "G1": lin(c["cover"]), "G0": lin(g0),
    }
    if biome == "tundra":
        p["SNOW"] = lin(c["cover"])      # G1 puts snow on the biome map (plan section 8, G1): on the tundra the altitude rule's snow is tundra ground
    elif "snow" in c:
        p["SNOW"] = lin(c["snow"])
    return p


def make_palettes(scratch, version):
    spec = json.load(open(os.path.join(HERE, "ground_cards_palettes.json")))
    sites = json.load(open(os.path.join(scratch, "out", "sites.json")))
    s = {"today": 0, "real": 0, "one": 1, "two": 2}[version]
    out = {}
    for key in sites:
        biome = key.replace("_rock", "")
        out[key] = {} if version == "today" else palette_consts(card(spec, biome, s), biome, None)
    json.dump(out, open(os.path.join(scratch, "palettes_%s.json" % version), "w"), indent=1)
    return out


if __name__ == "__main__" and sys.argv[1] == "palettes":
    make_palettes(os.path.abspath(sys.argv[2]), sys.argv[3])


# ---------------------------------------------------------------- sheets ----
def _font(size):
    from PIL import ImageFont
    for p in ("/usr/share/fonts/TTF/DejaVuSans.ttf", "/usr/share/fonts/dejavu/DejaVuSans.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"):
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def site_sheet(out, key, dest, spec):
    """One biome site: columns today / one step / two steps; rows: game camera noon, terrain only noon, terrain only dusk, terrain only overcast; card swatches under each column."""
    from PIL import Image, ImageDraw
    vers = [("today", "today"), ("one", "one step (recommended)"), ("two", "two steps")]
    rows = [("noon", "chase", "game camera, noon"), ("noon", "ground", "terrain only, noon"), ("dusk", "ground", "terrain only, dusk"), ("overcast", "ground", "terrain only, overcast")]
    tw, th = 480, 270
    pad, head, left = 6, 34, 150
    W = left + 3 * (tw + pad)
    H = head + len(rows) * (th + pad) + 78
    sh = Image.new("RGB", (W, H), (18, 18, 20))
    d = ImageDraw.Draw(sh)
    d.text((8, 6), "ground card: %s (A125)  |  Star massif, medium tier, software GL, same camera and light in every column" % key, fill=(235, 235, 235), font=_font(14))
    for ci, (v, lab) in enumerate(vers):
        x = left + ci * (tw + pad)
        d.text((x + 4, head - 18), lab, fill=(255, 214, 120), font=_font(13))
        for ri, (light, kind, rl) in enumerate(rows):
            p = os.path.join(out, "%s_%s_%s_%s.jpg" % (v, key, light, kind))
            if os.path.exists(p):
                sh.paste(Image.open(p).convert("RGB").resize((tw, th), Image.LANCZOS), (x, head + ri * (th + pad)))
            if ci == 0:
                d.text((6, head + ri * (th + pad) + th // 2 - 8), rl, fill=(200, 200, 200), font=_font(12))
    biome = key.replace("_rock", "")
    for ci, (v, lab) in enumerate(vers):
        x = left + ci * (tw + pad)
        y = head + len(rows) * (th + pad) + 4
        if v == "today":
            t = read_today()
            cols = [("soil", t["PH_SOIL_PAL"]), ("rock", t["R1"]), ("shade", t["R0"]), ("cover", t["G1"]), ("accent", t["SCREE"])]
            hexes = [(n, rgb_to_hex(const_to_srgb(c))) for n, c in cols]
        else:
            c = card(spec, biome, {"one": 1, "two": 2}[v])
            hexes = [(n, c[n]) for n in SLOTS]
        sw = tw // 5
        for i, (n, hx) in enumerate(hexes):
            d.rectangle([x + i * sw, y, x + (i + 1) * sw - 3, y + 40], fill=tuple(hex_to_rgb(hx)))
            d.text((x + i * sw + 2, y + 44), "%s %s" % (n, hx), fill=(210, 210, 210), font=_font(10))
    sh.save(dest, quality=88)


def overview(out, dest, keys):
    from PIL import Image, ImageDraw
    tw, th = 300, 169
    left, head = 120, 40
    W = left + 3 * (tw + 4)
    H = head + len(keys) * (th + 4)
    sh = Image.new("RGB", (W, H), (18, 18, 20))
    d = ImageDraw.Draw(sh)
    d.text((8, 6), "ground cards overview: game camera at noon; today | one step (recommended) | two steps", fill=(235, 235, 235), font=_font(13))
    for ci, t in enumerate(["today", "one step", "two steps"]):
        d.text((left + ci * (tw + 4) + 4, 24), t, fill=(255, 214, 120), font=_font(12))
    for ri, k in enumerate(keys):
        d.text((6, head + ri * (th + 4) + th // 2 - 8), k, fill=(200, 200, 200), font=_font(12))
        for ci, v in enumerate(["today", "one", "two"]):
            p = os.path.join(out, "%s_%s_noon_chase.jpg" % (v, k))
            if os.path.exists(p):
                sh.paste(Image.open(p).convert("RGB").resize((tw, th), Image.LANCZOS), (left + ci * (tw + 4), head + ri * (th + 4)))
    sh.save(dest, quality=88)


if __name__ == "__main__" and sys.argv[1] == "sheets":
    scratch = os.path.abspath(sys.argv[2])
    out = os.path.join(scratch, "out")
    dest = os.path.join(ROOT, "docs/evidence/ground-cards")
    os.makedirs(dest, exist_ok=True)
    spec = json.load(open(os.path.join(HERE, "ground_cards_palettes.json")))
    keys = [k for k in json.load(open(os.path.join(out, "sites.json"))) if os.path.exists(os.path.join(out, "one_%s_noon_chase.jpg" % k))]
    for k in keys:
        site_sheet(out, k, os.path.join(dest, "sheet_%s.jpg" % k), spec)
    overview(out, os.path.join(dest, "overview.jpg"), keys)
    print("sheets", keys)


# ---------------------------------------------------------------- tables for docs/plans/ground-cards.md ----
def tables(scratch):
    spec = json.load(open(os.path.join(HERE, "ground_cards_palettes.json")))
    t = read_today()
    today_slots = {"soil": t["PH_SOIL_PAL"], "rock": t["R1"], "shade": t["R0"], "cover": t["G1"], "accent": t["SCREE"]}
    L = ["| slot | today (shader constant) | real reference | ONE STEP (card) | two steps |", "|---|---|---|---|---|"]
    out = []
    for b in spec:
        if b.startswith("_"):
            continue
        out.append("#### %s" % b)
        out += L
        c0, c1, c2 = card(spec, b, 0), card(spec, b, 1), card(spec, b, 2)
        for s in SLOTS + [k for k in spec[b] if k not in SLOTS]:
            fm = lambda h: "`%s` L%.0f a%.0f b%.0f" % ((h,) + tuple(rgb_to_lab(hex_to_rgb(h))))
            today = fm(rgb_to_hex(const_to_srgb(today_slots[s]))) if s in today_slots else "-"
            out.append("| %s | %s | %s | %s | %s |" % (s, today, fm(c0[s]), fm(c1[s]), fm(c2[s])))
        out.append("")
    return "\n".join(out)


def contrast_table(scratch):
    rows = ["| site | light | version | rock vs | dE2000 | dL | dE2000 deutan | dE2000 protan | rock vs soil dE2000 | dist_contrast (scene) | dist_contrast (terrain only) |", "|---|---|---|---|---|---|---|---|---|---|---|"]
    for v in ["today", "one", "two"]:
        p = os.path.join(scratch, "measure_%s.json" % v)
        if not os.path.exists(p):
            continue
        m = json.load(open(p))
        for site, ls in m.items():
            for light, r in ls.items():
                pr = r.get("pair", {})
                rows.append("| %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s |" % (site, light, v, pr.get("rock_vs", "-"), pr.get("dE2000", "-"), pr.get("dL", "-"), pr.get("dE2000_deutan", "-"),
                            pr.get("dE2000_protan", "-"), r.get("rock_soil", {}).get("dE2000", "-"), r.get("dist_contrast"), r.get("dist_contrast_ground")))
    return "\n".join(rows)


if __name__ == "__main__" and sys.argv[1] == "tables":
    print(tables(os.path.abspath(sys.argv[2])))
    print(contrast_table(os.path.abspath(sys.argv[2])))
