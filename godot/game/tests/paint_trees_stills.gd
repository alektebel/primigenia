extends SceneTree
## PW-1 evidence: stills and counts of the painted forest ring in the real greybox valley, software GL only.
##   LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --resolution 960x540 --path godot \
##     --script res://game/tests/paint_trees_stills.gd -- <out dir> [seed=7] [trees=off] [quality=high] [shots=eye,m30,crest]
## Writes <name>.jpg per shot and metrics.json (draw calls, primitives, tree counts). trees=off is the baseline without the painted forest.
const TerrainCache := preload("res://game/island/terrain_cache.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out_dir := "/tmp/paint-trees"
	var seed_n := 7
	var trees := true
	var game_quality := "auto"
	var want := ["eye", "m30", "crest"]
	var user := OS.get_cmdline_user_args()
	if user.size() > 0:
		out_dir = user[0]
	for a in user:
		if a.begins_with("seed="):
			seed_n = int(a.substr(5))
		if a.begins_with("quality="):
			game_quality = a.substr(8)
		if a == "trees=off":
			trees = false
		if a.begins_with("shots="):
			want = a.substr(6).split(",")
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(960, 540)
	var game = root.get_node("Game")
	game.persist_settings = false
	game.settings.first_loop = true
	game.settings.island = "greybox"
	game.settings.seed = seed_n
	game.settings.grass = 60000
	game.settings.paint_trees = trees
	game.settings.quality = game_quality   # auto resolves to the light tier on software GL; the RTX is `high`
	var entry := TerrainCache.load_entry(TerrainCache.game_params(seed_n, "greybox"))
	if entry.is_empty():
		entry = TerrainCache.build(TerrainCache.game_params(seed_n, "greybox"), CporeTerrain.new())
	game.set_island(entry)
	var island: Node3D = load("res://game/island/island.tscn").instantiate()
	island.tree_entered.connect(func(): current_scene = island, CONNECT_ONE_SHOT)
	root.add_child(island)
	for i in 60:
		await process_frame
	if island.paint_forest != null:
		island.paint_forest.settle()
	island.chase_enabled = false
	for layer in root.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	# the densest pine stand on the valley floor ring: the camera stands inside the foot of the ring
	var plan := PaintForest.plan(game.data, seed_n, Vector2.ZERO)
	var pines: Array[Vector2] = []
	for chunk in plan:
		var buf = plan[chunk].get("P1:0", PackedFloat32Array())
		for key in plan[chunk]:
			if str(key).begins_with("P1"):
				buf = plan[chunk][key]
				for i in range(0, buf.size(), 16):
					var p := Vector2(buf[i + 3], buf[i + 11])
					if p.length() > 138.0 and p.length() < 165.0:
						pines.append(p)
	var best := Vector2(0, -150)
	var best_n := -1
	for p in pines:
		var n := 0
		for q in pines:
			if p.distance_to(q) < 22.0:
				n += 1
		if n > best_n:
			best_n = n
			best = p
	var inward := (-best).normalized()
	var spots := {
		"eye": [best + inward * 6.0, 0.8, best + inward * -8.0, 8.0],
		"m30": [best + inward * 30.0, 2.0, best, 9.0],
		"crest": [best.normalized() * 200.0 + best.normalized().rotated(0.5) * 6.0, 2.0, Vector2.ZERO, 0.0],
	}
	var metrics := {"seed": seed_n, "trees": trees, "shots": {}, "cluster": [best.x, best.y, best_n]}
	for name in want:
		var s: Array = spots[name]
		var pos2: Vector2 = s[0]
		var pos := Vector3(pos2.x, game.visual_ground(pos2.x, pos2.y) + float(s[1]), pos2.y)
		var at2: Vector2 = s[2]
		var look := Vector3(at2.x, game.visual_ground(at2.x, at2.y) + float(s[3]), at2.y)
		if name == "crest":
			look = Vector3(0, game.visual_ground(0, 0) + 10.0, 0)
		island.camera.position = pos
		island.camera.look_at(look)
		island.camera.fov = 75.0
		island.camera.far = 3000.0
		island.terrain_chunks.update_lods(island.camera.global_position, true)
		for i in 10:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.save_jpg(out_dir.path_join("%s.jpg" % name), 0.88)
		metrics.shots[name] = {
			"draw_calls": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			"primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			"pos": [pos.x, pos.y, pos.z],
		}
		print("shot ", name, " ", metrics.shots[name])
	if island.paint_forest != null:
		metrics["instances"] = island.paint_forest.instances
		metrics["chunks"] = island.paint_forest.chunks_applied
	metrics["tex_generated_bytes"] = PaintTree.generated_texture_bytes(island.paint_forest._kit) if island.paint_forest != null else 0
	metrics["renderer"] = RenderingServer.get_current_rendering_method()
	var f := FileAccess.open(out_dir.path_join("metrics.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(metrics, "  "))
	f.close()
	quit()
