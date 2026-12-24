"""Measure a mandible: dimensionless numbers (ratios, angles) from a real scan or from our own generated jaw.

Runs inside Blender (numpy only, no other modules):
  blender -b --python-use-system-env -P tools/eval/measure_jaw.py -- measure SPECIMENS.json OUT.json REFS_DIR [TILES_DIR] [--only id,id]
  blender -b --python-use-system-env -P tools/eval/measure_jaw.py -- ours DUMP.json OUT.json [TILES_DIR]
  blender -b --python-use-system-env -P tools/eval/measure_jaw.py -- explore FILE.glb      (lists welded components, to choose a selection)
`measure` imports each glb (the path comes from the arguments; files are untrusted data and are only read), selects the mandible
(by object, by component, by crop box, or by a random-walker split of a closed-jaw skull), puts it in a canonical frame and measures it.
`ours` reads a jaw dump from godot/creature/tools/look_probe.gd (jaw-local vertices, +z forward, +y up) and runs the SAME measuring code.
Only numbers leave the scan: nothing derived from the mesh is written except the numbers and small landmark plots (tiles).

Canonical frame: x toward the chin, z up, y lateral (mirror plane y = 0); the mandibular base line (lower border of the body) is levelled.
u = distance from the chin / length, 0 at the chin, 1 at the back end of the mandible. Teeth are NOT removed: depths run to the tooth-row line,
the top profile with narrow spikes (teeth narrower than 8 % of the length) removed by a morphological opening. The same is done to our mesh
(teeth included in the dump), so real and generated jaws are measured the same way.
"""
import sys, json, math, os
import numpy as np

# ------------------------------------------------------------------ loading

def load_glb(path):
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    bpy.context.view_layer.update()
    out = []
    for o in bpy.context.scene.objects:
        if o.type != 'MESH':
            continue
        me = o.data
        mw = np.array(o.matrix_world)
        co = np.empty(len(me.vertices) * 3)
        me.vertices.foreach_get("co", co)
        co = co.reshape(-1, 3) @ mw[:3, :3].T + mw[:3, 3]
        me.calc_loop_triangles()
        t = np.empty(len(me.loop_triangles) * 3, dtype=np.int64)
        me.loop_triangles.foreach_get("vertices", t)
        out.append((o.name, co, t.reshape(-1, 3)))
    return out


def weld(V, F, tol=2e-5):
    sz = (V.max(0) - V.min(0)).max()
    q = np.round((V - V.min(0)) / (sz * tol)).astype(np.int64)
    _, first, inv = np.unique(q, axis=0, return_index=True, return_inverse=True)
    inv = inv.ravel()
    W = V[first]
    F2 = inv[F]
    keep = (F2[:, 0] != F2[:, 1]) & (F2[:, 1] != F2[:, 2]) & (F2[:, 0] != F2[:, 2])
    return W, F2[keep]


def edges_of(F):
    return np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]])


def components(nv, F):
    e = edges_of(F)
    lab = np.arange(nv)
    while True:
        m = np.minimum(lab[e[:, 0]], lab[e[:, 1]])
        new = lab.copy()
        np.minimum.at(new, e[:, 0], m)
        np.minimum.at(new, e[:, 1], m)
        new = new[new]
        if (new == lab).all():
            break
        lab = new
    _, l2 = np.unique(lab, return_inverse=True)
    return l2


def submesh(V, F, mask):
    idx = -np.ones(len(V), dtype=np.int64)
    idx[mask] = np.arange(mask.sum())
    fm = mask[F].all(1)
    return V[mask], idx[F[fm]]


# ------------------------------------------------------------------ canonical frame

def densify(V, F, n=80000, seed=7):
    """Vertices plus area-weighted random points on the triangles, up to n points (low-poly meshes have too few vertices for a silhouette)."""
    if len(V) >= n or len(F) == 0:
        return V
    rng = np.random.default_rng(seed)
    a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
    area = np.linalg.norm(np.cross(b - a, c - a), axis=1)
    k = rng.choice(len(F), size=n - len(V), p=area / area.sum())
    r1, r2 = rng.random(len(k)), rng.random(len(k))
    f = r1 + r2 > 1
    r1[f], r2[f] = 1 - r1[f], 1 - r2[f]
    pts = a[k] + (b[k] - a[k]) * r1[:, None] + (c[k] - a[k]) * r2[:, None]
    return np.concatenate([V, pts])


