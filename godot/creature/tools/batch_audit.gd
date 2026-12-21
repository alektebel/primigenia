extends SceneTree
## Per creature: mesh hash (both tiers) and draw calls (both tiers, merged as the game draws them). Genomes: game/data species, starters, canon.
##   godot --headless --audio-driver Dummy --path godot --script res://creature/tools/batch_audit.gd -- <out.txt>
## Line: <id> <tier> hash=<16 hex> meshes=<n> draws=<n>. Used by docs/briefs/batch-2-result.md to compare two trees.
func _initialize() -> void:
	_run.call_deferred()

func _ids() -> Array:
	var out := []
	for dir in ["res://game/data", "res://game/data/starters", "res://data/creatures/canon"]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".json"):
				out.append(dir.path_join(f))
	out.sort()
	return out

func _run() -> void:
	var lines := []
	for path in _ids():
		var txt := FileAccess.get_file_as_string(path)
		var g = JSON.parse_string(txt)
		if typeof(g) != TYPE_DICTIONARY or not g.has("parts") or not g.has("nodes"):
			continue
		for tier in ["high", "low"]:
			root.get_node("Game").settings.quality = tier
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
			preload("res://creature/draw_merge.gd").merge(c)
			var draws := 0
			for mi in c.find_children("*", "MeshInstance3D", true, false):
				if mi.mesh != null and mi.is_visible_in_tree():
					draws += mi.mesh.get_surface_count()
			lines.append("%s %s hash=%s meshes=%d draws=%d" % [path.get_file().get_basename() if not path.contains("canon") else "canon/" + path.get_file().get_basename(), tier, ctx.finish().hex_encode().substr(0, 16), n, draws])
			c.queue_free()
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	quit()
