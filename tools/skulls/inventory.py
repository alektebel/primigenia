"""Inventory of the 35 skulls of "Lowpoly animal skulls - 1": per mesh the connected pieces (a lower jaw is usually its own
island), triangle counts, size, and three clay renders (side, front, below). Blender -b only; the .glb is only read.
  blender -b --python-use-system-env -P tools/skulls/inventory.py -- <path.glb> <out_dir>
Writes <out_dir>/inventory.json and <out_dir>/<name>_{side,front,below}.png (Workbench clay, flat light)."""
import sys, os, json, math
import bpy, bmesh
from mathutils import Vector

path, out = sys.argv[sys.argv.index("--") + 1:][:2]
os.makedirs(out, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=path)
meshes = sorted([o for o in bpy.data.objects if o.type == "MESH"], key=lambda o: o.name)

def islands(me):
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)   # the glTF import splits vertices at UV seams
    bm.verts.ensure_lookup_table()
    seen = set(); res = []
    for f in bm.faces:
        if f.index in seen: continue
        stack = [f]; comp = []; seen.add(f.index)
        while stack:
            cur = stack.pop(); comp.append(cur)
            for e in cur.edges:
                for g in e.link_faces:
                    if g.index not in seen:
                        seen.add(g.index); stack.append(g)
        vs = {v for c in comp for v in c.verts}
        xs = [v.co.x for v in vs]; ys = [v.co.y for v in vs]; zs = [v.co.z for v in vs]
        res.append({"tris": sum(len(c.verts) - 2 for c in comp), "min": [min(xs), min(ys), min(zs)], "max": [max(xs), max(ys), max(zs)]})
    bm.free()
    return sorted(res, key=lambda r: -r["tris"])

scene = bpy.context.scene
scene.render.engine = "BLENDER_WORKBENCH"
scene.display.shading.light = "STUDIO"
scene.display.shading.color_type = "SINGLE"
scene.display.shading.single_color = (0.85, 0.82, 0.74)
scene.render.resolution_x = scene.render.resolution_y = 360
scene.render.film_transparent = False
w = bpy.data.worlds.new("w"); w.use_nodes = False; w.color = (0.12, 0.12, 0.13); scene.world = w
cam_d = bpy.data.cameras.new("c"); cam_d.type = "ORTHO"; cam_d.clip_end = 1e7; cam_d.clip_start = 1
cam = bpy.data.objects.new("c", cam_d); scene.collection.objects.link(cam); scene.camera = cam

data = []
for o in meshes:
    me = o.data
    me.calc_loop_triangles()
    isl = islands(me)
    mn = [min(v.co[i] for v in me.vertices) for i in range(3)]; mx = [max(v.co[i] for v in me.vertices) for i in range(3)]
    sz = [mx[i] - mn[i] for i in range(3)]
    name = o.name.split("_0")[0] if False else o.parent.name if o.parent else o.name
    k = max(o.matrix_world.to_scale())
    data.append({"name": name, "node": o.name, "tris": len(me.loop_triangles), "scale": k, "size_xyz": [a * k for a in sz], "islands": isl})
    for m in meshes: m.hide_render = (m is not o)
    c = (Vector(mn) + Vector(mx)) * .5
    wc = o.matrix_world @ c
    ext = max(sz) * 0.62 * max(o.matrix_world.to_scale())
    cam_d.ortho_scale = ext * 2
    d = 400 * max(o.matrix_world.to_scale())
    for view, direction in (("side", Vector((1, 0, 0))), ("front", Vector((0, -1, 0))), ("below", Vector((0, 0, -1)))):
        cam.location = wc + direction * d
        look = (wc - cam.location).normalized()
        cam.rotation_euler = look.to_track_quat("-Z", "Y").to_euler()
        if view == "below":
            cam.rotation_euler = (math.pi, 0, 0)
        scene.render.filepath = os.path.join(out, f"{name}_{view}.png")
        bpy.ops.render.render(write_still=True)
    # sagittal half: the inside of the left half, to see whether a lower jaw is there
    h = o.copy(); h.data = o.data.copy(); scene.collection.objects.link(h)
    bm = bmesh.new(); bm.from_mesh(h.data)
    bm.transform(h.matrix_world); h.matrix_world = __import__("mathutils").Matrix.Identity(4)
    cx = wc.x
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(cx, 0, 0), plane_no=(1, 0, 0), clear_outer=True, clear_inner=False)
    bm.to_mesh(h.data); bm.free()
    for m in meshes: m.hide_render = True
    cam.location = wc + Vector((1, 0, 0)) * d
    cam.rotation_euler = (wc - cam.location).normalized().to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(out, f"{name}_half.png")
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(h)
    print("DONE", name, [i["tris"] for i in isl][:4])
json.dump(data, open(os.path.join(out, "inventory.json"), "w"), indent=1)
