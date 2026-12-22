"""Assemble the exported creature GLBs into one beginner-friendly .blend.

  blender -b --python tools/blender_cast_assemble.py -- <glb dir> <out.blend> [--stills <dir>]

Reads <glb dir>/<id>.glb (+ <id>.json from the Godot export, name and aabb). Writes:
  - one collection per creature (hide / show it in the Outliner), creature on a small ground disc, name label in front
  - a 1.8 m pole for scale, sun + soft world light
  - one camera per creature (cam_<Name>, front three-quarter) and cam_TODAS (the whole cast)
  - the saved viewport: Material Preview, looking at the whole cast. Textures are packed.
With --stills it also renders a Workbench overview still for checking, never GPU (close stills: blender_cast_single.py).
Changes in the .blend never touch the game.
"""
import bpy, sys, os, json, math, glob
from mathutils import Vector, Matrix, Euler

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
GLB_DIR, OUT = argv[0], argv[1]
STILLS = argv[argv.index("--stills") + 1] if "--stills" in argv else None

# id -> label shown in Blender
LABELS = {
    "a_grazer": "Pastor (inicial A)", "b_runner": "Corredor (inicial B)", "c_sprawler": "Reptante (inicial C)",
    "d_knuckle": "Nudillos (inicial D)", "e_first": "Primer bucle (inicial E)", "espinodo_jabali": "Espinodo jabali (viejo)",
    "flyer": "Planeador", "hatchling": "Cria (hatchling)", "brujula": "Brujula", "babosa": "Babosa", "acechalunas": "Acechalunas",
    "merodeador": "Merodeador", "rondo": "Rondo", "zanco": "Zanco", "espinodo": "Espinodo", "garfio": "Garfio", "corona": "Corona",
    "cuarteta": "Cuarteta", "aguijon": "Aguijon", "tizon": "Tizon", "vinagron": "Vinagron",
}
ORDER = ["rondo", "zanco", "espinodo", "garfio", "e_first", "merodeador", "a_grazer", "b_runner", "c_sprawler", "d_knuckle",
         "atalaya", "acechalunas", "babosa", "hatchling", "brujula", "corona", "cuarteta", "flyer", "espinodo_jabali"]


def label_of(i):
    return LABELS.get(i, i.capitalize())


# ------------------------------------------------------------------ scene reset
bpy.ops.wm.read_factory_settings(use_empty=True)
scn = bpy.context.scene
scn.unit_settings.system = "METRIC"
root_coll = scn.collection

ids = []
for p in sorted(glob.glob(os.path.join(GLB_DIR, "*.glb"))):
    ids.append(os.path.basename(p)[:-4])
base_ids = sorted(set(i[:-4] if i.endswith("_new") else i for i in ids),
                  key=lambda i: (ORDER.index(i) if i in ORDER else 100, i))


def world_bbox(objs):
    lo = Vector((1e9,) * 3)
    hi = Vector((-1e9,) * 3)
    dg = bpy.context.evaluated_depsgraph_get()
    for o in objs:
        if o.type != "MESH":
            continue
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            lo = Vector((min(lo[k], w[k]) for k in range(3)))
            hi = Vector((max(hi[k], w[k]) for k in range(3)))
    return lo, hi


def new_coll(name, parent=None):
    c = bpy.data.collections.new(name)
    (parent or root_coll).children.link(c)
    return c


def layer_coll(c):
    def find(lc):
        if lc.collection == c:
            return lc
        for ch in lc.children:
            r = find(ch)
            if r:
                return r
    return find(bpy.context.view_layer.layer_collection)


def import_one(path, name, coll):
    before = set(bpy.data.objects)
    bpy.context.view_layer.active_layer_collection = layer_coll(coll)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    for o in list(new):
        if o.type == "MESH" and o.parent is None and o.name.startswith("Icosphere"):   # the importer's bone shape, not part of the creature
            bpy.data.objects.remove(o)
            new.remove(o)
    for o in new:
        if o.type == "EMPTY":
            o.empty_display_size = 0.0005      # the glTF node empties: invisible clutter
        if o.type == "ARMATURE":
            o.hide_set(True)                   # bones stay inside, the skin still follows them
    tops = [o for o in new if o.parent is None]
    return new, tops


