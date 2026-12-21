"""List the mesh nodes of a skull .glb (names, triangles, bounding box, materials). Blender -b only.
  blender -b --python-use-system-env -P tools/skulls/list_nodes.py -- <path.glb>"""
import sys, bpy
path = sys.argv[sys.argv.index("--") + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=path)
for o in bpy.data.objects:
    if o.type != "MESH":
        print("OBJ", o.name, o.type); continue
    me = o.data
    me.calc_loop_triangles()
    bb = [o.matrix_world @ __import__("mathutils").Vector(c) for c in o.bound_box]
    mn = [min(v[i] for v in bb) for i in range(3)]; mx = [max(v[i] for v in bb) for i in range(3)]
    print("MESH", repr(o.name), "tris", len(me.loop_triangles), "verts", len(me.vertices), "min", [round(x,3) for x in mn], "max", [round(x,3) for x in mx], "mats", [m.name for m in me.materials], "parent", o.parent.name if o.parent else None)
