"""One .blend per creature, for reviewing them one by one (default mouths, as the game draws them today).

  blender -b --python tools/blender_cast_single.py -- <glb dir> <out dir> <stills dir> [NN ...]

Writes <out dir>/NN-name.blend (creature alone at the origin on a ground disc, 1.8 m pole, name, sun, sky, one camera,
3D view saved in Material Preview on the same three-quarter view, textures packed), <stills dir>/NN-name.jpg (Workbench with
textures from that camera, never GPU) and <out dir>/LISTA.txt. With NN numbers only those are built (the list is always whole).
"""
import bpy, sys, os, json, math, glob
from mathutils import Vector, Euler

argv = sys.argv[sys.argv.index("--") + 1:]
GLB_DIR, OUT, STILLS = argv[0], os.path.abspath(argv[1]), os.path.abspath(argv[2])
ONLY = set(int(a) for a in argv[3:])

FIRST = ["e_first", "rondo", "zanco", "espinodo", "garfio", "merodeador", "a_grazer", "b_runner", "c_sprawler", "d_knuckle",
         "atalaya", "acechalunas", "babosa"]
LABELS = {
    "e_first": "Inicial (primer bucle)", "a_grazer": "Pastor", "b_runner": "Corredor", "c_sprawler": "Reptante",
    "d_knuckle": "Nudillos", "espinodo_jabali": "Espinodo jabali (viejo)", "flyer": "Planeador", "hatchling": "Cria",
}
SLUGS = {"e_first": "inicial", "a_grazer": "pastor", "b_runner": "corredor", "c_sprawler": "reptante", "d_knuckle": "nudillos",
         "espinodo_jabali": "espinodo-jabali", "flyer": "planeador", "hatchling": "cria"}
BASE_DIFF = "piel y colores horneados desde el juego; sin brillo/humedad, relieve de escamas ni hinchado de musculos"


def source_of(i):
    """The GLB of creature i as in the game now: a re-export from a newer main (prog/coll) wins over the first export."""
    newer = os.path.join(GLB_DIR, "..", "prog", "coll", i + ".glb")
    return newer if os.path.exists(newer) else os.path.join(GLB_DIR, i + ".glb")


def read_meta(i):
    with open(os.path.join(GLB_DIR, i + ".json")) as f:
        return json.load(f)


ids = [os.path.basename(p)[:-4] for p in glob.glob(os.path.join(GLB_DIR, "*.glb"))]
ids = [i for i in ids if not i.endswith("_new")]
ids.sort(key=lambda i: (FIRST.index(i) if i in FIRST else 100, i))
os.makedirs(OUT, exist_ok=True)
os.makedirs(STILLS, exist_ok=True)


def mat(name, rgb, rough=0.9, emit=0.0):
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


def add(obj_name, data, coll, loc=(0, 0, 0)):
    ob = bpy.data.objects.new(obj_name, data)
    ob.location = loc
    coll.objects.link(ob)
    return ob


def new_coll(name):
    c = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(c)
    return c


def move_to(ob, coll):
    for u in list(ob.users_collection):
        u.objects.unlink(ob)
    coll.objects.link(ob)


def cylinder(name, r, depth, loc, material, coll, selectable=True, verts=64):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=loc)
    ob = bpy.context.active_object
    ob.name = name
    ob.data.materials.append(material)
    move_to(ob, coll)
    ob.hide_select = not selectable
    return ob


def text(name, body, size, loc, material, coll, rot):
    cu = bpy.data.curves.new(name, "FONT")
    cu.body = body
    cu.size = size
    cu.align_x = "CENTER"
    ob = add(name, cu, coll, loc)
    ob.rotation_euler = rot
    cu.materials.append(material)
    return ob


def mesh_bounds(objs):
    dg = bpy.context.evaluated_depsgraph_get()
    pts = []
    for o in objs:
        if o.type != "MESH":
            continue
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        pts.extend(o.matrix_world @ v.co for v in me.vertices)
        ev.to_mesh_clear()
    lo = Vector(min(p[k] for p in pts) for k in range(3))
    hi = Vector(max(p[k] for p in pts) for k in range(3))
    return lo, hi, pts


