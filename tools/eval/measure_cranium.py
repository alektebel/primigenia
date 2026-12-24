"""Cranium proportions of one specimen from jaw-specimens.json (numbers only; nothing of the mesh is kept).
  blender -b --python-use-system-env -P tools/eval/measure_cranium.py -- SPECIMENS.json ID REFS_DIR OUT.json
Frame: x toward the nose after the specimen's fwd/up. Outputs, all over cranium length L (nose to occiput): zygomatic width, muzzle width and depth
at 80 % toward the nose (canine level), braincase height over the tooth row, crest height (top over the muzzle top), and where the widest point is."""
import sys, os, json
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import measure_jaw as mj

a = sys.argv[sys.argv.index("--") + 1:]
spec = [s for s in json.load(open(a[0]))["specimens"] if s["id"] == a[1]][0]
Vm, Fm, S, info = mj.extract(os.path.join(a[2], spec["file"]), spec)
R = mj.make_frame(S, spec["fwd"], spec["up"])
P = mj.to_frame(S, R)
P = P - P.mean(0)
# orient: nose is the end where the cross-section is narrower
for flip in (1, -1):
    Q = P * np.array([flip, 1, 1])
    L = np.ptp(Q[:, 0]); x0 = Q[:, 0].min()
    u = (Q[:, 0] - x0) / L
    w_front = np.ptp(Q[u > .9, 1]) if (u > .9).any() else 0
    w_back = np.ptp(Q[u < .1, 1]) if (u < .1).any() else 0
    if w_front < w_back:
        break
Q = Q - np.array([Q[:, 0].min(), Q[:, 1].mean(), 0])
u = Q[:, 0] / L
def slab(lo, hi):
    return Q[(u >= lo) & (u <= hi)]
m = slab(.75, .85)
out = {"id": a[1], "length": float(L),
       "zygomatic_width_over_L": float(np.ptp(Q[:, 1]) / L),
       "muzzle_width_at_80_over_L": float(np.ptp(m[:, 1]) / L),
       "muzzle_depth_at_80_over_L": float(np.ptp(m[:, 2]) / L),
       "muzzle_width_over_zygomatic": float(np.ptp(m[:, 1]) / np.ptp(Q[:, 1])),
       "height_over_L": float(np.ptp(Q[:, 2]) / L),
       "crest_over_muzzle_top_over_L": float((Q[:, 2].max() - m[:, 2].max()) / L),
       "u_widest": float(u[np.argmax(np.abs(Q[:, 1]))])}
print("CRANIUM", json.dumps(out))
json.dump(out, open(a[3], "w"), indent=1)
