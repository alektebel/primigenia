"""Skull -> head look converter (Blender headless). The .glb is read, never copied; the output is derived meshes only.

  blender -b --python-use-system-env -P tools/skulls/convert.py -- <glb> <specs.json> <out_dir> [--only id,id] [--deform length=1.4,jaw_depth=1.3,cheek=1.2] [--suffix _x] [--debug dir]

Per skull (see specs.json): isolate the node, orient to the mouth frame (+Z nose, +Y up, X lateral), split the lower jaw off by
geodesic seed competition, scale so the widest point of the cheek is TARGET_W mouth units, put the join plane at z = 0 and the
occlusal plane at y = 0, optional smooth stretches (--deform), find the jaw hinge, build the two skin shells (rings the game welds
into the body head), decimate to the two tiers, bake vertex AO and a tooth flag, write <out_dir>/<id>.skull.json (base64 blob).
Units of the output: the mouth's own r (the unit fauces.gd builds in). Frame of the file == the Muzzle frame of fauces.gd.
"""
import sys, os, json, math, base64, struct
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import bpy, bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import skullio

TARGET_W = 1.28          # bizygomatic width of every skull in mouth units (the old starter mouth is 1.41 across with its skin)
JOIN_Z = 0.0
BACK_Z = -0.94           # nothing behind this is kept (the old mouth's back ring); buried in the body head
STEPS = {"hi": 12, "lo": 6}      # shell stations (rings the body weld uses)
NPSI = 13
PSI_MAX = 2.5
TRI = {"hi": {"upper": 1500, "lower": 650, "under": 700, "lower_skinned": 480},
       "lo": {"upper": 520, "lower": 210, "under": 230, "lower_skinned": 130}}


def smooth_rows(a, k=2):
    """[.25 .5 .25] along axis 0, ends kept."""
    a = a.copy()
    for _ in range(k):
        b = a.copy()
        b[1:-1] = .25 * a[:-2] + .5 * a[1:-1] + .25 * a[2:]
        a = b
    return a


def smooth_cols(a, k=2):
    a = a.copy()
    for _ in range(k):
        b = a.copy()
        b[:, 1:-1] = .25 * a[:, :-2] + .5 * a[:, 1:-1] + .25 * a[:, 2:]
        a = b
    return a


def decimate(verts, faces, target):
    """Blender collapse decimation to about `target` triangles: (verts, faces)."""
    if len(faces) <= target:
        return verts.copy(), faces.copy()
    me = bpy.data.meshes.new("d")
    me.from_pydata(verts.tolist(), [], faces.tolist())
    me.update()
    ob = bpy.data.objects.new("d", me)
    bpy.context.scene.collection.objects.link(ob)
    md = ob.modifiers.new("dec", "DECIMATE")
    md.decimate_type = "COLLAPSE"
    md.ratio = max(.001, min(1.0, target / len(faces)))
    md.use_collapse_triangulate = True
    dg = bpy.context.evaluated_depsgraph_get()
    ev = ob.evaluated_get(dg)
    m2 = ev.to_mesh()
    v2 = np.array([v.co[:] for v in m2.vertices], dtype=np.float64)
    m2.calc_loop_triangles()
    f2 = np.array([t.vertices[:] for t in m2.loop_triangles], dtype=np.int64)
    ev.to_mesh_clear()
    bpy.data.objects.remove(ob); bpy.data.meshes.remove(me)
    v2, f2, _ = skullio.compact(v2, f2)
    return v2, f2


def clean_islands(verts, faces, keep_frac=.04):
    lab = skullio.island_split(len(verts), faces)
    n = np.bincount(lab)
    keep = np.isin(lab, np.nonzero(n >= max(8, keep_frac * n.max()))[0])
    v, f, _ = skullio.compact(verts, faces[keep])
    return v, f


