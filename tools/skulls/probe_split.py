"""Try the jaw split of each skull in specs.json by geodesic seed competition and write colour-coded debug json (upper, lower).
  blender -b --python-use-system-env -P tools/skulls/probe_split.py -- <glb> <specs.json> <out_dir> [id ...]"""
import sys, os, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import skullio
a = sys.argv[sys.argv.index("--") + 1:]
glb, specs_path, out = a[0], a[1], a[2]
specs = json.load(open(specs_path))
os.makedirs(out, exist_ok=True)
for sid, sp in specs.items():
    if sid.startswith("_") or "seeds" not in sp or (len(a) > 3 and sid not in a[3:]):
        continue
    v, f = skullio.load_oriented(glb, sp["node"])
    u, vv = skullio.norm_uv(v)
    su = skullio.box_select(u, vv, sp["seeds"]["upper"]); sl = skullio.box_select(u, vv, sp["seeds"]["lower"])
    lab = skullio.geodesic_labels(v, f, [(0, su), (1, sl)])
    fl = (lab[f].sum(1) >= 2).astype(int)   # a face is lower when two of its three corners are
    mn, mx = v.min(0), v.max(0); s = 1.0 / (mx[2] - mn[2]); c = (mn[0] + mx[0]) / 2
    pos = ((v - [c, mn[1], mn[2]]) * s).tolist()
    ms = []
    for k, col in ((0, (215, 205, 180)), (1, (120, 190, 235))):
        ms.append({"pos": pos, "idx": f[fl == k].reshape(-1).tolist(), "color": col})
    json.dump({"name": sid + " split", "meshes": ms}, open(os.path.join(out, sid + "_split.json"), "w"))
    print(sid, "upper faces", int((fl == 0).sum()), "lower faces", int((fl == 1).sum()))
