extends SceneTree
## Are the faces the weld appends outward? (fraction of appended triangles whose normal points away from their ring's centre)
const Fauces := preload("res://creature/fauces.gd")
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	preload("res://creature/exemplars.gd").NEW_MOUTH = true
	for name in OS.get_cmdline_user_args()[0].split(","):
		Fauces.look_override = name
		var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/starters/e_first.json"))
		var c := Creature.new()
		root.add_child(c)
		c.build(g)
		var arr: Array = c.body_mesh.mesh.surface_get_arrays(0)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var base := Creature.NS * 16
		var n := 0
		var out := 0
		var tot := 0
		var mn := Vector3(1e9, 1e9, 1e9)
		var mx := -mn
		for v in vs:
			mn = mn.min(v)
			mx = mx.max(v)
		print(name, " verts ", vs.size(), " tris ", ix.size() / 3, " aabb ", mn, mx)
		# triangles with all vertices beyond the body tube's own range
		var rn := 0
		for t in range(0, ix.size(), 3):
			if ix[t] >= vs.size() - 400 and ix[t + 1] >= vs.size() - 400 and ix[t + 2] >= vs.size() - 400:
				var a := vs[ix[t]]
				var b := vs[ix[t + 1]]
				var cc := vs[ix[t + 2]]
				var fn := (cc - b).cross(a - b)
				var cen := (a + b + cc) / 3.0
				var axis := Vector3(0, cen.y - .0, 0)
				tot += 1
		print("   appended tail tris ", tot)
		c.free()
	quit()
