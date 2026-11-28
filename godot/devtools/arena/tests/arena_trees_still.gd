extends SceneTree
## Evidence: the painted (style C) trees around each loop lab arena. Software GL:
##   LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --resolution 960x540 --path godot \
##     --script res://devtools/arena/tests/arena_trees_still.gd -- <out dir>
## Writes trees_fight.jpg, trees_song.jpg and prints the tree counts and the nearest tree to the floor.
var Scene = null   # loaded after the autoloads exist (a preload fails to compile under --script)

func _initialize() -> void:
	Scene = load("res://devtools/arena/arena_scene.gd")
	_run.call_deferred()

func _run() -> void:
	var out := "/tmp/arena-trees"
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(960, 540)
	for preset in ["lab_fight", "lab_song"]:
		var sc = Scene.new()
		sc.auto_build = false
		root.add_child(sc)
		var err: String = sc.build(preset)
		if err != "":
			printerr(err)
		sc.checks.write_file = false
		sc.session.stage.paused = true
		var f = sc.get_node("PaintForest")
		var n := 0
		for k in f.instances:
			n += int(f.instances[k])
		print(preset, " trees: ", n, " ", f.instances)
		sc.cam_pitch = 0.16
		sc.cam_dist = 22.0
		sc.cam_yaw = PI * 0.0 if preset == "lab_song" else PI
		for i in 6:
			sc._process(0.1)
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_jpg("%s/trees_%s.jpg" % [out, preset.substr(4)], 0.85)
		sc.queue_free()
		await process_frame
	quit()