def unit(v):
    return v / np.linalg.norm(v)


def make_frame(V, fwd, up, flipped=False):
    """Rows = x (forward), y (lateral), z (up). The lateral axis is snapped to the nearest principal axis (mirror normal of a symmetric object)."""
    fwd, up = unit(np.array(fwd, float)), unit(np.array(up, float))
    lat = np.cross(up, fwd)
    C = np.cov((V - V.mean(0)).T)
    w, E = np.linalg.eigh(C)
    k = int(np.argmax(np.abs(E.T @ lat)))
    if abs(E[:, k] @ lat) > .9:
        lat = E[:, k] * np.sign(E[:, k] @ lat)
    up = unit(up - (up @ lat) * lat)
    fwd = np.cross(lat, up)
    return np.array([fwd, lat, up])


def to_frame(V, R):
    P = V @ R.T
    P = P - np.array([P[:, 0].min(), 0.0, P[:, 2].min()])
    P[:, 1] -= .5 * (P[:, 1].min() + P[:, 1].max())
    return P


def bins(P, n=100):
    L = P[:, 0].max() - P[:, 0].min()
    b = np.clip(((P[:, 0] - P[:, 0].min()) / L * n).astype(int), 0, n - 1)
    return L, b


def profiles(P, n=100):
    L, b = bins(P, n)
    top = np.full(n, np.nan)
    bot = np.full(n, np.nan)
    for i in range(n):
        m = b == i
        if m.any():
            top[i] = P[m, 2].max()
            bot[i] = P[m, 2].min()
    # fill gaps by interpolation
    for a in (top, bot):
        ok = ~np.isnan(a)
        a[~ok] = np.interp(np.flatnonzero(~ok), np.flatnonzero(ok), a[ok])
    return L, top, bot


def opening(a, w):
    n = len(a)
    ero = np.array([a[max(0, i - w):i + w + 1].min() for i in range(n)])
    return np.array([ero[max(0, i - w):i + w + 1].max() for i in range(n)])


def yaw_level(P):
    """Rotate about z so the chin centroid and the back centroid lie on the x axis (a scan placed a little crooked)."""
    L = P[:, 0].max() - P[:, 0].min()
    f = P[P[:, 0] > P[:, 0].min() + .88 * L]
    b = P[P[:, 0] < P[:, 0].min() + .12 * L]
    ang = math.atan2(f[:, 1].mean() - b[:, 1].mean(), f[:, 0].mean() - b[:, 0].mean())
    c, sn = math.cos(-ang), math.sin(-ang)
    R = np.array([[c, -sn, 0], [sn, c, 0], [0, 0, 1]])
    P = P @ R.T
    P[:, 0] -= P[:, 0].min()
    P[:, 1] -= .5 * (P[:, 1].min() + P[:, 1].max())
    return P


def level_base(P, iters=3):
    """Rotate about y until the lower border of the body (u .15-.55) is horizontal."""
    for _ in range(iters):
        L, top, bot = profiles(P)
        n = len(bot)
        xs = (np.arange(n) + .5) / n * L
        u = 1 - xs / L
        m = (u >= .15) & (u <= .55)
        s = np.polyfit(xs[m], bot[m], 1)[0]
        a = -math.atan(s)
        c, sn = math.cos(a), math.sin(a)
        R = np.array([[c, 0, -sn], [0, 1, 0], [sn, 0, c]])
        P = P @ R.T
        P = P - np.array([P[:, 0].min(), 0.0, P[:, 2].min()])
    return P


def auto_checks(P):
    """Warnings if the frame looks wrong (chin must be the narrow end; the ramus must rise)."""
    L = P[:, 0].max()
    w = []
    front = P[P[:, 0] > .8 * L]
    back = P[P[:, 0] < .2 * L]
    if np.abs(front[:, 1]).max() > np.abs(back[:, 1]).max() * 1.1:
        w.append("front is wider than back: chin may be the other end")
    mid = P[(P[:, 0] > .35 * L) & (P[:, 0] < .65 * L)]
    if back[:, 2].max() < mid[:, 2].max():
        w.append("back is lower than the body: up may be flipped")
    return w


