extends RefCounted
## Extreme points of a creature's mouth parts in the frame of the bone they hang on (COLL-1): the lowest point of a jaw, a beak or a long snout
## is not its bone's ball, so the ground rules (actions/action_solver.gd, locomotion/loco_rig_adapter.gd) test these points instead.
## Result is cached on the creature (meta "reach_pts"): {bone: PackedVector3Array}, creature units.

const META := &"reach_pts"

static func points(c) -> Dictionary:
	if c.has_meta(META):
		return c.get_meta(META)
	var out := {}
	var dirs := PackedVector3Array()
	for ax in [-1, 0, 1]:
		for ay in [-1, 0, 1]:
			for az in [-1, 0, 1]:
				if ax != 0 or ay != 0 or az != 0:
					dirs.append(Vector3(ax, ay, az).normalized())
	for e in c.parts:
		if str(e.get("category", "")) != "mouths" or e.get("node") == null:
			continue
		var bb: int = int(e.bone)
		var nd := e.node as Node3D
		var best := PackedFloat32Array()
		var pts := PackedVector3Array()
		best.resize(dirs.size())
		best.fill(-1e9)
		pts.resize(dirs.size())
		for mi in nd.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.mesh == null:
				continue
			var rel: Transform3D = nd.transform * ((nd.global_transform.affine_inverse() * m.global_transform) if nd.is_inside_tree() else Transform3D.IDENTITY)
			for si in m.mesh.get_surface_count():
				for v in (m.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
					var q := rel * v
					for k in dirs.size():
						var d := q.dot(dirs[k])
						if d > best[k]:
							best[k] = d
							pts[k] = q
		var list: PackedVector3Array = out.get(bb, PackedVector3Array())
		for k in dirs.size():
			if best[k] > -1e8:
				list.append(pts[k])
		out[bb] = list
	c.set_meta(META, out)
	return out
