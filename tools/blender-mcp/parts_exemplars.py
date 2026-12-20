"""Inspect Godot parts in Blender. Run headless after part_proof.gd -- all blender <dir>."""
import json
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Vector

folder = Path(sys.argv[sys.argv.index("--") + 1])
specimens = json.loads((folder / "parts.json").read_text())
lot_a = specimens[0]["id"] == "pua"
valley_b = specimens[0]["id"] == "romo"
rows = list(dict.fromkeys(item["id"] for item in specimens))
titles = ["PÚA", "COLA", "PLACA", "CRESTA"] if lot_a else ["ROMO", "PINZA", "MAZA", "SPRINT"] if valley_b else ["OJO", "GARRA", "FAUCES", "CUERNO"]
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 24
scene.cycles.use_denoising = True
scene.cycles.denoiser = "OPENIMAGEDENOISE"
scene.cycles.denoising_use_gpu = False
scene.render.resolution_x = 1440
scene.render.resolution_y = 1080
scene.render.resolution_percentage = 100
scene.world = bpy.data.worlds.new("Slate")
scene.world.color = (.033, .054, .073)
scene.view_settings.view_transform = "AgX"
bpy.ops.object.camera_add(location=(0, 0, 14))
camera = scene.camera = bpy.context.object
camera.data.type = "ORTHO"
camera.data.ortho_scale = 13.4
for pos, energy in [((-4, 6, 8), 1250), ((5, -2, 6), 740), ((1, 5, -3), 950)]:
    bpy.ops.object.light_add(type="AREA", location=pos)
    lamp = bpy.context.object
    lamp.data.energy = energy
    lamp.data.shape = "DISK"
    lamp.data.size = 6
    lamp.rotation_euler = (-lamp.location).to_track_quat("-Z", "Y").to_euler()


def label(text, x, y, size=.24):
    bpy.ops.object.text_add(location=(x, y, 0))
    obj = bpy.context.object
    obj.name = text
    obj.data.body = text
    obj.data.size = size
    obj.data.align_x = "CENTER"
    obj.data.align_y = "CENTER"


def pigment(piece, u, v):
    kind = piece["pupil"]
    factor = min(1, max(0, u))
    gain = 1
    if kind >= 0:
        a, b = [(.28, .28), (.125, .62), (.62, .18)][kind]
        if (u/a)**2 + (v/b)**2 < 1:
            return (.004, .005, .006, 1)
        factor = min(1, math.hypot(u, v))
        gain = (.85 + .15*math.cos(38*math.atan2(v, u))) * (1 if factor < .84 else .3)
    return tuple((gain*((1-factor)*base + factor*tip))**2.2
                 for base, tip in zip(piece["base"], piece["tip"])) + (1,)


def add_piece(piece, group, rotation):
    mesh = bpy.data.meshes.new(piece["name"])
    indices = piece["idx"]
    mesh.from_pydata([rotation @ Vector(v[:3]) for v in piece["v"]], [],
                     [indices[k:k+3] for k in range(0, len(indices), 3)])
    mesh.update()
    obj = bpy.data.objects.new(piece["name"], mesh)
    group.objects.link(obj)
    # Split the flat triangles only for vertex-colour sampling of the procedural pupil.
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
    mesh.polygons.foreach_set("use_smooth", [True]*len(mesh.polygons))
    colors = mesh.color_attributes.new(name="Tissue", type="FLOAT_COLOR", domain="POINT")
    for slot, vertex in zip(colors.data, coords):
        slot.color = pigment(piece, *vertex)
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
        obj.hide_set(True)  # solid-mode inspection keeps the iris visible
    return obj


for i, title in enumerate(["ANTES", "A", "B", "C"]):
    label(title, -3.65 + 2.85*i, 4.52, .31)
for i, title in enumerate(titles):
    label(title, -5.84, 3.18 - 2.19*i)
for item in specimens:
    key = item["id"]
    row = rows.index(key)
    column = item["variant"] + 1
    group = bpy.data.collections.new(key + " · " + ["antes", "A", "B", "C"][column])
    scene.collection.children.link(group)
    rotation = Euler([(.05, .02, 0), (.68, -.57, 0), (-.18, -.56, 0), (0, -1.32, -1.57)][row]).to_matrix()
    if lot_a:
        rotation = Euler([(-1.25, .6, 0), (1.54, .12, -.18), (.48, .43, .23), (0, -1.32, -1.57)][row]).to_matrix()
    if valley_b:
        rotation = Euler([(-.44, -.62, 0), (1.26, -.43, 0), (2.03, .41, 0), (.34, -.86, 0)][row]).to_matrix()
        if row == 1 and column == 0:
            rotation = Euler((.32, -.93, 0)).to_matrix()
    objects = [add_piece(p, group, rotation) for p in item["pieces"]]
    points = [v.co for obj in objects for v in obj.data.vertices]
    lo = Vector(min(p[j] for p in points) for j in range(3))
    hi = Vector(max(p[j] for p in points) for j in range(3))
    factor = min(2.35/(hi.x-lo.x), 1.84/(hi.y-lo.y))
    center = Vector((-3.65 + 2.85*column, 3.18 - 2.19*row, 0))
    for obj in objects:
        obj.scale *= factor
        obj.location = center - (hi+lo)*(.5*factor)
label("PRIMIGENIA    /    " + ("PART-2 A" if lot_a else "PART-2 B" if valley_b else "PART-1") + "                                      Escala individual por pieza", 0, -4.64, .19)
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type == "VIEW_3D":
            space = area.spaces.active
            space.overlay.show_overlays = False
            space.shading.color_type = "VERTEX"
            space.region_3d.view_perspective = "CAMERA"
            space.region_3d.view_camera_zoom = 0
scene.render.image_settings.file_format = "JPEG"
scene.render.image_settings.quality = 94
scene.render.filepath = str(folder / "board.jpg")
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(folder / ("A.blend" if lot_a else "B.blend" if valley_b else "parts-exemplars.blend")), compress=True)
bpy.ops.render.render(write_still=True)
