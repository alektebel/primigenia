extends SceneTree
## Head size in the head frame (x width, y height, z length from 8 rings behind the join), body skin alone and body skin plus the mouth part,
## for the growth rule (owner A251.1, about +20 % per axis). Run once with the switches off (main) and once on (v3); compare.
##   godot --headless --script res://creature/tools/v3_growth.gd -- ID
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var id := OS.get_cmdline_user_args()[0]
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % id))
	var c := Creature.new()
	root.add_child(c)
	c.load_genome(g)
	var last := Creature.NC + Creature.NSP - 1
	var fr: Dictionary = c.frames[last]
	var O: Vector3 = c.rest[last]
	var Hi := Basis(fr["s"], fr["u"], fr["t"]).inverse()
	var skin := AABB()
	var first := true
	var geo: CreatureGeo = c._body_geo
	var used := {}
	for q in geo.idx:
		used[q] = true
	for v in used:
		if v < (last - 8) * Creature.RN:
			continue
		var p: Vector3 = Hi * (geo.pos[v] - O)
		if p.z < ((c.rest[last - 8] as Vector3) - O).dot(fr["t"]):
			continue
		skin = AABB(p, Vector3.ZERO) if first else skin.expand(p)
		first = false
	var all := skin
	var inv := c.skeleton.global_transform.affine_inverse() if c.skeleton != null else Transform3D.IDENTITY
	for e in c.parts:
		if str(e.type) in ["fauces", "romo", "jaw_nipper", "pico"] and float(e.t) >= .95:
			for mi in (e.node as Node3D).find_children("*", "MeshInstance3D", true, false):
				if str(mi.name) in ["Shield"]:
					continue
				var m: Mesh = (mi as MeshInstance3D).mesh
				if m == null:
					continue
				var xf: Transform3D = c.global_transform.affine_inverse() * (mi as MeshInstance3D).global_transform
				for s in m.get_surface_count():
					var arr: Array = m.surface_get_arrays(s)
					for p0 in arr[Mesh.ARRAY_VERTEX]:
						all = all.expand(Hi * (xf * (p0 as Vector3) - O))
	var mounts := {}
	for e in c.parts:
		if not str(e.type) in ["fauces", "romo", "jaw_nipper", "pico"] and not c.maker.is_leg(str(e.type)):
			var q: Vector3 = (e.node as Node3D).global_position
			mounts["%s%d_%d" % [e.type, int(e.side), int(e.index)]] = [q.x, q.y, q.z]
	print("GROWTH ", JSON.stringify({"id": id, "skin": [skin.size.x, skin.size.y, skin.size.z], "head": [all.size.x, all.size.y, all.size.z], "mounts": mounts}))
	quit()
