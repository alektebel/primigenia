"""One .blend per creature with its versions side by side: a week ago, in the game today, and work not merged yet.

  blender -b --python tools/blender_cast_progress.py -- <blender-cast dir> <stills dir> [NN ...]

Reads <dir>/glb (today, default mouths) and <dir>/prog/<key>/<id>.glb (blender_cast_progress_export.sh). A column that is
identical to "today" (same geometry, placement and textures) is left out and today's caption says so.
Writes <dir>/progreso/NN-name.blend and <stills dir>/NN-name.jpg (Workbench, never GPU). Numbering as blender_cast_single.py.
"""
import bpy, sys, os, json, math, glob, hashlib, struct, textwrap
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:]
BASE, STILLS = os.path.abspath(argv[0]), os.path.abspath(argv[1])
ONLY = set(int(a) for a in argv[2:])
OUT = os.path.join(BASE, "progreso")
with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "blender_cast_progress_notes.json")) as f:
    NOTES = json.load(f)

# the same names and numbers as blender_cast_single.py
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "blender_cast_single.py")).read()
shared = {}
exec(src[src.index("FIRST = ["):src.index("def read_meta")], shared)
FIRST, LABELS, SLUGS = shared["FIRST"], shared["LABELS"], shared["SLUGS"]

# key, column title, what it is
VERSIONS = [
    ("all-fixes", "Antes (hace una semana)", "como estaba antes de unir especies, orejas, pies y ojos"),
    ("today", "En el juego hoy", "lo que hay en el juego ahora"),
    ("mouth", "En curso: boca nueva", "cráneo y dientes nuevos, sin integrar"),
    ("size", "En curso: tamaño 80 %", "más pequeño, sin integrar"),
    ("coll", "Ahora: choques arreglados", "ya unido al juego: piezas recolocadas para no atravesarse"),
]


def path_of(key, cid):
    return os.path.join(BASE, "glb" if key == "today" else os.path.join("prog", key), cid + ".glb")


def signature(path):
    """Geometry, textures (the binary chunk) and where each node sits (to 1 mm)."""
    with open(path, "rb") as f:
        data = f.read()
    jl = struct.unpack("<I", data[12:16])[0]
    j = json.loads(data[20:20 + jl])
    h = hashlib.sha256(data[20 + jl + 8:])
    for n in j.get("nodes", []):
        h.update(repr([[round(v, 3) for v in n.get(k, [])] for k in ("translation", "rotation", "scale")]).encode())
    return h.hexdigest()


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


def move_to(ob, coll):
    for u in list(ob.users_collection):
        u.objects.unlink(ob)
    coll.objects.link(ob)


def new_coll(name):
    c = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(c)
    return c


def cylinder(name, r, depth, loc, material, coll, selectable=True, verts=64):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=loc)
    ob = bpy.context.active_object
    ob.name = name
    ob.data.materials.append(material)
    move_to(ob, coll)
    ob.hide_select = not selectable
    return ob


TILT = (math.radians(62), 0, 0)
YAW = -48.0


def text(name, body, size, loc, material, coll, rot=TILT):
    cu = bpy.data.curves.new(name, "FONT")
    cu.body = body
    cu.size = size
    cu.align_x = "CENTER"
    cu.align_y = "TOP"
    ob = bpy.data.objects.new(name, cu)
    ob.location = loc
    ob.rotation_euler = rot
    cu.materials.append(material)
    coll.objects.link(ob)
    return ob


def bounds(objs):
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


def fit_camera(pts, az, el, lens=60.0, aspect=16 / 10):
    az, el = math.radians(az), math.radians(el)
    back = Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)))
    rot = back.to_track_quat("Z", "Y")
    right, up = rot @ Vector((1, 0, 0)), rot @ Vector((0, 1, 0))
    tx = 36.0 / 2 / lens
    ty = tx / aspect
    lo = Vector(min(p[k] for p in pts) for k in range(3))
    hi = Vector(max(p[k] for p in pts) for k in range(3))
    c = (lo + hi) / 2
    us = [p.dot(right) for p in pts]
    vs = [p.dot(up) for p in pts]
    target = c + right * ((max(us) + min(us)) / 2 - c.dot(right)) + up * ((max(vs) + min(vs)) / 2 - c.dot(up))
    dist = max((p - target).dot(back) + max(abs((p - target).dot(right)) / tx, abs((p - target).dot(up)) / ty) * 1.06 for p in pts)
    return target, rot, back, dist


def add_cam(name, fit, coll, lens=60.0):
    target, rot, back, dist = fit
    cd = bpy.data.cameras.new(name)
    cd.lens = lens
    cd.clip_start = 0.02
    cd.clip_end = 3000
    ob = bpy.data.objects.new(name, cd)
    ob.location = target + back * dist
    ob.rotation_euler = rot.to_euler()
    coll.objects.link(ob)
    return ob


