extends SceneTree
## Where the mesh draws of each species come from: per part type, meshes, static ones, and how many groups they would merge into.
## godot --headless --path godot --script res://creature/tools/draw_audit.gd -- <high|low> [species,...]
const IDS := ["rondo", "zanco", "espinodo", "garfio", "acechalunas", "babosa", "brujula", "corona", "hatchling", "merodeador"]

func _initialize() -> void:
	run.call_deferred()

static func dynamic_nodes(c: Creature) -> Dictionary:
	var d := {}
	for e in c.parts:
		for k in e.hooks:
			d[e.hooks[k]] = true
	return d

func run() -> void:
	var a := OS.get_cmdline_user_args()
	root.get_node("Game").settings.quality = a[0]
	var ids: Array = IDS if a.size() < 2 else Array(a[1].split(","))
	for id in ids:
		var g = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % id))
		var c := Creature.new()
		root.add_child(c)
		c.load_genome(g)
		if a.size() > 2 and a[2] == "merge":
			preload("res://creature/draw_merge.gd").merge(c)
		var dyn := dynamic_nodes(c)
		var by_owner := {}
		var total := 0
		for mi in c.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or not mi.visible:
				continue
			total += mi.mesh.get_surface_count()
			var n: Node = mi
			var kind := "?"
			var is_dyn := false
			while n != null and n != c:
				if dyn.has(n) or n.name in ["Gaze", "Lids"]:
					is_dyn = true
				if n is BoneAttachment3D:
					break
				n = n.get_parent()
			var key := "body/other"
			if n is BoneAttachment3D and mi.get_parent() != n:
				# part root is the child of the attachment
				var p: Node = mi
				while p.get_parent() != n:
					p = p.get_parent()
				key = String(p.name).rstrip("0123456789").trim_suffix("_mirror").trim_suffix("_")
				key = String(p.name).split("_")[0] + ("_" + String(p.name).split("_")[1] if String(p.name).begins_with("tail_") or String(p.name).begins_with("jaw_") or String(p.name).begins_with("leg_") else "")
			elif n is BoneAttachment3D:
				key = "attach"
			else:
				key = "root:" + String(mi.name)
			var r: Dictionary = by_owner.get(key, {"m": 0, "dyn": 0})
			r.m += 1
			if is_dyn:
				r.dyn += 1
			by_owner[key] = r
		print("== %s %s total=%d" % [a[0], id, total])
		for k in by_owner:
			print("   %-22s meshes=%d dynamic=%d" % [k, by_owner[k].m, by_owner[k].dyn])
		c.free()
	quit()
