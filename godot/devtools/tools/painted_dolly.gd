extends SceneTree
## painted-2 popping check: the camera and the player (the grass torus centre) dolly forward together in small steps so tufts cross the fade bands
## (26-32 m, 75-90 m); one frame per step, the mean luminance of the ground half and the mean absolute pixel difference between steps are printed.
##   CPORE_GRASS_TIER=high CPORE_LIT=1 LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --path godot --rendering-driver opengl3 --resolution 480x270 \
##     --script res://devtools/tools/painted_dolly.gd -- [steps=24] [step=0.25] [out=/abs/dir] [grass=0|1]
## Prints "DOLLY step mean_lum mean_abs_diff" and "DOLLY max ..." (the number the brief wants under 0.06).
const Cache := preload("res://game/island/terrain_cache.gd")
const Clouds := preload("res://game/island/clouds.gd")

func _initialize() -> void:
	_run.call_deferred()

func hide_ui(n: Node) -> void:
	for c in n.get_children():
		if c is CanvasLayer or c is Label3D:
			c.visible = false
		else:
			hide_ui(c)

func lum(im: Image, y0: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for y in range(y0, im.get_height()):
		for x in im.get_width():
			var c := im.get_pixel(x, y)
			out.append(0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b)
	return out

func _run() -> void:
	await process_frame
	var steps := 24
	var step := 0.25
	var out := ""
	var grass_on := true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("steps="):
			steps = int(a.trim_prefix("steps="))
		elif a.begins_with("step="):
			step = a.trim_prefix("step=").to_float()
		elif a.begins_with("out="):
			out = a.trim_prefix("out=")
		elif a.begins_with("grass="):
			grass_on = a.trim_prefix("grass=") != "0"
	var game = root.get_node("Game")
	game.persist_settings = false
	game.settings.first_loop = true
	game.settings.island = "greybox"
	game.settings.seed = 1
	game.settings["valley/look"] = "dressed"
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
	fly.far = island.camera.far
	fly.fov = 62.0
	fly.current = true
	island.chase_enabled = false
	island.camera = fly
	island.debug_camera = fly
	game.camera = fly
	Clouds.frozen_time = 40.0
	island.day_night.force_light = 1.0
	island.day_night.force_hour = 12.5
	hide_ui(root)
	island.grass.visible = grass_on
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	var np: Vector3 = dev.sites.find("alpha-hatch").pos
	var prev := PackedFloat32Array()
	var prev_mean := 0.0
	var worst_mean := 0.0
	var worst_abs := 0.0
	for i in steps + 1:
		var z := np.z + 40.0 - step * i
		var x := np.x + 6.0
		var park := Vector3(x, 0.0, z - 4.0)
		dev.console.registry.execute("tp %.3f %.3f" % [park.x, park.z])
		fly.position = Vector3(x, game.visual_ground(x, z) + 0.8, z)
		fly.look_at(Vector3(x, game.visual_ground(x, z - 60.0) + 2.0, z - 60.0))
		Engine.time_scale = 1.0
		for k in 4:
			await process_frame
		Engine.time_scale = 0.0
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		var l := lum(im, im.get_height() / 2)
		var mean := 0.0
		for v in l:
			mean += v
		mean /= float(l.size())
		var ad := 0.0
		if prev.size() == l.size():
			for k in l.size():
				ad += absf(l[k] - prev[k])
			ad /= float(l.size())
			worst_mean = maxf(worst_mean, absf(mean - prev_mean))
			worst_abs = maxf(worst_abs, ad)
		print("DOLLY %d %.4f %.4f" % [i, mean, ad])
		if out != "" and i % 6 == 0:
			im.save_png(out.path_join("dolly-%02d.png" % i))
		prev = l
		prev_mean = mean
	print("DOLLY max_mean_delta %.4f max_mean_abs_pixel_diff %.4f" % [worst_mean, worst_abs])
	Engine.time_scale = 1.0
	quit()
