extends SceneTree
## Hash of every mesh of every creature in game/data (look-only guard of feet-result.md): creatures without a zanca or pata leg must hash the same
## before and after the leg and foot changes.
##   godot --headless --path godot --script res://creature/tools/part_hashes.gd -- <out.txt>
func _initialize() -> void:
	_run.call_deferred()

func _ids() -> Array:
	var out := []
	for dir in ["res://game/data", "res://game/data/starters"]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".json"):
				out.append(dir.trim_prefix("res://game/data").trim_prefix("/") + ("/" if dir.ends_with("starters") else "") + f.get_basename())
	out.sort()
	return out

func _run() -> void:
	var lines := []
	for id in _ids():
		var txt := FileAccess.get_file_as_string("res://game/data/%s.json" % id)
		var g = JSON.parse_string(txt)
		if typeof(g) != TYPE_DICTIONARY or not g.has("parts"):
			continue
		var c := Creature.new()
		root.add_child(c)
		var r: Dictionary = c.load_genome(txt)
		if not r.get("ok", false):
			c.queue_free()
			continue
		var ctx := HashingContext.new()
		ctx.start(HashingContext.HASH_SHA256)
		var n := 0
		for mi in c.find_children("*", "MeshInstance3D", true, false):
			var geo = mi.get_meta("geo", null)
			if geo == null:
				continue
			n += 1
			ctx.update((geo as CreatureGeo).pos.to_byte_array())
			ctx.update((geo as CreatureGeo).nrm.to_byte_array())
			ctx.update((geo as CreatureGeo).idx.to_byte_array())
		var types := []
		for p in g["parts"]:
			if p["type"] in ["zanca", "pata"] and not (p["type"] in types):
				types.append(p["type"])
		lines.append("%s %s meshes=%d legs=%s" % [id, ctx.finish().hex_encode().substr(0, 16), n, ",".join(types)])
		c.queue_free()
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	quit()
