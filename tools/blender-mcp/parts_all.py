"""One review file for the twelve redone parts (PARTS-all). Run headless after the three Godot exports:
  part_proof.gd -- all blender <dir>/exemplars      (ojo, pata, fauces, cuerno)
  part_proof.gd -- A blender <dir>/A                (pua, tail_spike, placa, cresta)
  valley_b_proof.gd -- x blender <dir>/B            (romo, jaw_nipper, tail_hammer, leg_sprinter)
  species_export.gd -- <dir>/species.json           (optional: the species lineup)
  blender -b --python tools/blender-mcp/parts_all.py -- <dir>
Writes <dir>/all.blend (solid viewport, vertex colours, camera framed on the whole grid) and <dir>/board.jpg (CPU render)."""
import json
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Vector

folder = Path(sys.argv[sys.argv.index("--") + 1])
ROT = {
    "ojo": (.05, .02, 0), "pata": (.68, -.57, 0), "fauces": (-.18, -.56, 0), "cuerno": (0, -1.32, -1.57),
    "pua": (-1.25, .6, 0), "tail_spike": (1.54, .12, -.18), "placa": (.48, .43, .23), "cresta": (0, -1.32, -1.57),
    "romo": (-.44, -.62, 0), "jaw_nipper": (1.26, -.43, 0), "tail_hammer": (2.03, .41, 0), "leg_sprinter": (.34, -.86, 0),
}
TITLE = {
    "ojo": "OJO · eye", "pata": "PATA · grip claw", "fauces": "FAUCES · mouth (PART-1, rejected, not in game)", "cuerno": "CUERNO · horn",
    "pua": "PÚA · spine", "tail_spike": "COLA · tail spike", "placa": "PLACA · plate", "cresta": "CRESTA · crest",
    "romo": "ROMO · boss", "jaw_nipper": "PINZA · jaw nipper", "tail_hammer": "MAZA · tail hammer", "leg_sprinter": "SPRINT · running leg",
}
ORDER = list(ROT)
specimens = []
for sub in ("exemplars", "A", "B"):
    specimens += json.loads((folder / sub / "parts.json").read_text())
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 16
scene.cycles.use_denoising = True
scene.cycles.denoiser = "OPENIMAGEDENOISE"
scene.cycles.denoising_use_gpu = False
scene.render.resolution_x = 1500
scene.render.resolution_y = 2600
scene.world = bpy.data.worlds.new("Slate")
scene.world.color = (.033, .054, .073)
scene.view_settings.view_transform = "AgX"
COL = 2.85
ROW = 2.19
X0 = -3.65
Y0 = 3.18
cx = X0 + COL * 1.5
cy = Y0 - ROW * (len(ORDER) - 1) / 2
bpy.ops.object.camera_add(location=(cx + .6, cy - .1, 40))
camera = scene.camera = bpy.context.object
camera.data.type = "ORTHO"
camera.data.ortho_scale = ROW * len(ORDER) + 3.2
camera.name = "Grid camera"
for pos, energy in [((-4, 6, 24), 90000), ((5, -2, 20), 50000), ((1, -20, 20), 60000)]:
    bpy.ops.object.light_add(type="AREA", location=(pos[0], pos[1] + cy, pos[2]))
    lamp = bpy.context.object
    lamp.data.energy = energy
    lamp.data.shape = "DISK"
    lamp.data.size = 18
    lamp.rotation_euler = (Vector((cx, cy, 0)) - lamp.location).to_track_quat("-Z", "Y").to_euler()


def label(text, x, y, size=.24, collection=None, align="CENTER"):
    bpy.ops.object.text_add(location=(x, y, 0))
    obj = bpy.context.object
    obj.name = "label: " + text
    obj.data.body = text
    obj.data.size = size
    obj.data.align_x = align
    obj.data.align_y = "CENTER"
    if collection:
        for c in list(obj.users_collection):
            c.objects.unlink(obj)
        collection.objects.link(obj)
    return obj


def pigment(piece, u, v):
    kind = piece["pupil"]
    factor = min(1, max(0, u))
    gain = 1
    if kind >= 0:
        a, b = [(.28, .28), (.125, .62), (.62, .18)][kind]
        if (u / a) ** 2 + (v / b) ** 2 < 1:
            return (.004, .005, .006, 1)
        factor = min(1, math.hypot(u, v))
        gain = (.85 + .15 * math.cos(38 * math.atan2(v, u))) * (1 if factor < .84 else .3)
    return tuple((gain * ((1 - factor) * base + factor * tip)) ** 2.2
                 for base, tip in zip(piece["base"], piece["tip"])) + (1,)


