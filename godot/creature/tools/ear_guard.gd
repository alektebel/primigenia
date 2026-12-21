extends SceneTree
## Look-only guard: a hash of every built mesh (body and parts, in tree order) of each creature in game/data, the starters and the canon set.
## Run on the base commit and on the ear branch: creatures WITHOUT ears must print identical hashes. (`ears` rows are listed for information.)
##   godot --headless --path godot --script res://creature/tools/ear_guard.gd
func _initialize() -> void:
	_run.call_deferred()

func _ids() -> Array:
	var out := []
	for d in [["res://game/data", ""], ["res://game/data/starters", "starters/"], ["res://data/creatures/canon", "canon/"]]:
		for f in DirAccess.get_files_at(d[0]):
			if f.ends_with(".json") and f not in ["parts.json"]:
				out.append(d[1] + f.trim_suffix(".json"))
	out.sort()
	return out

func _run() -> void:
	for id in _ids():
		if OS.get_environment("GUARD_ID") != "" and id != OS.get_environment("GUARD_ID"):
			continue
		var path := "res://game/data/%s.json" % id
		if id.begins_with("canon/"):
			path = "res://data/creatures/%s.json" % id
		var g = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not (g is Dictionary) or not g.has("nodes"):
			continue
		var c := Creature.new()
		root.add_child(c)
		c.load_genome(g)
		await process_frame
		var ctx := HashingContext.new()
		ctx.start(HashingContext.HASH_SHA256)
		var ears := 0
		for mi in c.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null:
				continue
			for s in mi.mesh.get_surface_count():
				for a in mi.mesh.surface_get_arrays(s):
					if a is PackedVector3Array or a is PackedVector2Array or a is PackedFloat32Array or a is PackedInt32Array or a is PackedColorArray:
						ctx.update(a.to_byte_array())
			ctx.update(var_to_bytes((mi as MeshInstance3D).transform))
			if OS.get_environment("GUARD_ID") != "":
				var h2 := HashingContext.new()
				h2.start(HashingContext.HASH_SHA256)
				for s in mi.mesh.get_surface_count():
					for a in mi.mesh.surface_get_arrays(s):
						if a is PackedVector3Array or a is PackedVector2Array or a is PackedFloat32Array or a is PackedInt32Array or a is PackedColorArray:
							h2.update(a.to_byte_array())
				print("MESH ", mi.get_path(), " ", h2.finish().hex_encode().substr(0, 10), " ", (mi as MeshInstance3D).transform.origin)
		for e in c.parts:
			if str(e.type) == "oreja":
				ears += 1
		print("GUARD %s ears=%d %s" % [id, ears, ctx.finish().hex_encode().substr(0, 16)])
		c.queue_free()
		await process_frame
	quit()
