extends SceneTree
## Mouth v3 debug: body/lining triangles of the head that stretch when the jaw opens (edge longer than ratio x rest), with weights. Prints only.
##   CPORE_NEW_MOUTH=1 MOUTH_V3=1 godot --headless --path godot --script res://creature/tools/v3_long.gd -- [genome id] [look] [jaw]
const Ex := preload("res://creature/exemplars.gd")
const ActionRig := preload("res://actions/action_rig.gd")
func _initialize() -> void:
	_run.call_deferred()
func _skinned(mi: MeshInstance3D, sk: Skeleton3D) -> Array:
	var arr: Array = mi.mesh.surface_get_arrays(0)
	var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones = arr[Mesh.ARRAY_BONES]
	var wts = arr[Mesh.ARRAY_WEIGHTS]
	if mi.has_meta("cr"):
		bones = mi.get_meta("cr").lin_bones
		wts = mi.get_meta("cr").lin_weights
	print(mi.name, " verts ", pos.size(), " bones ", bones != null, " skin ", mi.skin != null)
	var mats := {}
	for i in mi.skin.get_bind_count():
		mats[mi.skin.get_bind_bone(i)] = sk.get_bone_global_pose(mi.skin.get_bind_bone(i)) * mi.skin.get_bind_pose(i)
	var out := PackedVector3Array()
	for v in pos.size():
		var p := Vector3.ZERO
		for s in 4:
			if wts[v * 4 + s] > 0.0:
				p += (mats.get(bones[v * 4 + s], Transform3D.IDENTITY) as Transform3D) * pos[v] * wts[v * 4 + s]
		out.append(p)
	return [pos, out, arr[Mesh.ARRAY_INDEX], bones, wts]
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	Ex.NEW_MOUTH = true
	root.get_node("Game").settings.quality = "high"
	if a.size() > 1 and a[1] != "":
		preload("res://creature/fauces.gd").look_override = a[1]
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % (a[0] if a.size() > 0 else "merodeador")))
	var c := Creature.new()
	root.add_child(c)
	c.load_genome(g)
	var jv := float(a[2]) if a.size() > 2 else 1.0
	ActionRig.apply_parts(c, {"parts": {"jaw": jv, "tremble": 0.0, "lids": 0.0, "sacs": 0.0, "display": 0.0, "arms": 0.0, "inflate": 0.0, "time": 0.0, "still": 1.0}})
	for mi in c.find_children("Tooth_*", "MeshInstance3D", true, false):
		var tg: CreatureGeo = mi.get_meta("geo")
		for t in mi.get_meta("teeth"):
			var bb := AABB(tg.pos[t.v0], Vector3.ZERO)
			for v in range(t.v0, t.v1):
				bb = bb.expand(tg.pos[v])
			print("TOOTH ", mi.name, " ", t.id, " ", t.kind, " size ", bb.size.snappedf(.001), " vis ", snappedf(t.visible_h, .001))
	var last := Creature.NC + Creature.NSP - 1
	var fr: Dictionary = c.frames[last]
	var O: Vector3 = c.rest[last]
	var Hi := Basis(fr["s"], fr["u"], fr["t"]).inverse()
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		if mi == null:
			continue
		if str(mi.name) == "MouthLining":
			for p in c.parts:
				if p.type == "fauces" and (p.node as Node3D).has_meta("v3_craneo"):
					mi.set_meta("cr", p.node.get_meta("v3_craneo"))
		if mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_BONES] == null and not mi.has_meta("cr"):
			continue
		var r := _skinned(mi, c.skeleton)
		var bad := 0
		for v in (r[0] as PackedVector3Array).size():
			var tot := 0.0
			for q in 4:
				tot += (r[4] as PackedFloat32Array)[v * 4 + q]
			if absf(tot - 1.0) > .01:
				bad += 1
				if bad < 6:
					print("WSUM ", mi.name, " v", v, " sum ", tot, " bones ", [(r[3] as PackedInt32Array)[v * 4], (r[3] as PackedInt32Array)[v * 4 + 1], (r[3] as PackedInt32Array)[v * 4 + 2], (r[3] as PackedInt32Array)[v * 4 + 3]], " w ", [(r[4] as PackedFloat32Array)[v * 4], (r[4] as PackedFloat32Array)[v * 4 + 1], (r[4] as PackedFloat32Array)[v * 4 + 2], (r[4] as PackedFloat32Array)[v * 4 + 3]])
		print(mi.name, " weight sums off: ", bad, " binds ", mi.skin.get_bind_count(), " bones ", c.skeleton.get_bone_count())
		var rest: PackedVector3Array = r[0]
		var now: PackedVector3Array = r[1]
		var idx: PackedInt32Array = r[2]
		var n := 0
		for q in range(0, idx.size(), 3):
			var worst := 0.0
			for e in 3:
				var i0 := idx[q + e]
				var i1 := idx[q + (e + 1) % 3]
				var l0 := rest[i0].distance_to(rest[i1])
				var l1 := now[i0].distance_to(now[i1])
				var wa: float = (r[4] as PackedFloat32Array)[i0 * 4 + 1] if (r[3] as PackedInt32Array)[i0 * 4 + 1] == c.jaw_bone else ((r[4] as PackedFloat32Array)[i0 * 4 + 2] if (r[3] as PackedInt32Array)[i0 * 4 + 2] == c.jaw_bone else 0.0)
				var wb: float = (r[4] as PackedFloat32Array)[i1 * 4 + 1] if (r[3] as PackedInt32Array)[i1 * 4 + 1] == c.jaw_bone else ((r[4] as PackedFloat32Array)[i1 * 4 + 2] if (r[3] as PackedInt32Array)[i1 * 4 + 2] == c.jaw_bone else 0.0)
				if OS.get_environment("ABS") != "" and l1 > float(OS.get_environment("ABS")) and (Hi * (rest[i0] - O)).z > .1 and (Hi * (rest[i0] - O)).z < 1.0:
					worst = maxf(worst, 77.0)
				if OS.get_environment("WDIFF") != "" and absf(wa - wb) > float(OS.get_environment("WDIFF")) and l1 > .12:
					worst = maxf(worst, 99.0)
				if l1 > float(OS.get_environment("LONG_MIN") if OS.get_environment("LONG_MIN") != "" else "0.1") and l1 > 1.8 * maxf(l0, .01):
					worst = maxf(worst, l1 / maxf(l0, .01))
			if worst > 0.0 and n < 40:
				n += 1
				var s := "%s tri %d x%.1f:" % [mi.name, q / 3, worst]
				for e in 3:
					var v := idx[q + e]
					s += " v%d H%s w[%s]" % [v, str((Hi * (rest[v] - O)).snappedf(.001)), str([(r[3] as PackedInt32Array)[v * 4], snappedf((r[4] as PackedFloat32Array)[v * 4], .01), (r[3] as PackedInt32Array)[v * 4 + 1], snappedf((r[4] as PackedFloat32Array)[v * 4 + 1], .01), (r[3] as PackedInt32Array)[v * 4 + 2], snappedf((r[4] as PackedFloat32Array)[v * 4 + 2], .01)])]
				print(s)
		print(mi.name, " long tris: ", n)
		if str(mi.name) == "Body":
			var nrm: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
			var flips := 0
			for q in range(0, idx.size(), 3):
				var ia := idx[q]
				var ib := idx[q + 1]
				var id := idx[q + 2]
				if ia < (last - 1) * Creature.RN and ib < (last - 1) * Creature.RN and id < (last - 1) * Creature.RN:
					continue
				var fnm := (rest[ib] - rest[ia]).cross(rest[id] - rest[ia])
				if fnm.length() < 1e-9:
					continue
				var vn := nrm[ia] + nrm[ib] + nrm[id]
				if fnm.dot(vn) > 0.0:   # Godot front faces are clockwise: a face normal agreeing with the vertex normals means a flipped face
					flips += 1
					if flips < 12:
						print("FLIP tri ", q / 3, " H ", (Hi * (rest[ia] - O)).snappedf(.001), (Hi * (rest[ib] - O)).snappedf(.001), (Hi * (rest[id] - O)).snappedf(.001))
			print("Body flipped faces in the head: ", flips)
	quit()