# ------------------------------------------------------------------ materials for disc / text / pole
def flat_mat(name, rgb, rough=0.9, emit=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = (*rgb, 1)
        b.inputs["Emission Strength"].default_value = emit
    m.diffuse_color = (*rgb, 1)
    return m


M_GROUND = flat_mat("suelo", (0.30, 0.36, 0.24))
M_TEXT = flat_mat("texto", (0.95, 0.95, 0.92), 0.6, 0.4)
M_POLE = flat_mat("poste", (0.9, 0.15, 0.1), 0.5)
M_POLE2 = flat_mat("poste_blanco", (0.95, 0.95, 0.95), 0.5)
M_GRID = flat_mat("suelo_general", (0.16, 0.18, 0.14))


def make_text(name, body, size, loc, coll, rot=(math.radians(62), 0, 0)):
    cu = bpy.data.curves.new(name, "FONT")
    cu.body = body
    cu.size = size
    cu.align_x = "CENTER"
    cu.extrude = 0.01
    ob = bpy.data.objects.new(name, cu)
    ob.location = loc
    ob.rotation_euler = rot
    ob.data.materials.append(M_TEXT)
    coll.objects.link(ob)
    return ob


# ------------------------------------------------------------------ import everything
cast = []   # dicts
top = new_coll("CRIATURAS")
for bid in base_ids:
    variants = [(bid, ""), (bid + "_new", " (bocas nuevas)")]
    for vid, suf in variants:
        p = os.path.join(GLB_DIR, vid + ".glb")
        newer = os.path.join(GLB_DIR, "..", "prog", "coll", vid + ".glb")   # a re-export from a newer main wins
        if os.path.exists(newer):
            p = newer
        if not os.path.exists(p):
            continue
        label = label_of(bid) + suf
        coll = new_coll(label, top)
        new, tops = import_one(p, label, coll)
        meshes = [o for o in new if o.type == "MESH"]
        lo, hi = world_bbox(meshes)
        # rename the root so the Outliner reads as the creature
        for t in tops:
            t.name = label
        cast.append({"id": vid, "label": label, "coll": coll, "tops": tops, "objs": new, "lo": lo, "hi": hi,
                     "w": hi.x - lo.x, "l": hi.y - lo.y, "h": hi.z - lo.z})
        print("IMPORTED", label, [round(v, 2) for v in (hi - lo)], len(new), "objects")

# ------------------------------------------------------------------ layout: flowing rows, giants in their own rows at the back
ROW_W = 40.0
GAP = 1.2
for c in cast:
    c["rad"] = max(c["w"], c["l"]) * 0.5 + 0.35
    c["ry"] = c["rad"]
    if c["l"] > 12 and c["l"] > 3 * c["w"]:   # a very long body lies across the row, so it does not push the cast apart
        mid = (c["lo"] + c["hi"]) * 0.5
        turn = Matrix.Translation((mid.x, mid.y, 0)) @ Matrix.Rotation(math.radians(90), 4, "Z") @ Matrix.Translation((-mid.x, -mid.y, 0))
        for t_ in c["tops"]:
            t_.matrix_world = turn @ t_.matrix_world
        bpy.context.view_layer.update()
        c["lo"], c["hi"] = world_bbox([o for o in c["objs"] if o.type == "MESH"])
        c["ry"] = c["w"] * 0.5 + 0.8
        c["w"], c["l"] = c["l"], c["w"]
normal = [c for c in cast if c["rad"] * 2 < 7.5]
giants = [c for c in cast if c["rad"] * 2 >= 7.5]
rows_l = []
for group in (normal, giants):
    row, wsum = [], 0.0
    for c in group:
        need = c["rad"] * 2 + GAP
        if row and wsum + need > ROW_W:
            rows_l.append(row)
            row, wsum = [], 0.0
        row.append(c)
        wsum += need
    if row:
        rows_l.append(row)
ycur = 0.0
for row in rows_l:
    rmax = max(c["ry"] for c in row)
    cy = ycur - rmax
    xcur = 0.0
    for c in row:
        cx = xcur + c["rad"]
        xcur += c["rad"] * 2 + GAP
        c["pos"] = Vector((cx, cy, 0))
        mid = (c["lo"] + c["hi"]) * 0.5
        off = Vector((cx - mid.x, cy - mid.y, 0))
        for t_ in c["tops"]:
            t_.location = t_.location + off
    ycur -= rmax * 2 + 2.4
bpy.context.view_layer.update()
for c in cast:
    lo, hi = world_bbox([o for o in c["objs"] if o.type == "MESH"])
    c["lo"], c["hi"] = lo, hi
    rad = c["rad"]
    cx, cy = c["pos"].x, c["pos"].y
    # ground disc, its top face at z = 0
    bpy.ops.mesh.primitive_cylinder_add(vertices=64, radius=rad, depth=0.05, location=(cx, cy, -0.025))
    d = bpy.context.active_object
    d.name = "suelo " + c["label"]
    d.scale.y = c["ry"] / rad
    d.data.materials.append(M_GROUND)
    for u in list(d.users_collection):
        u.objects.unlink(d)
    c["coll"].objects.link(d)
    d.hide_select = True
    # label under it (in front: -Y)
    ts = min(0.6, max(0.14, rad * 0.16))
    make_text("etiqueta " + c["label"], c["label"], ts, (cx, cy - c["ry"] - ts * 1.1, 0.02), c["coll"])
cell = max(c["rad"] for c in normal) * 2 + GAP

# ------------------------------------------------------------------ scale pole (1.8 m) at the left of the first row
coll_scale = new_coll("ESCALA 1.8 m")
px, py = -2.2, rows_l[0][0]["pos"].y
bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.03, depth=1.8, location=(px, py, 0.9))
pole = bpy.context.active_object
pole.name = "poste 1.8 m"
pole.data.materials.append(M_POLE)
for u in list(pole.users_collection):
    u.objects.unlink(pole)
