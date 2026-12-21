"""Probe a big skull .glb: join the mesh chunks of each parent, decimate hard, render clay views along the three world axes.
  blender -b --python-use-system-env -P tools/skulls/big_probe.py -- <path.glb> <out_dir> <tris_per_group>"""
import sys, os, bpy, bmesh
a = sys.argv[sys.argv.index("--") + 1:]
path, out, tris = a[0], a[1], int(a[2])
os.makedirs(out, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=path)
groups = {}
for o in bpy.data.objects:
    if o.type == "MESH":
        groups.setdefault(o.name if os.environ.get("BYOBJ") else (o.parent.name if o.parent else o.name), []).append(o)
print("GROUPS", {k: (len(v), sum(len(x.data.polygons) for x in v)) for k, v in groups.items()})
res = []
for k, objs in groups.items():
    bm = bmesh.new()
    for o in objs:
        t = bmesh.new(); t.from_mesh(o.data); t.transform(o.matrix_world)
        tm = bpy.data.meshes.new("t"); t.to_mesh(tm); t.free(); bm.from_mesh(tm)
    n0 = len(bm.faces)
    d = max(v.co.length for v in bm.verts) * 2e-6
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=d)
    me = bpy.data.meshes.new(k); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(k, me); bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    m = ob.modifiers.new("d", "DECIMATE"); m.ratio = min(1.0, tris / max(1, len(me.polygons)))
    bpy.ops.object.modifier_apply(modifier="d")
    print("GROUP", k, "faces", n0, "->", len(ob.data.polygons))
    res.append(ob)
for o in list(bpy.data.objects):
    if o not in res: bpy.data.objects.remove(o, do_unlink=True)
import mathutils, math
sc = bpy.context.scene; sc.render.engine = "BLENDER_WORKBENCH"; sc.render.resolution_x = sc.render.resolution_y = 420
sc.display.shading.light = "STUDIO"; sc.display.shading.color_type = "OBJECT"
cols = [(.9, .85, .7, 1), (.5, .7, .95, 1), (.9, .5, .5, 1)]
for i, o in enumerate(res): o.color = cols[i % 3]
allc = [o.matrix_world @ mathutils.Vector(c) for o in res for c in o.bound_box]
mn = mathutils.Vector([min(v[i] for v in allc) for i in range(3)]); mx = mathutils.Vector([max(v[i] for v in allc) for i in range(3)])
print("BBOX", list(mn), list(mx))
ctr = (mn + mx) / 2; sz = max(mx - mn)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = "ORTHO"; cam.data.ortho_scale = sz * 1.15; cam.data.clip_end = 1e7
for name, dirv, up in (("posX", (1, 0, 0), (0, 0, 1)), ("negX", (-1, 0, 0), (0, 0, 1)), ("posY", (0, 1, 0), (0, 0, 1)), ("negY", (0, -1, 0), (0, 0, 1)), ("posZ", (0, 0, 1), (0, 1, 0)), ("negZ", (0, 0, -1), (0, 1, 0))):
    d = mathutils.Vector(dirv)
    cam.location = ctr + d * sz * 3
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(out, name + ".png"); bpy.ops.render.render(write_still=True)
