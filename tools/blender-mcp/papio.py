"""Rebuild Fauces cross sections and tangent detail in Blender from the CC0 Smithsonian GLBs."""
from pathlib import Path
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

SCANS = Path.home() / "Desarrollo/cpore-refs/scans/smithsonian"
OUT = Path(__file__).resolve().parents[2] / "godot/creature/assets/parts"


def cut(kind):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(next((SCANS / ("papio-" + kind)).glob("*.glb"))))
    obj = next(o for o in bpy.context.scene.objects if o.type == "MESH")
    mesh = obj.data
    xyz = np.empty(len(mesh.vertices)*3, np.float32)
    mesh.vertices.foreach_get("co", xyz)
    xyz = xyz.reshape(-1, 3) @ np.array(obj.matrix_world)[:3, :3].T
    xyz -= (xyz.max(0)+xyz.min(0))/2
    x, z, y = xyz.T
    if kind == "cranium":
        z *= -1
        y[:] = 40 - y - .30*z
    else:
        y[:] = -y - .10*z - 4
    indices = np.empty(len(mesh.polygons)*3, np.int32)
    mesh.polygons.foreach_get("vertices", indices)
    faces = indices.reshape(-1, 3)
    rear = 24 if kind == "cranium" else -25
    faces = faces[(z[faces] > rear).all(axis=1)]
    tree = BVHTree.FromPolygons(xyz.tolist(), faces.tolist(), all_triangles=True)
    # Transverse retopology stations. Keep the two sides separate, softening scan noise.
    upper = kind == "cranium"
    start, stop = (26, 104) if upper else (-19, 46)
    profile = []
    for z0 in np.linspace(start, stop, 13):
        slab = abs(z-z0) < 1.7
        # Exclude the long canine crowns from the facial envelope.
        if upper:
            slab &= y > -6
        left, right = np.percentile(x[slab], [1, 99])
        height = np.percentile(y[slab] if upper else -y[slab], 99)
        profile.append([left, right, height])
    # Bake lateral relief into two atlas strips. Subtract the broad envelope
    # already represented by the loft so a tooth flank doesn't light twice.
    field = np.zeros((128, 256))
    for j, t in enumerate(np.linspace(0, 1, 128)):
        h = 18-34*t if upper else 3-30*t
        for i, d in enumerate(np.linspace(start, stop, 256)):
            hit = tree.ray_cast((50, d, h), (-1, 0, 0))[0]
            if hit and hit.x > 0:
                field[j, i] = hit.x
    smooth = field.copy()
    for _ in range(24):
        pad = np.pad(smooth, 1, mode="edge")
        smooth = (pad[1:-1, :-2]+pad[1:-1, 2:]+pad[:-2, 1:-1]+pad[2:, 1:-1])*.25
    dy, dx = np.gradient(field-smooth, .25, (stop-start)/255)
    normals = np.stack([dx, dy, np.ones_like(dx)], axis=2)
    normals[:, :, :2] = np.clip(normals[:, :, :2], -.85, .85)
    normals[field == 0] = [0, 0, 1]
    # Posterior articular heads are the laterally flared ends behind the rami.
    condyle = None
    if not upper:
        heads = (z < -39) & (abs(x) > 27)
        condyle = [round(float(np.percentile(y[heads], 95)), 2),
                   round(float((np.median(z[heads])-start)/(stop-start)), 4)]
    return np.round(profile, 2).tolist(), normals/np.linalg.norm(normals, axis=2, keepdims=True), condyle


upper, a, _ = cut("cranium")
lower, b, pivot = cut("mandible")
(OUT / "papio_sections.gd").write_text(
    "extends RefCounted\n## Millimetres [left, right, depth] from tools/blender-mcp/papio.py.\n"
    f"const MAXILLA := {upper}\nconst MANDIBLE := {lower}\n"
    f"const CONDYLE := Vector2({pivot[0]}, {pivot[1]}) # height (mm), offset in jaw lengths\n")
atlas = bpy.data.images.new("Papio", width=256, height=256, alpha=False, float_buffer=False)
atlas.colorspace_settings.name = "Non-Color"
rgba = np.ones((256, 256, 4), np.float32)
rgba[:, :, :3] = np.vstack([a, b])[::-1]*.5+.5
atlas.pixels.foreach_set(rgba.ravel())
atlas.filepath_raw = str(OUT / "papio_normal.png")
atlas.file_format = "PNG"
atlas.save()