# ------------------------------------------------------------------ measuring

def measure(P, skull_len=None):
    """P: Nx3 in the canonical frame (x chin-ward, z up, y lateral). Returns (numbers, landmarks)."""
    P = level_base(yaw_level(P.copy()))
    L, top, bot = profiles(P)
    n = len(top)
    xs = (np.arange(n) + .5) / n * L
    u = 1 - xs / L
    A = opening(top, 4)
    D = A - bot

    def at(a, lo, hi):
        m = (u >= lo) & (u <= hi)
        return float(np.mean(a[m]))
    Aref = float(np.median(A[(u >= .25) & (u <= .55)]))
    depth_mid = at(D, .45, .55)
    depth_chin = at(D, .08, .16)
    m_body = (u >= .1) & (u <= .65)
    depth_max = float(D[m_body].max())
    u_depth_max = float(u[m_body][np.argmax(D[m_body])])
    # ramus
    mc = (u >= .62) & (u <= .85)
    zc = float(top[mc].max())
    xc = float(xs[mc][np.argmax(top[mc])])
    mk = u > .85
    zk = float(top[mk].max())
    xk = float(xs[mk][np.argmax(top[mk])])
    ramus_top = max(zc, zk)
    ramus_bot = float(bot[u > .8].min())
    ramus_h = ramus_top - ramus_bot
    # ramus width at mid height of the rise above the tooth row
    zm = .5 * (Aref + ramus_top)
    sl = P[(np.abs(P[:, 2] - zm) < .02 * L) & (P[:, 0] < .4 * L)]
    ramus_w = float(sl[:, 0].max() - sl[:, 0].min()) if len(sl) else float("nan")
    # tooth-bearing body: from the chin back to the front edge of the coronoid
    thr = Aref + .3 * (zc - Aref)
    k = int(np.argmax(top[mc]) + np.flatnonzero(mc)[0])
    j = k
    while j < n - 1 and top[j + 1] > thr:
        j += 1
    x_cf = float(xs[j])
    body_frac = float((L - x_cf) / L)
    # ramus angle: the line from the gonion (back-bottom corner) to the condyle against the base line; 90 = an upright ramus
    back = P[P[:, 0] < .3 * L]
    gi = int(np.argmin(back[:, 0] + back[:, 2]))
    G = back[gi]
    gonial = math.degrees(math.atan2(zk - G[2], xk - G[0]))
    zl = np.linspace(ramus_bot + .15 * ramus_h, ramus_bot + .75 * ramus_h, 8)
    px = []
    for z in zl:
        mm = P[np.abs(P[:, 2] - z) < .02 * L]
        mm = mm[mm[:, 0] < .35 * L]
        px.append(mm[:, 0].min() if len(mm) else np.nan)
    px = np.array(px)
    ok = ~np.isnan(px)
    # plan view
    Pc = P[P[:, 1] >= 0] if (P[:, 1] >= 0).sum() > 50 else P
    yabs = np.abs(P[:, 1])
    _, bb = bins(P)
    ymax = np.array([yabs[bb == i].max() if (bb == i).any() else np.nan for i in range(n)])
    ok = ~np.isnan(ymax)
    ymax[~ok] = np.interp(np.flatnonzero(~ok), np.flatnonzero(ok), ymax[ok])
    mv = (u >= .15) & (u <= .6)
    sv = float(np.polyfit(xs[mv], ymax[mv], 1)[0])           # dy/dx, x toward the chin: negative when the jaw narrows to the chin
    v_angle = 2 * math.degrees(math.atan(abs(sv)))
    ck = P[(P[:, 2] > zk - .04 * L) & (P[:, 0] < .2 * L)]
    y_cond = float(np.abs(ck[:, 1]).mean()) if len(ck) else float("nan")
    gap = np.array([yabs[bb == i].min() if (bb == i).any() else np.nan for i in range(n)])
    gap_mid = float(np.nanmean(gap[(u >= .4) & (u <= .6)]))
    # symphysis: from the chin back while the surface still touches the mirror plane
    sym = 0.0
    for i in range(n - 1, -1, -1):
        if gap[i] < .03 * L:
            sym = (n - i) / n
        else:
            break
    nums = {
        "length_over_skull": None if not skull_len else round(L / skull_len, 3),
        "depth_mid_over_length": round(depth_mid / L, 3),
        "depth_max_over_length": round(depth_max / L, 3),
        "u_depth_max": round(u_depth_max, 2),
        "depth_chin_over_mid": round(depth_chin / depth_mid, 2),
        "ramus_height_over_length": round(ramus_h / L, 3),
        "ramus_width_over_length": round(ramus_w / L, 3),
        "ramus_angle_deg": round(gonial, 0),
        "coronoid_above_row_over_length": round((zc - Aref) / L, 3),
        "condyle_above_row_over_length": round((zk - Aref) / L, 3),
        "condyle_u": round(1 - xk / L, 2),
        "body_fraction": round(body_frac, 2),
        "rami_span_over_length": round(2 * y_cond / L, 2),
        "v_angle_deg": round(v_angle, 0),
        "inner_gap_mid_over_length": round(gap_mid / L, 3),
        "rami_together_over_length": round(sym, 2),
        "gape_angle_deg": None,
    }
    lm = {"L": L, "xs": xs.tolist(), "top": top.tolist(), "bot": bot.tolist(), "A": A.tolist(), "Aref": Aref, "coronoid": [xc, zc], "condyle": [xk, zk],
          "ramus_slice_z": zm, "ramus_x": [float(sl[:, 0].min()) if len(sl) else 0, float(sl[:, 0].max()) if len(sl) else 0],
          "body_front_x": x_cf, "post_border": [[float(G[0]), float(G[2])], [float(xk), float(zk)]], "ymax": ymax.tolist(), "gap": gap.tolist(),
          "y_cond": y_cond, "sym_x": float(L * (1 - sym)), "ramus_bot": ramus_bot, "ramus_top": ramus_top}
    return nums, lm, P