def build(num, cid):
    meta = read_meta(cid)
    label = LABELS.get(cid, meta["name"])
    slug = SLUGS.get(cid, cid.replace("_", "-"))
    stem = "%02d-%s" % (num, slug)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scn = bpy.context.scene
    coll = new_coll(label)
    lc = bpy.context.view_layer.layer_collection.children[coll.name]
    bpy.context.view_layer.active_layer_collection = lc
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=source_of(cid))
    new = [o for o in bpy.data.objects if o not in before]
    for o in list(new):
        if o.type == "MESH" and o.parent is None and o.name.startswith("Icosphere"):   # importer's bone shape
            new.remove(o)
            bpy.data.objects.remove(o)
    for o in new:
        if o.type == "EMPTY":
            o.empty_display_size = 0.0005
        if o.type == "ARMATURE":
            o.hide_set(True)
    tops = [o for o in new if o.parent is None]
    bpy.context.view_layer.update()
    lo, hi, _ = mesh_bounds(new)
    # centred on the origin; the height is the game's (ground = 0) unless the rest pose goes well under it
    lift = -lo.z if lo.z < -0.05 else 0.0
    off = Vector((-(lo.x + hi.x) / 2, -(lo.y + hi.y) / 2, lift))
    for t in tops:
        t.location = t.location + off
        t.name = label
    bpy.context.view_layer.update()
    lo, hi, pts = mesh_bounds(new)
    size = hi - lo
    rad = max(size.x, size.y) * 0.5 + 0.2

    env = new_coll("escala, suelo y luz")
    ground = mat("suelo", (0.30, 0.36, 0.24))
    white = mat("texto", (0.95, 0.95, 0.92), 0.6, 0.4)
    red = mat("poste", (0.9, 0.15, 0.1), 0.5)
    ts = min(0.6, max(0.09, rad * 0.14))
    cylinder("suelo", rad, 0.04, (0, 0, -0.02), ground, env, False)
    px, py = rad + 0.25, 0.0
    cylinder("poste 1.8 m", 0.025, 1.8, (px, py, 0.9), red, env, True, 24)
    for z in (0.5, 1.0, 1.5, 1.8):
        cylinder("marca %s m" % z, 0.05, 0.03, (px, py, z), white, env, True, 24)
    cylinder("base poste", 0.2, 0.04, (px, py, -0.02), ground, env, False)
    text("etiqueta poste", "1,8 m", max(0.09, ts * 0.8), (px, py - 0.3, 0.01), white, env, (math.radians(62), 0, 0))
    name_ob = text("nombre", "%02d  %s" % (num, label), ts, (0, -rad - ts * 0.9, 0.01), white, env, (math.radians(62), 0, 0))

    sun_d = bpy.data.lights.new("sol", "SUN")
    sun_d.energy = 3.2
    sun_d.angle = math.radians(8)
    sun = add("sol", sun_d, env, (0, 0, max(8, hi.z + 3)))
    sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(-35))
    world = bpy.data.worlds.new("cielo")
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.55, 0.62, 0.72, 1)
    bg.inputs["Strength"].default_value = 0.9
    scn.world = world

    # ---- camera: three-quarter from the front (the creature faces -Y), fitted to the creature, pole and name
    az, el = math.radians(-42), math.radians(16)
    back = Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)))   # from target to camera
    rot = back.to_track_quat("Z", "Y")
    right, up = rot @ Vector((1, 0, 0)), rot @ Vector((0, 1, 0))
    lens, sensor, aspect = 60.0, 36.0, 16 / 10
    tx, ty = sensor / 2 / lens, sensor / 2 / lens / aspect
    want = pts + [name_ob.location + Vector((s * ts * len(name_ob.data.body) * 0.28, 0, 0)) for s in (-1, 1)]
    if hi.z > 0.9:
        want += [Vector((px, py, 1.85))]
    want += [Vector((px, py, 0))]
    us = [p.dot(right) for p in want]
    vs = [p.dot(up) for p in want]
    centre = (hi + lo) / 2
    target = centre + right * ((max(us) + min(us)) / 2 - centre.dot(right)) + up * ((max(vs) + min(vs)) / 2 - centre.dot(up))
    dist = 0.0
    for p in want:
        d = p - target
        dist = max(dist, d.dot(back) + max(abs(d.dot(right)) / tx, abs(d.dot(up)) / ty) * 1.08)
    cam_d = bpy.data.cameras.new("camara")
    cam_d.lens = lens
    cam_d.clip_start = 0.02
    cam_d.clip_end = 2000
    cam = add("camara", cam_d, env, target + back * dist)
    cam.rotation_euler = rot.to_euler()
    scn.camera = cam
    scn.render.resolution_x, scn.render.resolution_y = 1280, 800

    # ---- saved viewport
    n_view = 0
    for scr in bpy.data.screens:
        for area in scr.areas:
            if area.type == "VIEW_3D":
                for sp in area.spaces:
                    if sp.type == "VIEW_3D":
                        sp.shading.type = "MATERIAL"
                        sp.clip_start = 0.02
                        sp.clip_end = 2000
                        sp.lens = 50
                        sp.overlay.show_bones = False
                        r3 = sp.region_3d
                        r3.view_perspective = "PERSP"
                        r3.view_location = target
                        r3.view_rotation = rot
                        r3.view_distance = dist
                        n_view += 1

    # ---- check still (Workbench, CPU/software)
    scn.render.engine = "BLENDER_WORKBENCH"
    sh = scn.display.shading
    sh.light = "STUDIO"
    sh.color_type = "TEXTURE"
    sh.show_shadows = True
    scn.render.image_settings.file_format = "JPEG"
    scn.render.image_settings.quality = 85
    scn.render.filepath = os.path.join(STILLS, stem + ".jpg")
    bpy.ops.render.render(write_still=True)
    scn.render.engine = "BLENDER_EEVEE"

    bpy.ops.file.pack_all()
    bpy.context.preferences.filepaths.save_version = 0      # no .blend1 copies
    path = os.path.join(OUT, stem + ".blend")
    bpy.ops.wm.save_as_mainfile(filepath=path, compress=True)
    print("SINGLE %s views=%d size=%.2fx%.2fx%.2f minz=%.3f lift=%.3f KB=%d" % (stem, n_view, size.x, size.y, size.z, lo.z, lift, os.path.getsize(path) // 1024))


for n, cid in enumerate(ids, 1):
    if not ONLY or n in ONLY:
        build(n, cid)

# ---- the index
NOTES = {}
notes_file = os.path.join(os.path.dirname(os.path.abspath(__file__)), "blender_cast_notes.json")
if os.path.exists(notes_file):
    with open(notes_file) as f:
        NOTES = json.load(f)
with open(os.path.join(OUT, "LISTA.txt"), "w") as f:
    f.write("Criaturas para validar una a una. Abrir: blender <ruta>\n")
    f.write("En todas: %s.\n\n" % BASE_DIFF)
    for n, cid in enumerate(ids, 1):
        meta = read_meta(cid)
        stem = "%02d-%s" % (n, SLUGS.get(cid, cid.replace("_", "-")))
        f.write("%02d | %s | %s | %s\n" % (n, LABELS.get(cid, meta["name"]), os.path.join(OUT, stem + ".blend"),
                                           NOTES.get(cid, "solo las diferencias comunes")))