def deform(verts, kind_params, ctx):
    """Smooth, parameter-driven stretches (the owner's lattice idea): length (snout), cheek (width over the arch), jaw_depth (lower only)."""
    v = verts.copy()
    L = ctx["L"]
    k = kind_params.get("length")
    if k and k != 1.0:
        zs = ctx["z_snout"]
        h = .05 * L
        x = (v[:, 2] - zs) / h
        soft = h * np.where(x > 20, x, np.log1p(np.exp(np.minimum(x, 20))))     # softplus: 0 behind zs, linear ahead
        v[:, 2] = v[:, 2] + (k - 1.0) * soft
    k = kind_params.get("cheek")
    if k and k != 1.0:
        zc0, zc1 = ctx["z_cheek"]
        t = np.clip((v[:, 2] - zc0) / (zc1 - zc0), 0, 1)
        bump = np.sin(np.pi * t) ** 2
        v[:, 0] = v[:, 0] * (1.0 + (k - 1.0) * bump)
    return v


def shell_rings(P, z0, z1, steps, ymin, margin, center_mode, flip=False):
    """Rings around the cloud P (n,3) at `steps+1` stations from z0 to z1: (rings (S+1, NPSI, 3), centers (S+1,)).
    center_mode 'upper': rings start at the top (psi 0 = up), centre between the cheek line `ymin` and the crown; 'lower': psi 0 = down."""
    zs = np.linspace(z0, z1, steps + 1)
    dz = max(.05, 1.3 * (z1 - z0) / steps)
    psis = np.linspace(-PSI_MAX, PSI_MAX, NPSI)
    R = np.zeros((steps + 1, NPSI))
    C = np.zeros(steps + 1)
    last = None
    for i, z in enumerate(zs):
        sl = P[np.abs(P[:, 2] - z) < dz]
        if len(sl) < 6:
            sl = P[np.argsort(np.abs(P[:, 2] - z))[:40]]
        if center_mode == "upper":
            top = np.percentile(sl[:, 1], 96)
            cy = ymin + .5 * (top - ymin)
        else:
            lo = np.percentile(sl[:, 1], 3); hi = np.percentile(sl[:, 1], 70)
            cy = .5 * (lo + hi)
        C[i] = cy
        rel = np.stack([sl[:, 0], sl[:, 1] - cy], 1)
        ang = np.arctan2(-rel[:, 0] if False else rel[:, 0], rel[:, 1])    # angle from +y toward +x
        rad = np.linalg.norm(rel, axis=1)
        for j, psi in enumerate(psis):
            # psi < 0 is +x for the upper (see fauces.gd weld), the lower is measured from the bottom
            a0 = -psi if center_mode == "upper" else math.pi + psi
            d = np.abs(np.arctan2(np.sin(ang - a0), np.cos(ang - a0)))
            sel = d < math.radians(28)
            R[i, j] = rad[sel].max() if sel.any() else 0.0
        # fill empty directions from their neighbours
        for j in range(NPSI):
            if R[i, j] <= 0:
                nb = [R[i, q] for q in (j - 1, j + 1) if 0 <= q < NPSI and R[i, q] > 0]
                R[i, j] = np.mean(nb) if nb else (R[i - 1, j] if i else .15)
    R = smooth_cols(smooth_rows(R, 2), 2)
    R = R * 1.04 + margin
    C = smooth_rows(C[:, None], 2)[:, 0]
    rings = np.zeros((steps + 1, NPSI, 3))
    for i, z in enumerate(zs):
        for j, psi in enumerate(psis):
            if center_mode == "upper":
                x = -math.sin(psi) * R[i, j]; y = C[i] + math.cos(psi) * R[i, j]
                y = max(y, ymin)
            else:
                x = -math.sin(psi) * R[i, j]; y = C[i] - math.cos(psi) * R[i, j]
            rings[i, j] = (x, y, z)
    return rings, C, R


