extends SceneTree
## Rivers on the wild island (seed 1, the map with river ribbons) from two distances, for A (today) vs D (flow look). Software GL only:
##   CPORE_WATER=d LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --resolution 1280x720 \
##     --path godot --script res://devtools/water_ab/river_shots.gd -- <out dir> <prefix>
## Picks the river cell with the largest flow within 700 m of the nest; writes <prefix>_rio_cerca.jpg (14 m) and <prefix>_rio_lejos.jpg (170 m).

const TerrainCache := preload("res://game/island/terrain_cache.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "/tmp/river"
	var prefix: String = args[1] if args.size() > 1 else OS.get_environment("CPORE_WATER")
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	var game = root.get_node("Game")
	game.persist_settings = false
	game.settings.wild = true
	var params := TerrainCache.game_params(1)
	var entry := TerrainCache.load_entry(params)
	if entry.is_empty():
		entry = TerrainCache.build(params, CporeTerrain.new())
	game.set_island(entry)
	var island: Node3D = load("res://game/island/island.tscn").instantiate()
	island.tree_entered.connect(func(): current_scene = island, CONNECT_ONE_SHOT)
	root.add_child(island)
	for i in 40:
		await process_frame
	island.chase_enabled = false
	for layer in root.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	island.day_night.force_hour = 12.5
	island.day_night.force_light = 1.0
	island.day_night.k = 1.0
	var data = game.data
	var nest: Vector2 = island._nest
	var best := -1.0
	var bk := -1
	for k in data.n * data.n:
		if not data.is_river(k):
			continue
		var x: float = data.cell_center(k % data.n)
		var z: float = data.cell_center(k / data.n)
		if Vector2(x - nest.x, z - nest.y).length() > 700.0:
			continue
		if data.flow[k] > best:
			best = data.flow[k]
			bk = k
	print("water variant: ", island.water.variant, " rivers variant ", island.rivers.get("mesh_instance") != null, " best river cell ", bk, " flow ", best)
	if bk < 0:
		quit(1)
		return
	var cx: float = data.cell_center(bk % data.n)
	var cz: float = data.cell_center(bk / data.n)
	var gy: float = game.visual_ground(cx, cz)
	for v in [["cerca", 14.0, 6.0], ["lejos", 170.0, 45.0]]:
		island.camera.fov = 55.0
		island.camera.far = 9000.0
		island.camera.position = Vector3(cx + v[1] * 0.7, gy + v[2], cz + v[1] * 0.7)
		island.camera.look_at(Vector3(cx, gy, cz))
		island.terrain_chunks.update_lods(island.camera.global_position, true)
		for i in 12:
			await process_frame
		await RenderingServer.frame_post_draw
		var path := out_dir.path_join("%s_rio_%s.jpg" % [prefix, v[0]])
		root.get_texture().get_image().save_jpg(path, 0.9)
		print("shot ", path)
	quit()
