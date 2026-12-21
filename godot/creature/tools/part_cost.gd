extends SceneTree
## PART-1 audit: whole-creature cost (triangles, mesh draws, unique meshes) for the starter with 2 eyes and 2 horns.
## Run: godot --headless --path godot --script res://creature/tools/part_cost.gd -- <low|high> [exemplars|today]
const DB := preload("res://studio/parts_db.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var game := root.get_node("Game")
	game.settings.quality = args[0]
	if args.size() > 1 and args[1] == "today":
		CreatureJoints.level = 0
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/starters/e_first.json"))
	g.parts.append(DB.new().defaults("ojo"))
	g.parts.append(DB.new().defaults("cuerno"))
	var cache = preload("res://creature/creature_cache.gd").new()
	var a: Creature = cache.instantiate(g)
	root.add_child(a)
	var b: Creature = cache.instantiate(g)
	root.add_child(b)
	await process_frame
	var tris := 0
	var draws := 0
	var meshes := {}
	var per := {}
	for mi in a.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var t := 0
		for s in mi.mesh.get_surface_count():
			t += mi.mesh.surface_get_array_index_len(s) / 3 if mi.mesh.surface_get_array_index_len(s) > 0 else mi.mesh.surface_get_array_len(s) / 3
		tris += t
		draws += mi.mesh.get_surface_count()
		meshes[mi.mesh.get_rid()] = true
	var shared := 0
	var bm := {}
	for mi in b.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh != null:
			bm[mi.mesh.get_rid()] = true
	for k in meshes:
		if bm.has(k):
			shared += 1
	var kinds := {}
	for e in a.parts:
		kinds[e.type] = int(kinds.get(e.type, 0)) + 1
	print("INSTANCES ", kinds, " legs=", a.legs.size())
	print("COST ", args, " parts=", a.genome.parts.map(func(p): return p.type), " tris=", tris, " draws=", draws, " meshes=", meshes.size(), " shared_with_second_instance=", shared, " cache_builds=", cache.builds)
	quit()