def baked_ao(verts, faces, bvh, centers_y, n_rays=20, dist=.32):
    """Vertex ambient occlusion against the whole skull (closed pose): 1 = open, 0 = shut in. Normals are flipped outward."""
    vn = skullio.vertex_normals(verts, faces)
    rng = np.random.default_rng(7)
    dirs = rng.normal(size=(n_rays, 3)); dirs /= np.linalg.norm(dirs, axis=1, keepdims=True)
    ao = np.ones(len(verts))
    for i, (p, n) in enumerate(zip(verts, vn)):
        out = np.array([p[0] * .3, p[1] - centers_y(p[2]), 0.0])
        if np.dot(n, out) < 0:
            n = -n
        hit = 0
        org = Vector((p + n * .004).tolist())
        for d in dirs:
            if np.dot(d, n) < 0:
                d = -d
            r = bvh.ray_cast(org, Vector(d.tolist()), dist)
            if r[0] is not None:
                hit += 1
        ao[i] = 1.0 - hit / n_rays
    return ao


def pack(arrs):
    """arrs: {name: np.array} -> (blob bytes, index {name: [kind, offset, count]})"""
    blob = bytearray(); idx = {}
    for k, a in arrs.items():
        if a.dtype.kind == "f":
            b = a.astype("<f4").tobytes(); kind = "f32"
        else:
            b = a.astype("<i4").tobytes(); kind = "i32"
        idx[k] = [kind, len(blob), int(a.size)]
        blob += b
    return bytes(blob), idx


