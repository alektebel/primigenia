"""Build the creature review file for Blender from the GLBs of criaturas_export.py.
  blender -b --python tools/blender-mcp/criaturas_blend.py -- [dir]            # dir = build/parts-review/blender
  blender -b <dir>/criaturas.blend --python tools/blender-mcp/criaturas_blend.py -- [dir] check   # check renders only
Writes <dir>/criaturas.blend: 15 collections ("01 Rondo" ...), creatures on a ground plane in a row along X, two-version
creatures as a pair along Y (front: con cráneo, back: como está), a floating label per creature version, sun + fill, Material Preview.
`check` renders <dir>/check/overview.jpg and one close-up per creature (Cycles, CPU, small); it saves nothing."""
import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Euler, Vector

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
folder = Path(args[0]) if args and args[0] != "check" else Path.cwd() / "build/parts-review/blender"
CHECK = "check" in args
GAP = 3.0        # metres between the edges of neighbouring creatures
PAIR_GAP = 1.6   # metres between the two versions of one creature


def bounds(objs):
    lo = Vector((1e9,) * 3)
    hi = Vector((-1e9,) * 3)
    for o in objs:
        if o.type != "MESH":
            continue
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            lo = Vector(map(min, lo, w))
            hi = Vector(map(max, hi, w))
    return lo, hi


def look_rot(yaw_deg, pitch_deg):
    """Viewport rotation for a camera in front (-Y side), turned by yaw about Z, looking down by pitch."""
    return Euler((math.radians(90 - pitch_deg), 0, math.radians(yaw_deg)), "XYZ").to_quaternion()


def check_renders():
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 12
    sc.cycles.use_denoising = False
    sc.render.image_settings.file_format = "JPEG"
    outdir = folder / "check"
    outdir.mkdir(parents=True, exist_ok=True)
    cam_data = bpy.data.cameras.new("check")
    cam = bpy.data.objects.new("check", cam_data)
    sc.collection.objects.link(cam)
    sc.camera = cam

    def shoot(path, target, dist, yaw, pitch, w, h):
        q = look_rot(yaw, pitch)
        cam.rotation_euler = q.to_euler()
        cam.location = target + q @ Vector((0, 0, dist))
        sc.render.resolution_x, sc.render.resolution_y = w, h
        sc.render.filepath = str(path)
        bpy.ops.render.render(write_still=True)

    cols = [c for c in bpy.data.collections if c.name[:2].isdigit()]
    allb = bounds([o for c in cols for o in c.all_objects])
    ctr = (allb[0] + allb[1]) / 2
    cam_data.lens = 35
    cam_data.clip_end = 500
    shoot(outdir / "overview.jpg", ctr, (allb[1].x - allb[0].x) * 1.2, 0, 12, 1600, 500)
    cam_data.lens = 50
    for c in sorted(cols, key=lambda c: c.name):
        lo, hi = bounds([o for o in c.all_objects if not o.name.startswith("Etiqueta")])
        for o in cols:
            o.hide_render = o is not c
        hi.z += .8   # room for the label
        size = max(hi.x - lo.x, hi.y - lo.y, hi.z - lo.z)
        shoot(outdir / f"{c.name[:2]}-close.jpg", (lo + hi) / 2, size * 1.9, 28, 18, 800, 520)
    for o in cols:
        o.hide_render = False
    print("check renders in", outdir)


if CHECK:
    check_renders()
    sys.exit(0)

manifest = json.loads((folder / "glb/manifest.json").read_text())
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.unit_settings.system = "METRIC"

# ground and light live at the top level (not in a creature collection), so hiding a creature never hides them
mat_ground = bpy.data.materials.new("Suelo")
mat_ground.diffuse_color = (.30, .33, .27, 1)
mat_ground.use_nodes = True
mat_ground.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.30, .33, .27, 1)
mat_ground.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 1.0
mat_label = bpy.data.materials.new("Etiqueta")
mat_label.use_nodes = True
nt = mat_label.node_tree
nt.nodes.clear()
em = nt.nodes.new("ShaderNodeEmission")
em.inputs["Color"].default_value = (1, .93, .55, 1)
em.inputs["Strength"].default_value = 2.5
outn = nt.nodes.new("ShaderNodeOutputMaterial")
nt.links.new(em.outputs[0], outn.inputs[0])
mat_label.diffuse_color = (1, .93, .55, 1)

placed = []   # per creature: dict(n, name, coll, versions=[(label, empty, objs)])
for e in manifest:
    coll = bpy.data.collections.new(f"{e['n']:02d} {e['name']}")
    sc.collection.children.link(coll)
    vlist = []
    for v in e["versions"]:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(folder / "glb" / v["file"]))
        new = [o for o in bpy.data.objects if o not in before]
        roots = [o for o in new if o.parent is None]
        top = bpy.data.objects.new(f"{e['name']} · {v['label']}", None)   # one empty to move the creature
        top.empty_display_type = "PLAIN_AXES"
        top.empty_display_size = .3
        for r in roots:
            r.parent = top
        for o in new:
            for c in list(o.users_collection):
                c.objects.unlink(o)
            coll.objects.link(o)
        coll.objects.link(top)
        bpy.context.view_layer.update()
        for o in new:   # tidy names: parts keep their readable name, the glTF scene node empty goes
            if o.type == "EMPTY":
                o.name = f"{e['name']} · {v['label']} · nodo" if o.name.startswith(f"{e['n']:02d}-") else o.name
            else:
                o.data.name = o.name
        vlist.append((v["label"], top, new))
    placed.append({"n": e["n"], "name": e["name"], "coll": coll, "versions": vlist})

