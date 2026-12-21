"""CPU inspection of the procedural mouth. Input from part_proof and fauces_proof."""
import json
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

out = Path(sys.argv[sys.argv.index("--") + 1])
baseline = json.loads((out / "baseline.json").read_text())
old = next(p for p in baseline if p["id"] == "fauces" and p["variant"] == 1)
forms = [old] + json.loads((out / "fauces-board.json").read_text())
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 16
scene.cycles.use_denoising = True
scene.cycles.denoiser = "OPENIMAGEDENOISE"
scene.cycles.denoising_use_gpu = False
scene.render.resolution_x, scene.render.resolution_y = 1800, 1152
scene.render.resolution_percentage = 100
scene.world = bpy.data.worlds.new("Slate")
scene.world.color = (.042, .064, .084)
bpy.ops.object.camera_add(location=(0, 0, 18))
camera = scene.camera = bpy.context.object
camera.data.type = "ORTHO"
camera.data.ortho_scale = 16
for pos, power in [((-5, 6, 9), 1650), ((6, -3, 7), 970), ((0, 6, -4), 1700)]:
    bpy.ops.object.light_add(type="AREA", location=pos)
    lamp = bpy.context.object
    lamp.data.energy = power
    lamp.data.shape = "DISK"
    lamp.data.size = 7
    lamp.rotation_euler = (-lamp.location).to_track_quat("-Z", "Y").to_euler()
atlas = bpy.data.images.load(str(Path(__file__).resolve().parents[2] /
                                 "godot/creature/assets/parts/papio_normal.png"))
atlas.colorspace_settings.name = "Non-Color"
atlas.pack()


def label(title, x, y, size=.23):
    bpy.ops.object.text_add(location=(x, y, 0))
    obj = bpy.context.object
    obj.name = obj.data.body = title
    obj.data.size = size
    obj.data.align_x = obj.data.align_y = "CENTER"


def piece_mesh(p):
    name = p["name"].split("/")[-1]
    mesh = bpy.data.meshes.new(name)
    idx = p["idx"]
    mesh.from_pydata([v[:3] for v in p["v"]], [], [idx[i:i+3] for i in range(0, len(idx), 3)])
    mesh.update()
    mesh.polygons.foreach_set("use_smooth", [True]*len(mesh.polygons))
    if "normals" in p:
        mesh.normals_split_custom_set_from_vertices(p["normals"])
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = .39 if "Gum" in name or "Tooth" in name else .56
    colors = mesh.color_attributes.new(name="Tissue", type="FLOAT_COLOR", domain="POINT")
    for slot, v in zip(colors.data, p["v"]):
        u = max(0, min(1, v[3]))
        slot.color = tuple(((1-u)*a + u*b)**2.2 for a, b in zip(p["base"], p["tip"])) + (1,)
    attr = nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "Tissue"
    links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
    if name in ("MaxillaGum", "MandibleGum"):
        uv = mesh.uv_layers.new()
        for loop in mesh.loops:
            u, v = p["v"][loop.vertex_index][3:]
            uv.data[loop.index].uv = (u, 1-v)
        texture = nodes.new("ShaderNodeTexImage")
        texture.image = atlas
        normal = nodes.new("ShaderNodeNormalMap")
        normal.inputs["Strength"].default_value = .32
        links.new(texture.outputs["Color"], normal.inputs["Color"])
        links.new(normal.outputs["Normal"], bsdf.inputs["Normal"])
    mesh.materials.append(material)
    return mesh


for col, (title, item) in enumerate(zip(["PART-1", "A   /   12", "B   /   8", "C   /   16"], forms)):
    x = -4.95 + 3.64*col
    label(title, x, 4.52, .29)
    tilt = .69 if col else .55
    upright = Matrix.Rotation(-tilt, 3, "X")
    parts = [(p, piece_mesh(p)) for p in item["pieces"]]
    if col:
        pivot = Vector(item["pivot"])
    else:
        # PART-1 cheek half-width is .89 r on form B.
        cheek = next(m for p, m in parts if m.name == "Cheeks")
        pivot = upright.inverted() @ Vector((0, -.29*max(v.co.x for v in cheek.vertices)/.89, 0))
    for row, (view, yaw, gape) in enumerate([("3/4", -.69, 0), ("PERFIL", -1.5708, 0),
                                              ("ABIERTA", -1.19, .42)]):
        y = 2.92 - row*2.88
        if not col:
            label(view, -7.29, y, .18)
        group = bpy.data.collections.new(title + " · " + view)
        scene.collection.children.link(group)
        mount = bpy.data.objects.new("Muzzle", None)
        hinge = bpy.data.objects.new("jaw", None)
        group.objects.link(mount)
        group.objects.link(hinge)
        hinge.parent = mount
        hinge.location = pivot
        hinge.rotation_euler.x = gape
        rotation = Matrix.Rotation(yaw, 3, "Y") @ upright
        mount.rotation_euler = rotation.to_euler()
        points = []
        for p, mesh in parts:
            obj = bpy.data.objects.new(mesh.name, mesh)
            group.objects.link(obj)
            moving = "/jaw/" in p["name"]
            obj.parent = hinge if moving else mount
            if moving:
                obj.location = -pivot
            for v in mesh.vertices:
                co = pivot + hinge.rotation_euler.to_matrix() @ (v.co-pivot) if moving else v.co
                points.append(rotation @ co)
        lo = Vector(min(v[j] for v in points) for j in range(3))
        hi = Vector(max(v[j] for v in points) for j in range(3))
        scale = min(3.24/(hi.x-lo.x), 2.47/(hi.y-lo.y))
        mount.scale *= scale
        mount.location = Vector((x, y, 0)) - (hi+lo)*(.5*scale)
label("PRIMIGENIA     /     PART-2 C       ·       FAUCES                          Dientes por variante      /      Escala individual", 0, -4.69, .18)
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type == "VIEW_3D":
            space = area.spaces.active
            space.overlay.show_overlays = False
            space.shading.color_type = "VERTEX"
            space.region_3d.view_perspective = "CAMERA"
scene.render.image_settings.file_format = "JPEG"
scene.render.image_settings.quality = 95
scene.render.filepath = str(out / "board.jpg")
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(out / "C.blend"), compress=True)
bpy.ops.render.render(write_still=True)
