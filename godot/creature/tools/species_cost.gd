extends SceneTree
## Triangles and mesh draws (one per visible mesh surface, before shadows) of each species, per quality tier.
## godot --headless --path godot --script res://creature/tools/species_cost.gd -- <high|low> [out.csv] [merge]
const IDS := ["rondo", "zanco", "espinodo", "garfio", "acechalunas", "babosa", "brujula", "corona", "hatchling", "merodeador"]

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var a := OS.get_cmdline_user_args()
	root.get_node("Game").settings.quality = a[0]
	var total_t := 0
	var total_d := 0
	var lines := []
	for id in IDS:
		var g = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % id))
		var c := Creature.new()
		root.add_child(c)
		c.load_genome(g)
		if a.size() > 2 and a[2] == "merge":
			preload("res://creature/draw_merge.gd").merge(c)
		var tris := 0
		var draws := 0
		for mi in c.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or not mi.visible:
				continue
			for s in mi.mesh.get_surface_count():
				var arr: Array = mi.mesh.surface_get_arrays(s)
				var ix = arr[Mesh.ARRAY_INDEX]
				tris += (ix.size() if ix != null else arr[Mesh.ARRAY_VERTEX].size()) / 3
				draws += 1
		print("%s %s tris=%d draws=%d" % [a[0], id, tris, draws])
		lines.append("%s,%s,%d,%d" % [a[0], id, tris, draws])
		if id != "merodeador" and id != "hatchling":
			total_t += tris
			total_d += draws
		c.free()
	print("%s eight-valley-species tris=%d draws=%d" % [a[0], total_t, total_d])
	lines.append("%s,eight_valley_total,%d,%d" % [a[0], total_t, total_d])
	if a.size() > 1:
		var f := FileAccess.open(a[1], FileAccess.WRITE)
		f.store_string("tier,species,triangles,draws\n" + "\n".join(lines) + "\n")
		f.close()
	quit()