# ------------------------------------------------------------------ tiles (landmark plots, numpy canvas; the sheet is composed by tools/media)

def canvas(w, h):
    return np.full((h, w, 3), 18, np.uint8)


def plot_pts(img, X, Y, col, s=1):
    h, w = img.shape[:2]
    X = np.round(X).astype(int)
    Y = np.round(Y).astype(int)
    ok = (X >= s) & (X < w - s) & (Y >= s) & (Y < h - s)
    for dx in range(-s + 1, s):
        for dy in range(-s + 1, s):
            img[Y[ok] + dy, X[ok] + dx] = col


def plot_line(img, a, b, col, s=1):
    t = np.linspace(0, 1, int(max(abs(b[0] - a[0]), abs(b[1] - a[1])) * 1.5) + 2)
    plot_pts(img, a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1]), col, s)


def plot_dot(img, p, col, r=5):
    for ang in np.linspace(0, 2 * math.pi, 40):
        plot_line(img, p, (p[0] + r * math.cos(ang), p[1] + r * math.sin(ang)), col, 1)
    plot_pts(img, np.array([p[0]]), np.array([p[1]]), col, 3)


def tile(P, lm, size=520):
    """Side view (top) and plan view (bottom), chin to the right. Silhouette grey; landmarks coloured."""
    L = lm["L"]
    pad = 30
    sc = (size - 2 * pad) / L
    Hs = P[:, 2].max() * sc + 2 * pad
    Wp = (np.abs(P[:, 1]).max() * 2) * sc + 2 * pad
    img = canvas(size, int(Hs + Wp + 6))
    ox = pad
    # side: x -> right (chin right), z up
    sx = ox + (L - P[:, 0]) * sc * 0 + P[:, 0] * sc
    sy = Hs - pad - P[:, 2] * sc
    plot_pts(img, sx, sy, (110, 110, 110), 1)
    X = lambda x: ox + x * sc
    Z = lambda z: Hs - pad - z * sc
    xs = np.array(lm["xs"])
    plot_pts(img, X(xs), Z(np.array(lm["A"])), (60, 160, 255), 1)            # tooth-row line (opened top profile)
    plot_line(img, (X(0), Z(lm["Aref"])), (X(L), Z(lm["Aref"])), (60, 160, 255))
    plot_line(img, (X(0), Z(0)), (X(L), Z(0)), (255, 200, 40))                    # base line
    plot_dot(img, (X(lm["coronoid"][0]), Z(lm["coronoid"][1])), (255, 80, 80))     # coronoid
    plot_dot(img, (X(lm["condyle"][0]), Z(lm["condyle"][1])), (80, 255, 80))       # condyle
    plot_line(img, (X(lm["ramus_x"][0]), Z(lm["ramus_slice_z"])), (X(lm["ramus_x"][1]), Z(lm["ramus_slice_z"])), (255, 80, 255), 1)
    pb = lm["post_border"]
    if len(pb) >= 2:
        plot_line(img, (X(pb[0][0]), Z(pb[0][1])), (X(pb[-1][0]), Z(pb[-1][1])), (255, 140, 0), 1)
    plot_line(img, (X(lm["body_front_x"]), Z(0)), (X(lm["body_front_x"]), Z(lm["Aref"] + .25 * L)), (200, 200, 60), 1)
    # plan: x right, y down
    oy = Hs + 3 + Wp / 2
    px = ox + P[:, 0] * sc
    py = oy + P[:, 1] * sc
    plot_pts(img, px, py, (110, 110, 110), 1)
    ym = np.array(lm["ymax"])
    plot_pts(img, X(xs), oy - ym * sc, (60, 160, 255), 1)
    plot_pts(img, X(xs), oy + ym * sc, (60, 160, 255), 1)
    plot_line(img, (X(lm["sym_x"]), oy - 10), (X(lm["sym_x"]), oy + 10), (255, 80, 255), 2)
    plot_dot(img, (X(lm["condyle"][0]), oy - lm["y_cond"] * sc), (80, 255, 80), 4)
    plot_dot(img, (X(lm["condyle"][0]), oy + lm["y_cond"] * sc), (80, 255, 80), 4)
    plot_line(img, (X(0), oy), (X(L), oy), (70, 70, 70), 1)
    return img


