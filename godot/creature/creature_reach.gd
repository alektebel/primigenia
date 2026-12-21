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
	# the body skin: the extreme points of the vertices each bone carries alone (weight >= 0.8: the rings on the bone; the rings between two bones blend them) (a ring's circle is not the skin: a tilted neck, a flat belly)
	if c.get("_body_geo") != null and c.get("_body_bones") != null and c.skeleton != null:
		var geo = c._body_geo
		var bones: PackedInt32Array = c._body_bones
		var wts: PackedFloat32Array = c._body_weights
		var nvert: int = mini(geo.pos.size(), bones.size() / 4)
		var inv := []
		for b in c.skeleton.get_bone_count():
			inv.append((c.skeleton.get_bone_global_rest(b) as Transform3D).affine_inverse())
		var sbest := {}
		var spts := {}
		for v in nvert:
			for k in 2:
				var b: int = bones[v * 4 + k]
				if wts[v * 4 + k] < 0.8:
					continue
				var q: Vector3 = (inv[b] as Transform3D) * (geo.pos[v] as Vector3)
				if not sbest.has(b):
					var bl := PackedFloat32Array()
					bl.resize(dirs.size())
					bl.fill(-1e9)
					sbest[b] = bl
					var pl := PackedVector3Array()
					pl.resize(dirs.size())
					spts[b] = pl
				var bl: PackedFloat32Array = sbest[b]
				var pl: PackedVector3Array = spts[b]
				for d in dirs.size():
					var dd := q.dot(dirs[d])
					if dd > bl[d]:
						bl[d] = dd
						pl[d] = q
		for b in sbest:
			var list: PackedVector3Array = out.get(b, PackedVector3Array())
			var bl2: PackedFloat32Array = sbest[b]
			for d in dirs.size():
				if bl2[d] > -1e8:
					list.append((spts[b] as PackedVector3Array)[d])
			out[b] = list
	c.set_meta(META, out)
	return out
