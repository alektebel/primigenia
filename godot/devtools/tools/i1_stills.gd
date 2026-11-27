extends SceneTree
## I1-1 evidence: fixed-camera stills of the greybox valley (software GL only). The sim is frozen (time_scale 0) before each capture so two runs
## of the same build give identical pixels; this is how "light tier unchanged" is checked (diff = 0).
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --path godot --rendering-driver opengl3 --resolution 640x360 \
##     --script res://devtools/tools/i1_stills.gd -- out=/abs/dir [tag=name] [spots=nest,pass]
## Writes <out>/<tag>-<spot>.png and prints "STILL <spot> <sha256 of the pixels>".
const Cache := preload("res://game/island/terrain_cache.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var out := "/tmp/i1-stills"
	var tag := "still"
	var only: PackedStringArray = []
	var look := "grey"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.trim_prefix("out=")
		elif a.begins_with("tag="):
			tag = a.trim_prefix("tag=")
		elif a.begins_with("look="):
			look = a.trim_prefix("look=")
		elif a.begins_with("spots="):
			only = a.trim_prefix("spots=").split(",")
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	game.persist_settings = false
	game.settings.first_loop = true
	game.settings.island = "greybox"
	game.settings.seed = 1
	game.settings["valley/look"] = "dressed" if look == "dressed" else "grey"
	var params := Cache.game_params(1, "greybox")
	var entry := Cache.load_entry(params)
	if entry.is_empty():
		entry = Cache.build(params, CporeTerrain.new())
	game.set_island(entry)
	var island = load("res://game/island/island.tscn").instantiate()
	island.tree_entered.connect(func(): current_scene = island, CONNECT_ONE_SHOT)
	root.add_child(island)
	while island._building:
		await process_frame
	var dev = root.get_node("Dev")
	dev.fast_playtest.set_active(false)
	var fly := Camera3D.new()
	island.add_child(fly)
	fly.fov = 48.0
	fly.far = island.camera.far
	fly.current = true
	island.chase_enabled = false
	island.camera = fly
	island.debug_camera = fly
	game.camera = fly
	for pair in [["nest", "alpha-hatch"], ["pass", "alpha-pass"], ["ledge", "alpha-ledge-lip"]]:
		if only.size() > 0 and not (pair[0] in only):
			continue
		var site = dev.sites.find(pair[1])
		var pos: Vector3 = site.pos
		pos.y = game.visual_ground(pos.x, pos.z)
		dev.console.registry.execute("tp %.3f %.3f" % [pos.x, pos.z])
		Engine.time_scale = 1.0
		fly.position = pos + Vector3(0, 2.2, 7.0)
		fly.look_at(pos + Vector3(0, 1.2, -4))
		for i in 12:
			await process_frame
		Engine.time_scale = 0.0
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.save_png(out.path_join("%s-%s.png" % [tag, pair[0]]))
		print("STILL ", pair[0], " ", im.get_data().hex_encode().sha256_text().substr(0, 16))
	Engine.time_scale = 1.0
	quit()