def write_png(img, path):
    import bpy
    h, w = img.shape[:2]
    im = bpy.data.images.new("t", w, h, alpha=False)
    flat = np.ones((h, w, 4), np.float32)
    flat[:, :, :3] = img[::-1].astype(np.float32) / 255.0
    im.pixels = flat.ravel()
    im.filepath_raw = path
    im.file_format = "PNG"
    im.save()
    bpy.data.images.remove(im)


# ------------------------------------------------------------------ mandible extraction

def walker_split(V, F, R, cfg):
    """Closed-jaw skull in ONE connected mesh: random-walker (harmonic) split. Seeds: lower body = below the occlusal plane;
    cranium = high on the midline. The cut falls where the two bones touch only thinly (the condyle, the teeth)."""
    P = to_frame(V, R)
    L = P[:, 0].max()
    zocc = cfg["occlusal_z"] * P[:, 2].max()
    lowseed = (P[:, 2] < zocc - .035 * L) & (P[:, 0] > .35 * L) & (P[:, 0] < .8 * L)
    hiseed = (np.abs(P[:, 1]) < .12 * L) & (P[:, 2] > zocc + .09 * L)
    nv = len(V)
    e = edges_of(F)
    e = np.unique(np.sort(e, axis=1), axis=0)
    ln = np.linalg.norm(V[e[:, 0]] - V[e[:, 1]], axis=1) + 1e-9
    w = 1.0 / ln
    deg = np.bincount(e[:, 0], w, nv) + np.bincount(e[:, 1], w, nv)

    def lap(x):
        return deg * x - (np.bincount(e[:, 0], w * x[e[:, 1]], nv) + np.bincount(e[:, 1], w * x[e[:, 0]], nv))
    fixed = lowseed | hiseed
    xval = np.where(lowseed, 1.0, 0.0)
    free = ~fixed
    # solve L_ff x_f = -L_fs x_s by conjugate gradients
    b = -lap(xval)
    b[fixed] = 0
    x = np.zeros(nv)
    r = b.copy()
    p = r.copy()
    rs = r @ r
    for it in range(4000):
        Ap = lap(p)
        Ap[fixed] = 0
        a = rs / (p @ Ap + 1e-30)
        x += a * p
        r -= a * Ap
        rn = r @ r
        if rn < 1e-14 * (b @ b + 1e-30):
            break
        p = r + (rn / rs) * p
        rs = rn
    pot = np.where(fixed, xval, x)
    mand = pot > .5
    lab = components(nv, F[mand[F].all(1)]) if False else None
    sub = mand.copy()
    cut_edges = int(((mand[e[:, 0]]) != (mand[e[:, 1]])).sum())
    return mand, {"seeds_low": int(lowseed.sum()), "seeds_high": int(hiseed.sum()), "cg_iters": it, "cut_edges": cut_edges}


