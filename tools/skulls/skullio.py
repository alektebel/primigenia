"""Shared pieces of the skull converter (Blender python). Not run on its own.

Frame of every derived skull ("mouth frame", the same one fauces.gd builds in): +Z toward the nose, +Y up, X lateral, right-handed.
The source skulls lie with the nose on -Y and the top on +Z, so (x, y, z) -> (x, z, -y).
"""
import bpy, bmesh, math, json
import numpy as np


def load_oriented(path, node):
    """The mesh of `node` in the mouth frame, source units (about millimetres): (verts (n,3) float64, faces (m,3) int)."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    o = bpy.data.objects[node]
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bm.transform(o.matrix_world)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4)   # the glTF import splits vertices at UV seams
    for v in bm.verts:
        x, y, z = v.co
        v.co = (x, z, -y)
    bm.verts.ensure_lookup_table(); bm.faces.ensure_lookup_table()
    verts = np.array([v.co[:] for v in bm.verts], dtype=np.float64)
    faces = np.array([[v.index for v in f.verts] for f in bm.faces if len(f.verts) == 3], dtype=np.int64)
    bm.free()
    return verts, faces


def load_groups(path, groups, axes, pre_tris):
    """Big scans (many chunk meshes): join the chunks of each group, decimate hard, orient. `groups` = {"upper": {"parent": name} or {"nodes": [..]}, "lower": ...}.
    `axes` = [i, j, k] with sign: mouth x = sign*src[i] ... given as 3 strings like "y", "z", "x" (mouth x, y, z from source axes; a leading "-" negates).
    Returns {group: (verts, faces)} in the mouth frame, source units."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    out = {}
    for gname, gs in groups.items():
        objs = [o for o in bpy.data.objects if o.type == "MESH" and ((gs.get("parent") and o.parent and o.parent.name == gs["parent"]) or o.name in gs.get("nodes", []))]
        bm = bmesh.new()
        for o in objs:
            t = bmesh.new(); t.from_mesh(o.data); t.transform(o.matrix_world)
            tm = bpy.data.meshes.new("t"); t.to_mesh(tm); t.free(); bm.from_mesh(tm)
        d = max(v.co.length for v in bm.verts) * 2e-6
        bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=d)
        me = bpy.data.meshes.new(gname); bm.to_mesh(me); bm.free()
        ob = bpy.data.objects.new(gname, me); bpy.context.scene.collection.objects.link(ob)
        bpy.context.view_layer.objects.active = ob
        m = ob.modifiers.new("d", "DECIMATE"); m.ratio = min(1.0, pre_tris / max(1, len(me.polygons)))
        bpy.ops.object.modifier_apply(modifier="d")
        bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.triangulate(bm, faces=bm.faces[:])
        bm.verts.ensure_lookup_table(); bm.faces.ensure_lookup_table()
        src = np.array([v.co[:] for v in bm.verts], dtype=np.float64)
        faces = np.array([[v.index for v in f.verts] for f in bm.faces], dtype=np.int64)
        bm.free()
        cols = []
        for a in axes:
            sg = -1.0 if a.startswith("-") else 1.0
            cols.append(sg * src[:, "xyz".index(a.lstrip("-"))])
        out[gname] = (np.stack(cols, 1), faces)
    return out


def island_split(n, faces):
    """Connected components of the triangle list: label per face (0 = largest)."""
    parent = list(range(n))
    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    for f in faces:
        a, b, c = find(f[0]), find(f[1]), find(f[2])
        parent[b] = a
        parent[find(c)] = a
    roots = np.array([find(f[0]) for f in faces])
    uniq, counts = np.unique(roots, return_counts=True)
    order = uniq[np.argsort(-counts)]
    lab = {r: i for i, r in enumerate(order)}
    return np.array([lab[r] for r in roots])


def compact(verts, faces):
    """Drop unused vertices: (verts, faces, old index of each new vertex)."""
    used = np.unique(faces)
    remap = -np.ones(len(verts), dtype=np.int64)
    remap[used] = np.arange(len(used))
    return verts[used], remap[faces], used


def point_in_poly(pts, poly):
    """Even-odd test of (n,2) points in a polygon (k,2)."""
    x, y = pts[:, 0], pts[:, 1]
    inside = np.zeros(len(pts), dtype=bool)
    k = len(poly)
    for i in range(k):
        x1, y1 = poly[i]
        x2, y2 = poly[(i + 1) % k]
        cond = ((y1 > y) != (y2 > y))
        with np.errstate(divide="ignore", invalid="ignore"):
            xin = (x2 - x1) * (y - y1) / (y2 - y1) + x1
        inside ^= cond & (x < xin)
    return inside


def face_normals(verts, faces):
    a, b, c = verts[faces[:, 0]], verts[faces[:, 1]], verts[faces[:, 2]]
    n = np.cross(b - a, c - a)
    return n


def vertex_normals(verts, faces):
    fn = face_normals(verts, faces)
    vn = np.zeros_like(verts)
    for k in range(3):
        np.add.at(vn, faces[:, k], fn)
    l = np.linalg.norm(vn, axis=1, keepdims=True)
    l[l < 1e-12] = 1
    return vn / l


def norm_uv(verts):
    """Plot coordinates of viz.py: u = 0 rear .. 1 nose along z; w = height above the lowest point, both in lengths of the whole piece."""
    mn, mx = verts.min(0), verts.max(0)
    L = mx[2] - mn[2]
    return (verts[:, 2] - mn[2]) / L, (verts[:, 1] - mn[1]) / L


def geodesic_labels(verts, faces, seeds):
    """Label every vertex with the seed group whose seeds are nearest along the surface. seeds: list of (label, vertex index array)."""
    import heapq
    n = len(verts)
    adj = [[] for _ in range(n)]
    for f in faces:
        for a, b in ((f[0], f[1]), (f[1], f[2]), (f[2], f[0])):
            d = float(np.linalg.norm(verts[a] - verts[b]))
            adj[a].append((b, d)); adj[b].append((a, d))
    dist = np.full(n, np.inf)
    lab = -np.ones(n, dtype=np.int64)
    heap = []
    for l, idx in seeds:
        for i in idx:
            dist[i] = 0.0; lab[i] = l
            heap.append((0.0, int(i), l))
    heapq.heapify(heap)
    while heap:
        d, i, l = heapq.heappop(heap)
        if d > dist[i] or lab[i] != l:
            continue
        for j, w in adj[i]:
            nd = d + w
            if nd < dist[j]:
                dist[j] = nd; lab[j] = l
                heapq.heappush(heap, (nd, j, l))
    return lab


def box_select(u, v, boxes):
    m = np.zeros(len(u), dtype=bool)
    for u0, u1, v0, v1 in boxes:
        m |= (u >= u0) & (u <= u1) & (v >= v0) & (v <= v1)
    return np.nonzero(m)[0]
