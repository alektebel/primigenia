"""Lower-jaw numbers of a skull whose jaw is fused shut to the cranium (one mesh): only the tooth-bearing body can be read, never the ramus or the hinge.

  blender -b --python-use-system-env -P tools/eval/measure_fused_jaw.py -- REFS_DIR      prints the numbers and writes them into looks/jaw-measured.json

Used for Norgeot's low-poly brown bear (CC BY 4.0), the interim source of the starter's jaw (see jaw-specimens.json `fused`). u = distance from the chin over the
mandible length, the same frame and the same formulas as measure_jaw.py. In the side view the mandible is what lies under the tooth-row line `row`; that line
passes the gaps the light shows through (behind the front teeth and behind the last cheek tooth), read once from the side view and kept in the specimen."""
import json, math, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import measure_jaw as mj

refs = sys.argv[sys.argv.index("--") + 1]
spec = json.load(open(HERE + "/looks/jaw-specimens.json"))
path = HERE + "/looks/jaw-measured.json"
meas = json.load(open(path))
for s in spec["fused"]:
    O = mj.load_glb(os.path.join(refs, s["file"]))
    V, F, k = [], [], 0
    for _, v, f in O:
        V.append(v); F.append(f + k); k += len(v)
    P = mj.densify(np.concatenate(V), np.concatenate(F), 400000)
    f = mj.unit(np.array(s["fwd"], float)); up = mj.unit(np.array(s["up"], float)); P = P @ np.array([f, np.cross(up, f), up]).T
    S = np.ptp(P[:, 0])                                          # the skull's length: the specimen's numbers are in it
    x = (P[:, 0].max() - P[:, 0]) / S; z = (P[:, 2] - P[:, 2].min()) / S
    y = np.abs(P[:, 1] - .5 * (np.quantile(P[:, 1], .001) + np.quantile(P[:, 1], .999))) / S
    x0, x1 = s["chin_x"], s["back_x"]; L = x1 - x0; u = (x - x0) / L
    jaw = z < s["row"]
    us = np.arange(.05, .96, .05)
    bot = np.array([np.quantile(z[jaw & (np.abs(u - c) < .02)], .005) for c in us])
    out = np.array([np.quantile(y[jaw & (np.abs(u - c) < .02) & (z < s["row"] - .05)], .99) for c in us])
    D = (s["row"] - bot) / L
    at = lambda a, b: float(np.mean(D[(us >= a - 1e-6) & (us <= b + 1e-6)]))
    mv = (us >= .149) & (us <= .601)
    vee = 2 * math.degrees(math.atan(abs(float(np.polyfit(us[mv] * L, out[mv], 1)[0]))))
    n = {"depth_mid_over_length": round(at(.45, .55), 3), "depth_chin_over_mid": round(at(.1, .15) / at(.45, .55), 2), "v_angle_deg": round(vee, 0)}
    print("FUSED", s["id"], n)
    print("FUSED depth", [[round(float(a), 2), round(float(b), 3)] for a, b in zip(us, D)])
    print("FUSED half ", [[round(float(a), 2), round(float(b / L), 3)] for a, b in zip(us, out)])
    row = {q: s[q] for q in ("id", "file", "animal", "type", "licence", "author", "title", "use")}
    row.update(numbers=n, extraction="fused: body only", profile={"u": [round(float(a), 2) for a in us], "depth_over_length": [round(float(a), 3) for a in D], "half_width_over_length": [round(float(a / L), 3) for a in out]})
    meas["specimens"] = [m for m in meas["specimens"] if m["id"] != s["id"]] + [row]
json.dump(meas, open(path, "w"), indent=1)