coll_scale.objects.link(pole)
for z in (0.5, 1.0, 1.5):
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.045, depth=0.04, location=(px, py, z))
    tk = bpy.context.active_object
    tk.name = f"marca {z} m"
    tk.data.materials.append(M_POLE2)
    for u in list(tk.users_collection):
        u.objects.unlink(tk)
    coll_scale.objects.link(tk)
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.07, location=(px, py, 1.87))
bs = bpy.context.active_object
bs.name = "punta 1.8 m"
bs.data.materials.append(M_POLE)
for u in list(bs.users_collection):
    u.objects.unlink(bs)
coll_scale.objects.link(bs)
bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=0.55, depth=0.05, location=(px, py, -0.025))
pd = bpy.context.active_object
pd.name = "suelo poste"
pd.data.materials.append(M_GROUND)
for u in list(pd.users_collection):
    u.objects.unlink(pd)
coll_scale.objects.link(pd)
make_text("etiqueta poste", "persona 1,8 m", 0.2, (px, py - 0.85, 0.02), coll_scale)

# ------------------------------------------------------------------ big ground, light, world
coll_env = new_coll("LUZ Y SUELO")
gx0 = min([c["pos"].x - c["rad"] for c in cast] + [px - 1]) - 2.0
gx1 = max(c["pos"].x + c["rad"] for c in cast) + 2.0
gy0 = min(c["pos"].y - c["ry"] for c in cast) - 3.0
gy1 = max(c["pos"].y + c["ry"] for c in cast) + 2.0
bpy.ops.mesh.primitive_plane_add(size=1, location=((gx0 + gx1) / 2, (gy0 + gy1) / 2, -0.06))
gp = bpy.context.active_object
gp.scale = (gx1 - gx0, gy1 - gy0, 1)
gp.name = "suelo general"
gp.data.materials.append(M_GRID)
gp.hide_select = True
for u in list(gp.users_collection):
    u.objects.unlink(gp)
coll_env.objects.link(gp)

sun_d = bpy.data.lights.new("sol", "SUN")
sun_d.energy = 3.2
sun_d.angle = math.radians(8)
sun = bpy.data.objects.new("sol", sun_d)
sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(-35))
sun.location = (0, 0, 20)
coll_env.objects.link(sun)

world = bpy.data.worlds.new("cielo")
world.use_nodes = True
bg = world.node_tree.nodes["Background"]
bg.inputs["Color"].default_value = (0.55, 0.62, 0.72, 1)
bg.inputs["Strength"].default_value = 0.9
scn.world = world

