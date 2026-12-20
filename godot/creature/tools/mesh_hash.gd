extends SceneTree
## Hashes every mesh array of freshly built creatures (starters + a few genomes) to prove a look-only change leaves creatures
## without the new mouth byte-identical. Usage: godot --headless --script res://creature/tools/mesh_hash.gd
func _initialize() -> void:
	run.call_deferred()

func hash_node(n: Node) -> int:
	var h := 17
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null:
			continue
		h = hash([h, "" if str(mi.name).begins_with("@") else str(mi.name), (mi as MeshInstance3D).transform])
		for s in m.get_surface_count():
			var a: Array = m.surface_get_arrays(s)
			for k in a.size():
				if a[k] != null:
					h = hash([h, k, a[k]])
	return h

func run() -> void:
	var files := ["e_first", "e_first"]
	var dir := DirAccess.open("res://game/data/starters")
	var names := []
	for f in dir.get_files():
		if f.ends_with(".json"):
			names.append(f)
	names.sort()
	var total := 17
	for f in names:
		var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/starters/" + f))
		if not g is Dictionary or not g.has("nodes"):
			continue
		for tier in ["high", "low"]:
			root.get_node("Game").settings.quality = tier
			var c := Creature.new()
			root.add_child(c)
			c.build(g)
			var h := hash_node(c)
			total = hash([total, h])
			print("HASH ", f, " ", tier, " ", h)
			c.free()
	print("HASH total ", total)
	# Every species file, with and without the head join (romo / jaw_nipper domes): only creatures that carry one of the two parts may change.
	var Ex := preload("res://creature/exemplars.gd")
	for id in ["rondo", "zanco", "espinodo", "garfio", "acechalunas", "babosa", "brujula", "corona", "hatchling", "merodeador"]:
		var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % id))
		for tier in ["high", "low"]:
			root.get_node("Game").settings.quality = tier
			var hs := []
			for join in [false, true]:
				Ex.HEAD_JOIN = join
				var c := Creature.new()
				root.add_child(c)
				c.build(g)
				hs.append(hash_node(c))
				c.free()
			Ex.HEAD_JOIN = true
			print("SPECIES ", id, " ", tier, " off ", hs[0], " on ", hs[1], " ", "same" if hs[0] == hs[1] else "CHANGED")
	quit()