def import_version(path, label):
    coll = new_coll(label)
    bpy.context.view_layer.active_layer_collection = bpy.context.view_layer.layer_collection.children[coll.name]
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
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
    for t in tops:
        t.name = label
    bpy.context.view_layer.update()
    return coll, new, tops


def build(num, cid):
    today = path_of("today", cid)
    with open(today[:-4] + ".json") as f:
        meta = json.load(f)
    label = LABELS.get(cid, meta["name"])
    stem = "%02d-%s" % (num, SLUGS.get(cid, cid.replace("_", "-")))
    ref = signature(today)
    cols, same = [], []
    for key, title, what in VERSIONS:
        p = path_of(key, cid)
        if not os.path.exists(p):
            continue
        if key != "today" and signature(p) == ref:
            same.append(title)
            continue
        cols.append([key, title, what, p])
    merged = any(c[0] == "coll" for c in cols)   # the collision fixes are in the game now: "today" is the state just before
    for c in cols:
        if c[0] == "today" and merged:
            c[1], c[2] = "Antes de los choques", "en el juego hoy, antes de unir el arreglo"
        if c[0] == "today" and same:
            parts = []
            if VERSIONS[0][1] in same:
                parts.append("igual que hace una semana")
            others = [t.replace("En curso: ", "").replace("Ahora: ", "") for t in same if t != VERSIONS[0][1]]
            if others:
                parts.append("sin cambios con: " + ", ".join(others))
            c[2] += "; " + "; ".join(parts)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scn = bpy.context.scene
    items = []
    for key, title, what, p in cols:
        coll, new, tops = import_version(p, title)
        lo, hi, _ = bounds(new)
        items.append({"key": key, "title": title, "what": what, "coll": coll, "new": new, "tops": tops, "lo": lo, "hi": hi})
    # one size for every disc, so the row reads at one scale
    rad = max(max(i["hi"].x - i["lo"].x, i["hi"].y - i["lo"].y) for i in items) * 0.5 + 0.15
    rad = max(rad, 0.75)
    step = rad * 2 + max(0.3, rad * 0.2)
    # turned a little so the row view sees each head in three quarters
    for it in items:
        c = (it["lo"] + it["hi"]) / 2
        turn = Matrix.Translation((c.x, c.y, 0)) @ Matrix.Rotation(math.radians(YAW), 4, "Z") @ Matrix.Translation((-c.x, -c.y, 0))
        for o in it["tops"]:
            o.matrix_world = turn @ o.matrix_world
        bpy.context.view_layer.update()
        it["lo"], it["hi"], _ = bounds(it["new"])
    rad = max(max(i["hi"].x - i["lo"].x, i["hi"].y - i["lo"].y) for i in items) * 0.5 + 0.15
    rad = max(rad, 0.75)
    step = rad * 2 + max(0.3, rad * 0.2)
    ground = mat("suelo", (0.30, 0.36, 0.24))
    white = mat("texto", (0.95, 0.95, 0.92), 0.6, 0.6)
    yellow = mat("titulo", (1.0, 0.8, 0.25), 0.6, 0.6)
    red = mat("poste", (0.9, 0.15, 0.1), 0.5)
    env = new_coll("escala, texto, camaras y luz")
    every = []
    for n, it in enumerate(items):
        x = (n - (len(items) - 1) / 2) * step
        lift = -it["lo"].z if it["lo"].z < -0.05 else 0.0
        off = Vector((x - (it["lo"].x + it["hi"].x) / 2, -(it["lo"].y + it["hi"].y) / 2, lift))
        for t in it["tops"]:
            t.location = t.location + off
        bpy.context.view_layer.update()
        _, _, pts = bounds(it["new"])
        it["pts"] = pts
        it["x"] = x
        every += pts
        cylinder("suelo " + it["title"], rad, 0.04, (x, 0, -0.02), ground, it["coll"], False)
        ts = rad * 0.14
        head = text("titulo " + it["title"], it["title"], ts, (x, -rad - ts * 0.4, ts), yellow, it["coll"])
        cap = text("pie " + it["title"], textwrap.fill(it["what"], 34), ts * 0.6, (x, -rad - ts * 1.6, 0.01), white, it["coll"])
        bpy.context.view_layer.update()
        it["textpts"] = [o.matrix_world @ Vector(c) for o in (head, cap) for c in o.bound_box]

    left = items[0]["x"] - rad - 0.35
    cylinder("poste 1.8 m", 0.03, 1.8, (left, 0, 0.9), red, env, True, 24)
    for z in (0.5, 1.0, 1.5, 1.8):
        cylinder("marca %s m" % z, 0.06, 0.035, (left, 0, z), white, env, True, 24)
    text("etiqueta poste", "1,8 m", rad * 0.1, (left, -0.35, 0.15), white, env)

    unchanged = VERSIONS[0][1] in same
    note = NOTES.get(cid, {"cambios": "Su aspecto es igual que hace una semana." if unchanged else "Compara las columnas de izquierda a derecha.",
                           "pendiente": "Ojos menos saltones, si tiene ojos."})
    lines = ["%02d  %s" % (num, label)]
    common = [] if unchanged else [NOTES["_common"].split(" Pendiente")[0]]
    for part in ["Qué cambió: " + note["cambios"], *common, "Pendiente: " + note["pendiente"]]:
        lines += textwrap.wrap(part, 78)
    width = step * len(items)
    ts = max(width, rad * 3.2) / 52
    front = min(p.y for it in items for p in it["textpts"])
    block = text("resumen", "\n".join(lines), ts, (0, front - max(ts * 3.5, rad * 0.6), 0.01), white, env, (math.radians(35), 0, 0))
    bpy.context.view_layer.update()
    block_pts = [block.matrix_world @ Vector(c) for c in block.bound_box]

    sun_d = bpy.data.lights.new("sol", "SUN")
    sun_d.energy = 3.2
    sun_d.angle = math.radians(8)
    sun = bpy.data.objects.new("sol", sun_d)
    sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(-35))
    env.objects.link(sun)
    world = bpy.data.worlds.new("cielo")
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.55, 0.62, 0.72, 1)
    bg.inputs["Strength"].default_value = 0.9
    scn.world = world

    want = every + [p for it in items for p in it["textpts"]] + block_pts + [Vector((left, 0, 1.85)), Vector((left - 0.2, 0, 0))]
    fit = fit_camera(want, -14, 22)
    cam_row = add_cam("camara FILA", fit, env)
    for n, it in enumerate(items, 1):
        add_cam("camara %d %s" % (n, it["title"]), fit_camera(it["pts"] + it["textpts"], -10, 16), env)
    scn.camera = cam_row
    scn.render.resolution_x, scn.render.resolution_y = 1600, 1000

    target, rot, back, dist = fit
    for scr in bpy.data.screens:
        for area in scr.areas:
            if area.type == "VIEW_3D":
                for sp in area.spaces:
                    if sp.type == "VIEW_3D":
                        sp.shading.type = "MATERIAL"
                        sp.clip_start = 0.02
                        sp.clip_end = 3000
                        sp.lens = 50
                        sp.overlay.show_bones = False
                        r3 = sp.region_3d
                        r3.view_perspective = "PERSP"
                        r3.view_location = target
                        r3.view_rotation = rot
                        r3.view_distance = dist

    scn.render.engine = "BLENDER_WORKBENCH"
    sh = scn.display.shading
    sh.light = "STUDIO"
    sh.color_type = "TEXTURE"
    sh.show_shadows = True
    scn.render.image_settings.file_format = "JPEG"
    scn.render.image_settings.quality = 85
    scn.render.filepath = os.path.join(STILLS, stem + ".jpg")
    bpy.ops.render.render(write_still=True)
    if os.environ.get("CHECK_DIR"):   # a close still from each version's camera, for checking only
        for o in [o for o in env.objects if o.type == "CAMERA" and o != cam_row]:
            scn.camera = o
            scn.render.filepath = os.path.join(os.environ["CHECK_DIR"], stem + "-" + o.name.split()[1] + ".jpg")
            bpy.ops.render.render(write_still=True)
        scn.camera = cam_row
    scn.render.engine = "BLENDER_EEVEE"

    bpy.ops.file.pack_all()
    bpy.context.preferences.filepaths.save_version = 0
    path = os.path.join(OUT, stem + ".blend")
    bpy.ops.wm.save_as_mainfile(filepath=path, compress=True)
    print("PROGRESS %s columns=%s same=%s KB=%d" % (stem, [c[0] for c in cols], same, os.path.getsize(path) // 1024))


os.makedirs(OUT, exist_ok=True)
os.makedirs(STILLS, exist_ok=True)
ids = [os.path.basename(p)[:-4] for p in glob.glob(os.path.join(BASE, "glb", "*.glb"))]
ids = sorted((i for i in ids if not i.endswith("_new")), key=lambda i: (FIRST.index(i) if i in FIRST else 100, i))
for n, cid in enumerate(ids, 1):
    if not ONLY or n in ONLY:
        build(n, cid)

with open(os.path.join(OUT, "LISTA.txt"), "w") as f:
    f.write("Evolucion de cada criatura (versiones lado a lado, de izquierda a derecha). Abrir: blender <ruta>\n\n")
    for p in sorted(glob.glob(os.path.join(OUT, "*.blend"))):
        f.write("%s | %s\n" % (os.path.basename(p)[:-6], p))