# ------------------------------------------------------------------ cameras
coll_cam = new_coll("CAMARAS")


def look_at(obj, target):
    d = Vector(target) - obj.location
    obj.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


def add_cam(name, loc, target, lens=50, clip_end=2000):
    cd = bpy.data.cameras.new(name)
    cd.lens = lens
    cd.clip_start = 0.03
    cd.clip_end = clip_end
    co = bpy.data.objects.new(name, cd)
    co.location = loc
    coll_cam.objects.link(co)
    look_at(co, target)
    return co


sensor = 36.0
for c in cast:
    mid = (c["lo"] + c["hi"]) * 0.5
    size = max(c["w"], c["l"], c["h"])
    fov = 2 * math.atan(sensor / 2 / 50.0)
    dist = size * 0.5 / math.tan(fov / 2) * 1.45 + size * 0.4
    # three-quarter from the creature's front-left, a little above
    ang = math.radians(-55)   # from -Y towards -X
    loc = Vector((mid.x + math.sin(ang) * dist * math.cos(math.radians(14)),
                  mid.y - math.cos(ang) * dist * math.cos(math.radians(14)),
                  mid.z + dist * math.sin(math.radians(14))))
    cam = add_cam("cam_" + c["label"], loc, mid)
    c["cam"] = cam
    c["center"] = mid

cx_all, cy_all = (gx0 + gx1) / 2, (gy0 + gy1) / 2
scn.render.resolution_x, scn.render.resolution_y = 1600, 900
aspect = 16 / 9
LENS_ALL = 24.0
hfov = 2 * math.atan(sensor / 2 / LENS_ALL)
vfov = 2 * math.atan((sensor / aspect) / 2 / LENS_ALL)
tilt = math.radians(42)
width = gx1 - gx0
depth = gy1 - gy0
dist_all = max(width / 2 / math.tan(hfov / 2), (depth * math.sin(tilt) + 6) / 2 / math.tan(vfov / 2)) * 1.08
all_loc = Vector((cx_all, cy_all - dist_all * math.cos(tilt), dist_all * math.sin(tilt)))
cam_all = add_cam("cam_TODAS", all_loc, (cx_all, cy_all, 0.0), lens=LENS_ALL)
scn.camera = cam_all
bpy.context.view_layer.update()

# ------------------------------------------------------------------ the saved viewport
for scr in bpy.data.screens:
    for area in scr.areas:
        if area.type == "VIEW_3D":
            for sp in area.spaces:
                if sp.type == "VIEW_3D":
                    sp.shading.type = "MATERIAL"
                    sp.clip_start = 0.02
                    sp.clip_end = 3000
                    sp.overlay.show_extras = True
                    sp.overlay.show_bones = False
                    r3 = sp.region_3d
                    r3.view_perspective = "PERSP"
                    r3.view_location = Vector((cx_all, cy_all, 0.0))
                    r3.view_distance = dist_all
                    r3.view_rotation = Euler((math.radians(90 - 42), 0, 0), "XYZ").to_quaternion()

# ------------------------------------------------------------------ pack and save (or stills)
if STILLS:
    os.makedirs(STILLS, exist_ok=True)
    scn.render.engine = "BLENDER_WORKBENCH"
    sh = scn.display.shading
    sh.light = "STUDIO"
    sh.color_type = "TEXTURE"
    sh.show_shadows = True
    sh.show_cavity = False
    scn.render.image_settings.file_format = "JPEG"
    scn.render.image_settings.quality = 88

    def shot(cam, path, res=(1280, 800)):
        scn.camera = cam
        scn.render.resolution_x, scn.render.resolution_y = res
        scn.render.filepath = path
        bpy.ops.render.render(write_still=True)

    shot(cam_all, os.path.join(STILLS, "00-todas.jpg"), (1920, 1080))
    scn.render.engine = "BLENDER_EEVEE"
    scn.camera = cam_all
    scn.render.resolution_x, scn.render.resolution_y = 1600, 900

bpy.ops.file.pack_all()
os.makedirs(os.path.dirname(OUT), exist_ok=True)
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=OUT, compress=True)
print("SAVED", OUT, os.path.getsize(OUT) // 1024, "KB;", len(cast), "creatures")
