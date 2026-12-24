"""Cranium outline of each specimen in looks/skull-specimens.json: numbers only, nothing of a mesh is kept (A249).

  blender -b --python-use-system-env -P tools/eval/measure_skull.py -- REFS_DIR [PLOT.pgm]      writes tools/eval/looks/skull-measured.json

Frame: x toward the nose, z up, y lateral, after the specimen's fwd / up. u = distance from the nose / length (0 nose .. 1 back of the skull), as in
craneo.gd's look tables. Per u: `bw` half-width, `ht` height of the top above the upper tooth row, both over the length. The tooth row is the 4 % lowest
points between u .12 and .5 (tooth tips). `clip_y`, `clip_z` (over length) drop antlers and horns. `row` lifts the tooth row (a closed lower jaw is in the mesh). `box` keeps part of a whole animal (its head)."""
import sys, os, json
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import measure_jaw as mj
US = [0.0, .04, .08, .14, .22, .32, .42, .5, .58, .7, .85, 1.0]


def mesh(path):
    if path.endswith(".stl"):
        import bpy
        bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.wm.stl_import(filepath=path)
        O = []
        for o in bpy.context.scene.objects:
            me = o.data; V = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", V); me.calc_loop_triangles()
            F = np.empty(len(me.loop_triangles) * 3, dtype=np.int64); me.loop_triangles.foreach_get("vertices", F); O.append((o.name, V.reshape(-1, 3), F.reshape(-1, 3)))
        return O
    return [o for o in mj.load_glb(path) if not o[0].startswith("Icosphere") and len(o[2])]


def measure(s, refs):
    O = mesh(os.path.join(refs, s["file"]))
    V, F, k = [], [], 0
    for _, v, f in O:
        V.append(v); F.append(f + k); k += len(v)
    V, F = np.concatenate(V), np.concatenate(F)
    if s.get("pick") is not None:
        W, F2 = mj.weld(V, F); lab = mj.components(len(W), F2); order = np.argsort(-np.bincount(lab))
        V, F = mj.submesh(W, F2, np.isin(lab, order[s["pick"]]))
    P = mj.densify(V, F, 200000)
    if s.get("auto_plan"):   # a mandible: long axis, then the V's width; the narrow end is the chin
        w, E = np.linalg.eigh(np.cov((P - P.mean(0)).T)); t = (P - P.mean(0)) @ E[:, 2]; y = (P - P.mean(0)) @ E[:, 1]
        front = np.std(y[t > np.quantile(t, .85)]) < np.std(y[t < np.quantile(t, .15)])
        s = dict(s, fwd=list(E[:, 2] * (1 if front else -1)), up=list(E[:, 0]))
    f = mj.unit(np.array(s["fwd"], float)); up = np.array(s["up"], float); up = mj.unit(up - up @ f * f); lat = np.cross(up, f)
    P = P @ np.array([f, lat, up]).T
    if "box" in s:
        q = (P[:, 0] - P[:, 0].min()) / np.ptp(P[:, 0]); P = P[(q >= s["box"][0]) & (q <= s["box"][1])]
    P[:, 1] -= .5 * (np.quantile(P[:, 1], .001) + np.quantile(P[:, 1], .999))
    x1 = np.quantile(P[:, 0], .9995); L = x1 - np.quantile(P[:, 0], .0005)
    u = (x1 - P[:, 0]) / L; y = P[:, 1] / L; z = P[:, 2] / L
    row = np.quantile(z[(u > .12) & (u < .5)], .04) + s.get("row", 0.0)
    z = z - row
    keep = (np.abs(y) < s.get("clip_y", 9)) & (z < s.get("clip_z", 9))
    u, y, z = u[keep], y[keep], z[keep]
    bw, ht = [], []
    for c in US:
        m = np.abs(u - c) < .03
        if not m.any():
            bw.append(bw[-1] if bw else .02); ht.append(ht[-1] if ht else .02); continue
        bw.append(round(float(np.quantile(np.abs(y[m]), s.get("q", .99))), 3)); ht.append(round(float(np.quantile(z[m], .995)), 3))
    return {"id": s["id"], "animal": s["animal"], "u": US, "bw": bw, "ht": ht, "width": round(2 * max(bw), 3)}, np.stack([u, y, z], 1)


a = sys.argv[sys.argv.index("--") + 1:]
specs = json.load(open(HERE + "/looks/skull-specimens.json"))["specimens"]
out = []; im = np.full((230 * len(specs), 900), 255, np.uint8)
for i, s in enumerate(specs):
    r, Q = measure(s, a[0]); out.append(r)
    print("SK", r["id"], "w", r["width"], "\n   bw", r["bw"], "\n   ht", r["ht"])
    im[np.clip((i * 230 + 150 - Q[:, 2] * 300).astype(int), 0, len(im) - 1), np.clip((40 + Q[:, 0] * 300).astype(int), 0, 899)] = 90
    im[np.clip((i * 230 + 115 - Q[:, 1] * 300).astype(int), 0, len(im) - 1), np.clip((460 + Q[:, 0] * 300).astype(int), 0, 899)] = 90
    im[i * 230 + 150, 30:350] = 0
json.dump({"note": "tools/eval/measure_skull.py; numbers only", "specimens": out}, open(HERE + "/looks/skull-measured.json", "w"), indent=1)
if len(a) > 1:
    open(a[1], "wb").write(b"P5 %d %d 255\n" % (im.shape[1], im.shape[0]) + im.tobytes())
