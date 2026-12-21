"""Writes the oriented skull (mouth frame, source units) as a debug json for viz.py. Blender -b only.
  blender -b --python-use-system-env -P tools/skulls/dump_oriented.py -- <glb> <specs.json> <out_dir> [id ...]"""
import sys, os, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import skullio
import numpy as np
a = sys.argv[sys.argv.index("--") + 1:]
glb, specs_path, out = a[0], a[1], a[2]
specs = json.load(open(specs_path))
os.makedirs(out, exist_ok=True)
for sid, sp in specs.items():
    if sid.startswith("_") or (len(a) > 3 and sid not in a[3:]):
        continue
    v, f = skullio.load_oriented(glb, sp["node"])
    mn, mx = v.min(0), v.max(0)
    print(sid, "x", mn[0].round(1), mx[0].round(1), "y", mn[1].round(1), mx[1].round(1), "z", mn[2].round(1), mx[2].round(1), "tris", len(f))
    c = (mn + mx) / 2
    # normalised copy: z (length) and y (height) shown 0..1 of the skull's own extents, x centred
    s = 1.0 / (mx[2] - mn[2])
    pos = ((v - np.array([c[0], mn[1], mn[2]])) * s).tolist() if False else ((v - [c[0], mn[1], mn[2]]) * s).tolist()
    # inside of the left half (x below the middle) for picking the jaw cut
    cx = (pos_arr := (v - [c[0], mn[1], mn[2]]) * s)[:, 0]
    keep = [i for i, t in enumerate(f) if cx[t].mean() < 0]
    hf = f[keep]
    json.dump({"name": sid + " half", "meshes": [{"pos": pos, "idx": hf.reshape(-1).tolist()}]}, open(os.path.join(out, sid + "_half.json"), "w"))
    json.dump({"name": sid, "meshes": [{"pos": pos, "idx": f.reshape(-1).tolist()}]}, open(os.path.join(out, sid + ".json"), "w"))
