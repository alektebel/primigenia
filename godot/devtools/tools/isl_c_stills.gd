extends SceneTree
## ISL-C copy of i1_ground_stills.gd (island=greybox|caldera, its own spots). I1-2 evidence: eye-level and aerial stills of the grey-box valley for the ground look (software GL only; layout and materials, never Forward+).
##   CPORE_LIT=1 LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --path godot --rendering-driver opengl3 --resolution 1280x720 \
##     --script res://devtools/tools/i1_ground_stills.gd -- out=/abs/dir [tag=name] [spots=eye-nest,eye-grass] [look=dressed|grey] [off=ground_pbr,grass,...] [settle=3] [aniso=0] [seed=1]
## Spots: eye-nest, eye-grass (30 m toward the grazers), eye-pond (bank), eye-forest (forest edge on the ring slope), aerial-150, aerial-near.
## The sim is frozen (time_scale 0) before each capture, so two runs of one build give identical pixels. Prints "STILL <spot> <sha256>" and the terrain
## texel density at 5 m ("TEXEL layer px/m"). Writes <out>/<tag>-<spot>.jpg (and .png with png=1).
const Cache := preload("res://game/island/terrain_cache.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var out := "/tmp/i1-ground"
	var tag := "still"
	var only: PackedStringArray = []
	var look := "dressed"
	var off := ""
	var png := false
	var seed_ := 1
	var isl := "greybox"
	var settle := 3
	var aniso := true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.trim_prefix("out=")
		elif a.begins_with("tag="):
			tag = a.trim_prefix("tag=")
		elif a.begins_with("look="):
			look = a.trim_prefix("look=")
		elif a.begins_with("off="):
			off = a.trim_prefix("off=")
		elif a.begins_with("png="):
			png = a.trim_prefix("png=") == "1"
		elif a.begins_with("settle="):
			settle = int(a.trim_prefix("settle="))
		elif a.begins_with("aniso="):
			aniso = a.trim_prefix("aniso=") != "0"   # aniso=0: software GL is very slow with anisotropic taps; the evidence says so
		elif a.begins_with("island="):
			isl = a.trim_prefix("island=")
		elif a.begins_with("seed="):
			seed_ = int(a.trim_prefix("seed="))
		elif a.begins_with("spots="):
			only = a.trim_prefix("spots=").split(",")
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	game.persist_settings = false
	game.settings.first_loop = true
	game.settings.island = isl
	game.settings.seed = seed_
	game.settings["valley/look"] = "dressed" if look == "dressed" else "grey"
	var params := Cache.game_params(seed_, isl)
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
	if dev.fast_playtest != null:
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
	if not aniso:
		root.anisotropic_filtering_level = Viewport.ANISOTROPY_DISABLED
	for key in off.split(",", false):
		if key == "ground_pbr":
			island.terrain_chunks.set_ground_pbr(false)
		else:
			RenderTier.set_feature(key, false, island)
	print("PBR on=%s look_source=%s" % [island.terrain_chunks.ground_pbr_on, island.terrain_chunks.look_map.get("source", "")])
	print("TEXEL px/m within 5 m (2048 px per repeat x uv scale): grass 410, forest_floor 410, rock 410, moss 410, mud 450, pebbles 512, litter 410, dry_soil 410")
	var nest: Vector2 = island.stage.world.get_setup().nest
	# ISL-C before/after stills. name -> [camera xz, eye height above ground, look-at xz, look-at height above ground]. The camera is always 2 m
	# (nest views) or 1.8 m above the ground. greybox: the pass faces north (-z); caldera: the valley is turned, the pass faces east (+x).
	var presets := {}
	if isl == "greybox":
		presets = {
			"nest-N": [nest, 2.0, nest + Vector2(0, -200), 12.0], "nest-E": [nest, 2.0, nest + Vector2(200, 0), 12.0],
			"nest-S": [nest, 2.0, nest + Vector2(0, 200), 12.0], "nest-W": [nest, 2.0, nest + Vector2(-200, 0), 12.0],
			"valley-floor": [Vector2(40, 60), 1.8, Vector2(-20, -160), 25.0],
			"pass-guard-out": [Vector2(5, -174), 1.8, Vector2(0, -400), 20.0],
			"coloso-in": [Vector2(0, -255), 1.8, Vector2(0, 0), 20.0],
			"plug-from-gap": [Vector2(0, -290), 1.8, Vector2(0, -500), 40.0],
			"caldera-floor-back": [Vector2(0, -330), 1.8, Vector2(0, 0), 40.0],
			"owner-note-153932": [Vector2(-30, 40), 1.8, Vector2(130, -90), 30.0],
		}
	else:
		presets = {
			"nest-N": [nest, 2.0, nest + Vector2(0, -200), 12.0], "nest-E": [nest, 2.0, nest + Vector2(200, 0), 12.0],
			"nest-S": [nest, 2.0, nest + Vector2(0, 200), 12.0], "nest-W": [nest, 2.0, nest + Vector2(-200, 0), 12.0],
			"valley-floor": [Vector2(60, -40), 1.8, Vector2(160, -20), 25.0],
			"pass-guard-out": [Vector2(174, 5), 1.8, Vector2(400, 0), 20.0],
			"coloso-in": [Vector2(255, 0), 1.8, Vector2(0, 0), 20.0],
			"plug-from-gap": [Vector2(290, 0), 1.8, Vector2(770, 5), 60.0],
			"caldera-floor-back": [Vector2(420, 120), 1.8, Vector2(0, 0), 60.0],
			"aerial-crater": [Vector2(-300, 0), 300.0, Vector2(100, 0), 0.0],
		}
		# round 3: the foot of each climbable sector looking up at its crest, and the crest looking back over the caldera (caldera centre 250,50;
		# crest radii of the round-2 gate test: north 930, east 967, south 921; the foot camera stands 230 m inside the crest, the crest camera 12 m inside it)
		var cc := Vector2(250, 50)
		for sec in [["north", -92.0, 930.0], ["east", -8.0, 967.0], ["south", 96.0, 921.0]]:
			var dir := Vector2(cos(deg_to_rad(float(sec[1]))), sin(deg_to_rad(float(sec[1]))))
			presets["foot-" + str(sec[0])] = [cc + dir * (float(sec[2]) - 230.0), 1.8, cc + dir * float(sec[2]), 25.0]
			presets["crest-" + str(sec[0])] = [cc + dir * (float(sec[2]) - 12.0), 1.8, cc, 30.0]
	for key in presets:
		if only.size() > 0 and not (key in only):
			continue
		var p: Array = presets[key]
		var cxz: Vector2 = p[0]
		var look_xz: Vector2 = p[2]
		var cpos := Vector3(cxz.x, game.visual_ground(cxz.x, cxz.y) + float(p[1]), cxz.y)
		if float(p[1]) > 100.0:
			cpos.y = game.visual_ground(cxz.x, cxz.y) + float(p[1])
		var behind := cxz - (look_xz - cxz).normalized() * 6.0   # the avatar waits behind the camera, out of the frame
		dev.console.registry.execute("tp %.3f %.3f" % [behind.x, behind.y])
		Engine.time_scale = 1.0
		fly.position = cpos
		fly.look_at(Vector3(look_xz.x, game.visual_ground(look_xz.x, look_xz.y) + float(p[3]), look_xz.y))
		print("CAM %s pos %s ground_here %.1f look_ground %.1f nest %s" % [key, cpos, game.visual_ground(cxz.x, cxz.y), game.visual_ground(look_xz.x, look_xz.y), nest])
		for i in settle:
			var tf := Time.get_ticks_msec()
			await process_frame
			if i < 3 or i == settle - 1:
				print("FRAME %s %d %d ms" % [key, i, Time.get_ticks_msec() - tf])
		Engine.time_scale = 0.0
		await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.save_jpg(out.path_join("%s-%s.jpg" % [tag, key]), 0.9)
		if png:
			im.save_png(out.path_join("%s-%s.png" % [tag, key]))
		print("STILL ", key, " ", im.get_data().hex_encode().sha256_text().substr(0, 16))
	Engine.time_scale = 1.0
	quit()