# layout: centred on the placement point; the pair's front version is "con cráneo"
x = 0.0
for p in placed:
    info = []
    for label, top, objs in p["versions"]:
        lo, hi = bounds(objs)
        info.append((label, top, objs, lo, hi))
    width = max(hi.x - lo.x for _, _, _, lo, hi in info)
    lsize = min(.4, max(.16, .12 * max(hi.z for _, _, _, _, hi in info)))
    width = max(width, .56 * lsize * max(len(f"{p['n']:02d} {p['name']}"), 12))   # the label never overlaps the neighbour's
    cx = x + width / 2
    order = sorted(info, key=lambda t: 0 if t[0] == "con cráneo" else 1)   # front (low Y) first
    y = 0.0
    for i, (label, top, objs, lo, hi) in enumerate(order):
        depth = hi.y - lo.y
        if i == 0:
            y = depth / 2
        top.location = (cx - (lo.x + hi.x) / 2, y - (lo.y + hi.y) / 2, 0)
        # the label hangs above the creature's top, facing the front
        height = hi.z
        two = len(p["versions"]) > 1
        txt = f"{p['n']:02d} {p['name']}" + (f"\n{label}" if two else "")
        cu = bpy.data.curves.new("Etiqueta", "FONT")
        cu.body = txt
        cu.align_x = "CENTER"
        cu.size = lsize
        cu.extrude = .01
        lab = bpy.data.objects.new(f"Etiqueta {p['n']:02d} {p['name']}" + (f" ({label})" if two else ""), cu)
        cu.materials.append(mat_label)
        lab.rotation_euler = (math.radians(90), 0, 0)
        lab.location = (cx, y, height + lsize * 1.1 + (lsize * .8 if two else 0))
        p["coll"].objects.link(lab)
        if i + 1 < len(order):
            nxt = order[i + 1]
            y += depth / 2 + PAIR_GAP + (nxt[4].y - nxt[3].y) / 2
    x += width + GAP
    p["cx"] = cx
bpy.context.view_layer.update()

allobjs = [o for p in placed for _, _, objs in p["versions"] for o in objs]
lo, hi = bounds(allobjs)
ground = bpy.data.objects.new("Suelo", bpy.data.meshes.new("Suelo"))
import bmesh  # noqa: E402
bm = bmesh.new()
mx, my = 6.0, 6.0
bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=1.0)
bm.to_mesh(ground.data)
bm.free()
ground.scale = ((hi.x - lo.x) / 2 + mx, (hi.y - lo.y) / 2 + my + 3, 1)
ground.location = ((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, -0.005)
ground.data.materials.append(mat_ground)
sc.collection.objects.link(ground)

sun = bpy.data.objects.new("Sol", bpy.data.lights.new("Sol", "SUN"))
sun.data.energy = 3.0
sun.data.angle = math.radians(8)
sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(35))
sun.location = (0, 0, 20)
sc.collection.objects.link(sun)
fill = bpy.data.objects.new("Luz de relleno", bpy.data.lights.new("Luz de relleno", "AREA"))
fill.data.energy = 4000
fill.data.shape = "SQUARE"
fill.data.size = max(hi.x - lo.x, 20)
fill.location = ((lo.x + hi.x) / 2, (lo.y + hi.y) / 2 - 6, 18)
sc.collection.objects.link(fill)

sc.world = bpy.data.worlds.new("Mundo neutro")
sc.world.color = (.5, .5, .5)
sc.world.use_nodes = True
bg = sc.world.node_tree.nodes["Background"]
bg.inputs["Color"].default_value = (.5, .5, .5, 1)
bg.inputs["Strength"].default_value = 1.0
sc.view_settings.view_transform = "Standard"

# viewport: Material Preview, framed on the first three creatures from a three-quarter angle, outliner and 3D view big
first = [p for p in placed[:3]]
flo, fhi = bounds([o for p in first for _, _, objs in p["versions"] for o in objs])
target = (flo + fhi) / 2
dist = max(fhi.x - flo.x, fhi.y - flo.y) * 1.25
for scr in bpy.data.screens:
    for area in scr.areas:
        if area.type == "VIEW_3D":
            sp = area.spaces.active
            sp.shading.type = "MATERIAL"
            sp.shading.use_scene_lights = True
            sp.shading.use_scene_world = True
            sp.clip_end = 1000
            sp.clip_start = .05
            r3 = sp.region_3d
            r3.view_perspective = "PERSP"
            r3.view_rotation = look_rot(32, 22)
            r3.view_location = target
            r3.view_distance = dist
            sp.lens = 40
        elif area.type == "OUTLINER":
            area.spaces.active.show_restrict_column_viewport = True

for im in bpy.data.images:
    if not im.packed_file and im.source == "FILE":
        im.pack()
(folder).mkdir(parents=True, exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=str(folder / "criaturas.blend"), relative_remap=True, compress=True)
print("saved", folder / "criaturas.blend")