def extract(path, spec):
    objs = load_glb(path)
    sel = spec.get("objects")
    Vs, Fs, off = [], [], 0
    for name, V, F in objs:
        if sel is None or any(s == name for s in sel):
            Vs.append(V)
            Fs.append(F + off)
            off += len(V)
    V = np.concatenate(Vs)
    F = np.concatenate(Fs)
    V, F = weld(V, F)
    info = {"raw_vertices": int(len(V)), "raw_triangles": int(len(F))}
    method = spec.get("method", "all")
    if method == "components":
        lab = components(len(V), F)
        cnt = np.bincount(lab)
        pick = spec["pick"]               # list of ranks (0 = largest) of the components that make the mandible
        order = np.argsort(-cnt)
        mask = np.isin(lab, [order[i] for i in pick])
        Vm, Fm = submesh(V, F, mask)
        rest = ~mask
        skull_V = V[rest & np.isin(lab, [order[i] for i in spec.get("skull_pick", [])])] if spec.get("skull_pick") else None
        return Vm, Fm, skull_V, info
    if method == "crop":
        lo, hi = np.array(spec["crop"][0]), np.array(spec["crop"][1])
        mask = ((V >= lo) & (V <= hi)).all(1)
        lab = components(len(V), F[mask[F].all(1)] if False else F)
        Vm, Fm = submesh(V, F, mask)
        lab = components(len(Vm), Fm)
        cnt = np.bincount(lab)
        keep = np.isin(lab, [i for i in range(len(cnt)) if cnt[i] >= spec.get("min_component", 300)])
        Vm2, Fm2 = submesh(Vm, Fm, keep)
        return Vm2, Fm2, None, info
    if method == "walker":
        R0 = make_frame(V, spec["fwd"], spec["up"])
        mand, winfo = walker_split(V, F, R0, spec)
        info.update(winfo)
        Vm, Fm = submesh(V, F, mand)
        lab = components(len(Vm), Fm)
        cnt = np.bincount(lab)
        keep = lab == int(np.argmax(cnt))
        Vm, Fm = submesh(Vm, Fm, keep)
        skull = V[~mand]
        return Vm, Fm, skull, info
    return V, F, None, info


def run_specimen(refs, spec, tiles):
    path = os.path.join(refs, spec["file"])
    Vm, Fm, skull, info = extract(path, spec)
    fwd, up = list(spec["fwd"]), list(spec["up"])
    flips = []
    for _ in range(2):
        R = make_frame(Vm, fwd, up)
        P = to_frame(Vm, R)
        warns = auto_checks(P)
        if spec.get("keep_frame") or not warns:
            break
        if any("chin" in w_ for w_ in warns):
            fwd = [-v for v in fwd]
            flips.append("fwd")
        if any("up may" in w_ for w_ in warns):
            up = [-v for v in up]
            flips.append("up")
    R = make_frame(Vm, fwd, up)
    P = to_frame(densify(Vm, Fm), R)
    warns = auto_checks(P)
    skull_len = None
    if skull is not None and len(skull):
        Q = skull @ R.T
        skull_len = float(Q[:, 0].max() - Q[:, 0].min())
    elif spec.get("skull_length_from"):
        skull_len = None
    nums, lm, P2 = measure(P, skull_len)
    if tiles:
        write_png(tile(P2, lm), os.path.join(tiles, spec["id"] + ".png"))
    return {"id": spec["id"], "file": spec["file"], "animal": spec["animal"], "type": spec["type"], "licence": spec["licence"], "author": spec["author"],
            "title": spec.get("title", ""), "use": spec["use"], "numbers": nums, "frame_warnings": warns, "auto_flipped": flips, "extraction": spec.get("method", "all"), "mesh": info,
            "mandible_vertices": int(len(Vm)), "note": spec.get("note", "")}


