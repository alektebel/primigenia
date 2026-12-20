"""General skull section extractor (any skull, landmarks in a small JSON), same output format as papio.py.

blender -noaudio -b --factory-startup --python tools/blender-mcp/skull_sections.py -- <landmarks.json> <out.gd>

Landmarks JSON (all optional except glb):
  glb        path of the scan (outside the repo, read only)
  jaw        "upper" or "lower"
  stations   number of transverse sections, default 13
  start,stop where the sections begin and end, as fractions of the skull length measured from the tip
             (start nearer the cheek, stop at the tip: 0.62 -> 0.0 means 62% of the length back from the tip to the tip)
  flip_long  true if the auto-detected tip end is wrong (the tip is the narrower end)
  flip_up    true if the auto-detected dorsal side is wrong (the vault is taller than the snout)
  exclude_below  mm below the dental plane to ignore (canine crowns), default 6
  unit_len   the lengths are rescaled so start..stop spans this many mm (default 78, the baboon's), so the warps stay comparable
Output rows: [left, right, depth] in mm, like papio_sections.gd (depth = height of the jaw above the dental plane).
"""
import json, sys
import bpy
import numpy as np

args = sys.argv[sys.argv.index("--") + 1:]
cfg = json.load(open(args[0]))
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(cfg["glb"]))
obj = next(o for o in bpy.context.scene.objects if o.type == "MESH")
mesh = obj.data
xyz = np.empty(len(mesh.vertices) * 3, np.float32)
mesh.vertices.foreach_get("co", xyz)
xyz = xyz.reshape(-1, 3) @ np.array(obj.matrix_world)[:3, :3].T
xyz = xyz * 1000.0   # glb metres -> mm
xyz -= xyz.mean(0)
# principal axes: long, lateral, vertical (by variance), made right handed
u, s, vt = np.linalg.svd(xyz[::40], full_matrices=False)
long_, lat, up = vt[0], vt[1], np.cross(vt[0], vt[1])
# vertical axis = the smallest-variance axis is not always vertical for a skull; the lateral one is the widest of the remaining
a, b, c = xyz @ long_, xyz @ lat, xyz @ up
# tip = the narrower end
lo, hi = np.percentile(a, [2, 98])
def width(sel):
    return np.ptp(b[sel]) if sel.any() else 0
n_lo = width((a < lo + .15 * (hi - lo)))
n_hi = width((a > hi - .15 * (hi - lo)))
if (n_hi > n_lo) != bool(cfg.get("flip_long", False)):
    a = -a
a -= a.max()   # tip at 0, rest negative
# dorsal side: the vault (rear) departs further from the snout's mean height
front = a > a.min() * .35
rear = a < a.min() * .7
zm = np.median(c[front])
if abs(c[rear].max() - zm) < abs(c[rear].min() - zm):
    c = -c
if cfg.get("flip_up", False):
    c = -c
length = -a.min()
# dental plane = low percentile of the muzzle body heights
plane = np.percentile(c[front], 5)
stations = int(cfg.get("stations", 13))
start, stop = float(cfg.get("start", .62)), float(cfg.get("stop", 0.0))
k = float(cfg.get("unit_len", 78)) / ((start - stop) * length)
rows = []
for f in np.linspace(start, stop, stations):
    z0 = -f * length
    slab = np.abs(a - z0) < .012 * length
    slab &= c > plane + float(cfg.get("exclude_below", 6))   # skip canine crowns hanging under the plane
    left, right = np.percentile(b[slab], [1, 99])
    mid = (left + right) / 2
    height = np.percentile(c[slab], 99) - plane
    rows.append([round(float((left - mid) * k), 2), round(float((right - mid) * k), 2), round(float(height * k), 2)])
name = cfg.get("name", "SECTIONS")
text = "const %s := %s\n" % (name, json.dumps(rows))
open(args[1], "w").write(text)
print(text, "length_mm", length)