def add_piece(piece, group, rotation):
    mesh = bpy.data.meshes.new(piece["name"])
    indices = piece["idx"]
    mesh.from_pydata([rotation @ Vector(v[:3]) for v in piece["v"]], [],
                     [indices[k:k + 3] for k in range(0, len(indices), 3)])
    mesh.update()
    obj = bpy.data.objects.new(piece["name"], mesh)
    group.objects.link(obj)
    coords = [vertex[3:] for vertex in piece["v"]]
    if piece["pupil"] >= 0:
        bm = bmesh.new()
        bm.from_mesh(mesh)
        uv = bm.verts.layers.float_vector.new("Disc")
        for vert, (u, v) in zip(bm.verts, coords):
            vert[uv] = (u, v, 0)
        bmesh.ops.subdivide_edges(bm, edges=list(bm.edges), cuts=6, use_grid_fill=True)
        coords = [vert[uv][:2] for vert in bm.verts]
        bm.to_mesh(mesh)
        bm.free()
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    colors = mesh.color_attributes.new(name="Tissue", type="FLOAT_COLOR", domain="POINT")
    for slot, vertex in zip(colors.data, coords):
        slot.color = pigment(piece, *vertex)
    mesh.color_attributes.active_color = colors
    mesh.color_attributes.render_color_index = 0
    material = bpy.data.materials.new(piece["name"])
    material.use_nodes = True
    nodes = material.node_tree.nodes
    bsdf = nodes.get("Principled BSDF")
    attr = nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "Tissue"
    material.node_tree.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Specular IOR Level"].default_value = .12 if piece["pupil"] >= 0 else .45
    bsdf.inputs["Roughness"].default_value = .46 if piece["pupil"] >= 0 else .58
    mesh.materials.append(material)
    if piece["clear"]:
        obj.hide_render = True
        obj.hide_set(True)
    return obj


parts_coll = bpy.data.collections.new("PARTS · old beside A B C")
scene.collection.children.link(parts_coll)
for i, title in enumerate(["ANTES (old)", "A", "B", "C"]):
    label(title, X0 + COL * i, Y0 + 1.34, .31, parts_coll)
for r, key in enumerate(ORDER):
    label(TITLE[key], X0 - 1.78, Y0 - ROW * r, .17, parts_coll, "RIGHT")
for item in specimens:
    key = item["id"]
    row = ORDER.index(key)
    column = item["variant"] + 1
    tag = ["antes", "A", "B", "C"][column]
    group = bpy.data.collections.new(key + " · " + tag)
    parts_coll.children.link(group)
    rot = ROT[key]
    if key == "jaw_nipper" and column == 0:
        rot = (.32, -.93, 0)
    rotation = Euler(rot).to_matrix()
    objects = [add_piece(p, group, rotation) for p in item["pieces"]]
    points = [v.co for obj in objects for v in obj.data.vertices]
    lo = Vector(min(p[j] for p in points) for j in range(3))
    hi = Vector(max(p[j] for p in points) for j in range(3))
    factor = min(2.35 / (hi.x - lo.x), 1.84 / (hi.y - lo.y))
    center = Vector((X0 + COL * column, Y0 - ROW * row, 0))
    for obj in objects:
        obj.scale *= factor
        obj.location = center - (hi + lo) * (.5 * factor)
    label(key + " · " + tag, center.x, center.y - 1.0, .11, group)
label("PRIMIGENIA  /  PARTS-all  /  each cell is fitted on its own, so sizes are not comparable between cells; use the Godot sheets for scale",
      cx, Y0 - ROW * len(ORDER) + .9, .12, parts_coll)

# Species lineup (optional): the game's generated bodies, rest pose, exported by godot/creature/tools/species_export.gd.
species = folder / "species.json"
if species.exists():
    sp = bpy.data.collections.new("SPECIES · lineup, before (old parts) and after")
    scene.collection.children.link(sp)
    data = json.loads(species.read_text())
    ys = {"before": cy - ROW * 7.4, "after": cy - ROW * 7.4 - 5.2}
    x = X0 - 1.0 + COL * 4.6
    for item in data:
        group = bpy.data.collections.new(item["id"] + " · " + item["pass"])
        sp.children.link(group)
        rotation = Euler((math.pi / 2, 0, 0)).to_matrix()
        objects = [add_piece(p, group, rotation) for p in item["pieces"]]
        label(item["id"], item["x"] + X0 + COL * 4.8, ys[item["pass"]] - 1.6, .22, group)
        for obj in objects:
            obj.location.x += item["x"] + X0 + COL * 4.8
            obj.location.y += ys[item["pass"]] + 1.2
    label("before (main)", X0 + COL * 4.6, ys["before"] + 2.2, .3, sp, "LEFT")
    label("after (this branch)", X0 + COL * 4.6, ys["after"] + 2.2, .3, sp, "LEFT")

for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type == "VIEW_3D":
            space = area.spaces.active
            space.shading.type = "SOLID"
            space.shading.light = "STUDIO"
            space.shading.color_type = "VERTEX"
            space.shading.show_cavity = False
            space.overlay.show_overlays = False
            space.region_3d.view_perspective = "CAMERA"
            space.region_3d.view_camera_zoom = 0
scene.render.image_settings.file_format = "JPEG"
scene.render.image_settings.quality = 92
scene.render.filepath = str(folder / "board.jpg")
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(folder / "all.blend"), compress=True)
bpy.ops.render.render(write_still=True)