def rooted(item, P):
    """Share of the lower teeth whose root lies inside the jaw: at or below the jaw's top surface around it (skin dump, canonical frame)."""
    teeth = item.get("teeth") or []
    if not teeth:
        return None
    V = np.array(item["verts"], float)
    Q = np.stack([V[:, 2], V[:, 0], V[:, 1]], 1)
    lo = np.array([Q[:, 0].min(), 0.0, Q[:, 2].min()])
    L = P[:, 0].max()
    ok = 0
    for t in teeth:
        r = np.array([t["root"][2], t["root"][0], t["root"][1]]) - np.array([Q[:, 0].min(), 0, Q[:, 2].min()])
        near = Q - lo
        m = (np.abs(near[:, 0] - r[0]) < .05 * L) & (np.abs(near[:, 1] - r[1]) < .45 * np.abs(near[:, 1]).max() + 1e-6)
        top = near[m, 2].max() if m.any() else None
        if top is not None and r[2] <= top + .005 * L:
            ok += 1
    return round(ok / len(teeth), 2)


# ------------------------------------------------------------------ main

def main():
    a = sys.argv[sys.argv.index("--") + 1:]
    cmd = a[0]
    if cmd == "explore":
        objs = load_glb(a[1])
        V = np.concatenate([o[1] for o in objs])
        F = np.concatenate([o[2] + sum(len(x[1]) for x in objs[:i]) for i, o in enumerate(objs)])
        V, F = weld(V, F)
        lab = components(len(V), F)
        cnt = np.bincount(lab)
        for rank, i in enumerate(np.argsort(-cnt)[:int(a[2]) if len(a) > 2 else 12]):
            c = V[lab == i]
            w, E = np.linalg.eigh(np.cov((c - c.mean(0)).T))
            print("COMP", rank, int(cnt[i]), np.round(c.min(0), 2).tolist(), np.round(c.max(0), 2).tolist(), "pca", np.round(w ** .5, 3).tolist(), np.round(E.T, 2).tolist())
        return
    if cmd == "measure":
        cfg = json.load(open(a[1]))
        specs = cfg["specimens"]
        only = None
        if "--only" in a:
            only = a[a.index("--only") + 1].split(",")
        tiles = a[4] if len(a) > 4 and not a[4].startswith("--") else None
        if tiles:
            os.makedirs(tiles, exist_ok=True)
        res = []
        for s in specs:
            if only and s["id"] not in only:
                continue
            try:
                r = run_specimen(a[3], s, tiles)
            except Exception as ex:
                import traceback
                traceback.print_exc()
                r = {"id": s["id"], "error": str(ex)}
            print("MEASURED", json.dumps(r))
            res.append(r)
        json.dump({"format": "primigenia.jaw-measured/1", "frame": "u = distance from the chin / length; depths to the tooth-row line (teeth spikes opened away)", "specimens": res, "rejected": cfg.get("rejected", [])},
                  open(a[2], "w"), indent=1)
        return
    if cmd == "ours":
        dump = json.load(open(a[1]))
        tiles = a[3] if len(a) > 3 else None
        if tiles:
            os.makedirs(tiles, exist_ok=True)
        out = []
        for item in dump["items"]:
            V = np.array(item["verts"], float)
            if item.get("faces"):
                V = densify(V, np.array(item["faces"], dtype=np.int64))
            # jaw-local: +z forward, +y up, x lateral -> canonical (forward, lateral, up)
            Q = np.stack([V[:, 2], V[:, 0], V[:, 1]], 1)
            P = to_frame(Q, np.eye(3))
            nums, lm, P2 = measure(P, item.get("skull_len"))
            nums["hinge_u"] = None
            if tiles:
                write_png(tile(P2, lm), os.path.join(tiles, item["key"] + ".png"))
            out.append({"key": item["key"], "look": item["look"], "cfg": item["cfg"], "tier": item["tier"], "numbers": nums, "warnings": auto_checks(P), "tris": item.get("tris"),
                        "rooted": rooted(item, P2)})
            print("OURS", json.dumps(out[-1]))
        json.dump({"items": out}, open(a[2], "w"), indent=1)


if __name__ == "__main__":
    main()
