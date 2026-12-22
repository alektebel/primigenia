extends SceneTree
## The player wading in the valley's shallow west marsh (about 0.5 m deep at (-85, 70) m): stills and a clip, software GL only:
##   CPORE_WATER=d LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 24 --resolution 1280x720 \
##     --path godot --script res://devtools/water_ab/wade_shots.gd -- <out dir> <prefix> [clip_frames]
## The stage runs in real (fixed-step) time; a walk order is queued whenever the queue is empty, to the east, across the marsh.

const TerrainCache := preload("res://game/island/terrain_cache.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "/tmp/wade"
	var prefix: String = args[1] if args.size() > 1 else OS.get_environment("CPORE_WATER")
	var clip := int(args[2]) if args.size() > 2 else 72
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	var game = root.get_node("Game")
	game.settings.wild = false
	game.set_island(TerrainCache.get_or_build(TerrainCache.game_params(1, "greybox")).entry)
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
	var stage = island.stage
	print("water variant: ", island.water.variant)
	stage.debug_now({"op": 6, "a": 3})
	var rc: int = stage.debug_now({"op": 1, "id": 0, "x": -91.0, "z": 70.0})
	print("teleport rc ", rc)
	stage.step_ticks(2)
	for i in 20:
		await process_frame
	var f := 0
	var total := 24 + clip
	while f < total:
		if f >= 12 and stage._order_queue.is_empty():
			stage.queue_order({"verb": 3, "hx": 32767, "hz": 0, "sprint": 0})
		var p: Vector3 = island.hosts[0].global_position
		var gy: float = game.visual_ground(p.x, p.z)
		# above the surface, close and looking down, so the legs under water are visible
		var lv: float = island.water.level_at(p.x, p.z)
		var surface: float = gy if is_nan(lv) else maxf(lv, gy)
		var cam_pos := p + Vector3(0.7, 0.0, 2.7)
		cam_pos.y = surface + 1.35
		island.camera.position = cam_pos
		island.camera.look_at(Vector3(p.x, surface, p.z))
		island.camera.fov = 55.0
		island.camera.far = 9000.0
		await process_frame
		if f == 14 or f == 24 + 20:
			await RenderingServer.frame_post_draw
			var path := out_dir.path_join("%s_vadeo_%d.jpg" % [prefix, f])
			root.get_texture().get_image().save_jpg(path, 0.9)
			print("shot ", path, " player ", p, " ground ", gy, " water ", surface, " depth ", surface - gy)
		if f >= 24:
			await RenderingServer.frame_post_draw
			var cdir := out_dir.path_join("%s_wade_clip" % prefix)
			DirAccess.make_dir_recursive_absolute(cdir)
			root.get_texture().get_image().save_jpg(cdir.path_join("%04d.jpg" % (f - 24)), 0.85)
		f += 1
	quit()