def make_skull(sid, sp, glb, out, deform_params, suffix, debug):
    vl_src = None
    if "groups" in sp:
        g = skullio.load_groups(os.path.join(os.path.dirname(glb), sp["glb"]), sp["groups"], sp["axes"], sp.get("pre_tris", 30000))
        v, f = g["upper"]
        if "lower" in g:
            vl_src = g["lower"]
        sp = dict(sp); sp.setdefault("node", sp["glb"])
    else:
        v, f = skullio.load_oriented(glb, sp["node"])
    # ---- drop regions (antlers, loose bits): boxes in plot coordinates
    u, w = skullio.norm_uv(v)
    if sp.get("drop"):
        cu = u[f].mean(1); cw = w[f].mean(1)
        kill = np.zeros(len(f), dtype=bool)
        for u0, u1, w0, w1 in sp["drop"]:
            kill |= (cu >= u0) & (cu <= u1) & (cw >= w0) & (cw <= w1)
        f = f[~kill]
        v, f, _ = skullio.compact(v, f)
        u, w = skullio.norm_uv(v)
    # ---- split the jaw
    jaw_source = sp.get("has_jaw", False)
    if vl_src is not None:
        Fu, Fl = f, np.zeros((0, 3), dtype=np.int64)
    elif jaw_source:
        su = skullio.box_select(u, w, sp["seeds"]["upper"]); sl = skullio.box_select(u, w, sp["seeds"]["lower"])
        lab = skullio.geodesic_labels(v, f, [(0, su), (1, sl)])
        fl = (lab[f].sum(1) >= 2)
        Fu, Fl = f[~fl], f[fl]
    else:
        Fu, Fl = f, np.zeros((0, 3), dtype=np.int64)
    Vu, Fu, _ = skullio.compact(v, Fu)
    Vu, Fu = clean_islands(Vu, Fu)
    if vl_src is not None:
        Vl, Fl, _ = skullio.compact(*vl_src)
        Vl, Fl = clean_islands(Vl, Fl)
    elif len(Fl):
        Vl, Fl, _ = skullio.compact(v, Fl)
        Vl, Fl = clean_islands(Vl, Fl)
    else:
        Vl = np.zeros((0, 3))
    allv = np.vstack([Vu, Vl]) if len(Vl) else Vu
    mn, mx = allv.min(0), allv.max(0)
    Lsrc = mx[2] - mn[2]
    # ---- frame: x centred on the cheek, nose = +z
    xs = Vu[:, 0]
    zone = (Vu[:, 2] > mn[2] + sp.get("wu", [.30, .75])[0] * Lsrc) & (Vu[:, 2] < mn[2] + sp.get("wu", [.30, .75])[1] * Lsrc)
    wid = (Vu[zone, 0].max() - Vu[zone, 0].min())
    cx = .5 * (Vu[zone, 0].max() + Vu[zone, 0].min())
    sc = TARGET_W * sp.get("width", 1.0) / wid
    zj = mn[2] + sp["join"] * Lsrc
    # occlusal plane: low quantile of the upper tooth/palate line in the front half of the snout, central band
    band = (Vu[:, 2] > mn[2] + .55 * Lsrc) & (np.abs(Vu[:, 0] - cx) < .45 * wid)
    occ = np.percentile(Vu[band, 1], sp.get("occ_pct", 7)) if "occ_y" not in sp else mn[1] + sp["occ_y"] * Lsrc
    def to_frame(V):
        o = V.copy()
        o[:, 0] = (o[:, 0] - cx) * sc
        o[:, 1] = (o[:, 1] - occ) * sc
        o[:, 2] = (o[:, 2] - zj) * sc + JOIN_Z
        return o
    Vu, Vl = to_frame(Vu), (to_frame(Vl) if len(Vl) else Vl)
    Lw = Lsrc * sc
    # ---- optional deformation (after the frame is fixed so parameters mean the same for every skull)
    ctx = {"L": Lw, "z_snout": sp.get("snout_z", .15) , "z_cheek": (-.5, .35)}
    if deform_params:
        Vu = deform(Vu, deform_params, ctx)
        if len(Vl):
            Vl = deform(Vl, deform_params, ctx)
            k = deform_params.get("jaw_depth")
            if k and k != 1.0:
                Vl = Vl.copy(); Vl[:, 1] = -(-Vl[:, 1]) * 0 + (Vl[:, 1] * k)
    # ---- cut behind the buried end
    def cut_back(V, F, z):
        keep = V[F][:, :, 2].max(1) > z
        return skullio.compact(V, F[keep])[:2]
    Vu, Fu = cut_back(Vu, Fu, BACK_Z)
    if len(Vl):
        Vl, Fl = cut_back(Vl, Fl, BACK_Z - .2)
    for zc_, yc_ in sp.get("cut_low", []):
        cen_ = Vu[Fu].mean(1)
        Vu, Fu = skullio.compact(Vu, Fu[~((cen_[:, 2] < zc_) & (cen_[:, 1] < yc_))])[:2]
    nose_z = Vu[:, 2].max()
    top_y = Vu[:, 1].max()
    info = {"id": sid, "title": sp["title"], "source_node": sp["node"], "nose_z": float(nose_z), "top_y": float(top_y), "occ_y": 0.0,
            "scale_mm_to_unit": float(sc), "width": float(TARGET_W), "has_source_jaw": bool(len(Vl)), "deform": deform_params or {}}
    # ---- hinge
    if len(Vl):
        zr = Vl[:, 2].min()
        Lj = Vl[:, 2].max() - zr
        rear = Vl[Vl[:, 2] < zr + .22 * Lj]
        hy = float(np.percentile(rear[:, 1], 75)); hz = float(zr + .09 * Lj)
        if "hinge" in sp:
            hz, hy = sp["hinge"][0] * Lw + (mn[2] - zj) * sc + JOIN_Z, (sp["hinge"][1] * Lsrc + mn[1] - occ) * sc
        hinge = np.array([0.0, hy, hz])
    else:
        hinge = np.array([0.0, .26, -.5])
    info["hinge"] = hinge.tolist()
    # ---- shells
    ymin_up = .04
    Hu = Vu
    for z0_, z1_, x0_, x1_ in sp.get("hull_exclude", []):
        Hu = Hu[~((Hu[:, 2] > z0_) & (Hu[:, 2] < z1_) & (np.abs(Hu[:, 0]) > x0_) & (np.abs(Hu[:, 0]) < x1_))]
    out_meshes = {}
    tiers = {}
    allpts = np.vstack([Vu, Vl]) if len(Vl) else Vu
    faces_all = np.vstack([Fu, Fl + len(Vu)]) if len(Vl) else Fu
    for tier in ("hi", "lo"):
        steps = STEPS[tier]
        up_rings, up_c, up_r = shell_rings(Hu, -0.04, nose_z - .03, steps, ymin_up, .085, "upper")
        # the start rings must not be wider than the head (keeps the welded cap from bulging)
        lo_rings = None
        if len(Vl):
            lz0, lz1 = Vl[:, 2].min() + .05, Vl[:, 2].max() - .03
            lo_rings, lo_c, lo_r = shell_rings(Vl, lz0, lz1, max(3, steps // 2 + 1), 0, .04, "lower")
            # tuck the rear stations into the head
            n = len(lo_rings)
            for i in range(n):
                t = i / (n - 1)
                tuck = .55 + .45 * min(1, t * 2.2)
                lo_rings[i, :, 0] *= tuck
                lo_rings[i, :, 1] = lo_c[i] + (lo_rings[i, :, 1] - lo_c[i]) * tuck
        tiers[tier] = {"up_rings": up_rings, "lo_rings": lo_rings}
    # ---- meshes per tier
    verts_u, faces_u = Vu, Fu
    bvh = BVHTree.FromPolygons(allpts.tolist(), faces_all.tolist())
    # smooth height of the crown, for AO outward direction
    def cy_of(z):
        sl = Vu[np.abs(Vu[:, 2] - z) < .1]
        return float(sl[:, 1].mean()) if len(sl) else 0.3
    meshes = {}
    for tier in ("hi", "lo"):
        T = TRI[tier]
        full_u = decimate(Vu, Fu, T["upper"])
        # skinned: only what the shell does not hide (palate, tooth row, the arch edge): faces whose centre is low
        cen = Vu[Fu].mean(1)
        under_f = Fu[cen[:, 1] < .07]
        under = decimate(*skullio.compact(Vu, under_f)[:2], T["under"]) if len(under_f) else (np.zeros((0, 3)), np.zeros((0, 3), dtype=np.int64))
        low = decimate(Vl, Fl, T["lower"]) if len(Fl) else (np.zeros((0, 3)), np.zeros((0, 3), dtype=np.int64))
        for name, (vv, ff) in (("upper", full_u), ("under", under), ("lower", low)):
            if len(ff) == 0:
                meshes[(tier, name)] = None
                continue
            nrm = skullio.vertex_normals(vv, ff)
            ao = baked_ao(vv, ff, bvh, cy_of) if tier == "hi" or True else np.ones(len(vv))
            # tooth flag: the low rim of the upper skull, the high rim of the lower jaw, and the boxes the spec marks (incisors)
            tooth = np.zeros(len(vv))
            if name in ("upper", "under"):
                tooth[(vv[:, 1] < .075) & (vv[:, 2] > -.1)] = 1
            else:
                for i, p in enumerate(vv):
                    sl = vv[np.abs(vv[:, 2] - p[2]) < .08]
                    if p[1] > np.percentile(sl[:, 1], 70) - .02 and p[1] > -.15 and p[1] > sl[:, 1].max() - .07:
                        tooth[i] = 1
            for (nm, zlim, ylim, side) in [(b[0], b[1], b[2], b[3]) for b in sp.get("tooth_boxes", [])]:
                pass
            if sp.get("tooth_boxes"):
                uu = (vv[:, 2] - (-.0)) 
            meshes[(tier, name)] = {"pos": vv, "idx": ff, "nrm": nrm, "ao": ao, "tooth": tooth}
    # ---- write
    arrs = {}
    desc = {"info": info, "tiers": {}}
    for tier in ("hi", "lo"):
        t = {"meshes": {}, "tris": {}}
        for name in ("upper", "under", "lower"):
            m = meshes[(tier, name)]
            if m is None:
                continue
            key = "%s.%s" % (tier, name)
            arrs[key + ".pos"] = m["pos"].astype(np.float32).reshape(-1)
            arrs[key + ".nrm"] = m["nrm"].astype(np.float32).reshape(-1)
            arrs[key + ".cus"] = np.stack([m["tooth"], np.zeros(len(m["pos"])), np.zeros(len(m["pos"])), m["ao"]], 1).astype(np.float32).reshape(-1)
            arrs[key + ".idx"] = m["idx"].astype(np.int32).reshape(-1)
            t["meshes"][name] = key
            t["tris"][name] = int(len(m["idx"]))
        ur = tiers[tier]["up_rings"]; lr = tiers[tier]["lo_rings"]
        arrs[tier + ".shell_up"] = ur.astype(np.float32).reshape(-1)
        t["shell_up"] = [tier + ".shell_up", int(ur.shape[0]), int(ur.shape[1])]
        if lr is not None:
            arrs[tier + ".shell_lo"] = lr.astype(np.float32).reshape(-1)
            t["shell_lo"] = [tier + ".shell_lo", int(lr.shape[0]), int(lr.shape[1])]
        desc["tiers"][tier] = t
    desc["psi_max"] = PSI_MAX
    blob, idx = pack(arrs)
    desc["arrays"] = idx
    desc["blob"] = base64.b64encode(blob).decode("ascii")
    path = os.path.join(out, "%s%s.skull.json" % (sid, suffix))
    json.dump(desc, open(path, "w"), separators=(",", ":"))
    print("WROTE", path, os.path.getsize(path), "bytes; tris hi", {k: v for k, v in desc["tiers"]["hi"]["tris"].items()}, "lo", desc["tiers"]["lo"]["tris"], "hinge", np.round(hinge, 3).tolist(), "nose_z", round(nose_z, 3), "top_y", round(top_y, 3))
    if debug:
        os.makedirs(debug, exist_ok=True)
        ms = []
        for name, col in (("upper", (215, 205, 180)), ("lower", (120, 190, 235))):
            m = meshes[("hi", name)]
            if m is not None:
                ms.append({"pos": m["pos"].tolist(), "idx": m["idx"].reshape(-1).tolist(), "color": col})
        ov = [{"pts": [hinge.tolist()], "color": (255, 60, 60)}]
        ur = tiers["hi"]["up_rings"]
        ov.append({"pts": [], "loops": [ur[i].tolist() for i in range(len(ur))], "color": (80, 220, 120)})
        ov.append({"pts": [], "loops": [[ur[i, j].tolist() for i in range(len(ur))] for j in range(NPSI)], "color": (60, 160, 90)})
        lr = tiers["hi"]["lo_rings"]
        if lr is not None:
            ov.append({"pts": [], "loops": [lr[i].tolist() for i in range(len(lr))], "color": (250, 190, 60)})
        json.dump({"name": sid + suffix, "meshes": ms, "overlays": ov}, open(os.path.join(debug, sid + suffix + ".debug.json"), "w"))
    return desc


if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:]
    glb, specs_path, out = a[0], a[1], a[2]
    only = None; dparams = {}; suffix = ""; debug = None
    for i, x in enumerate(a):
        if x == "--only": only = a[i + 1].split(",")
        if x == "--deform": dparams = {k: float(val) for k, val in (p.split("=") for p in a[i + 1].split(","))}
        if x == "--suffix": suffix = a[i + 1]
        if x == "--debug": debug = a[i + 1]
    specs = json.load(open(specs_path))
    os.makedirs(out, exist_ok=True)
    for sid, sp in specs.items():
        if sid.startswith("_") or (only and sid not in only):
            continue
        make_skull(sid, sp, glb, out, dparams, suffix, debug)
