extends SceneTree
## Software-GL evidence. args: absolute output directory, optional preset ids.
func _initialize() -> void:
	_run()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("TS stills require a real software-GL display; headless dummy renderer cannot capture images")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var scene: Node = load("res://ts_play.tscn").instantiate()
	root.add_child(scene)
	var ids: Array = range(1,11)
	if args.size() > 1:
		ids = []
		for i in range(1,args.size()): ids.append(int(args[i]))
	var rows: Array = []
	for _i in 10: await process_frame
	var styles: Array = [0,1,2]
	if OS.get_environment("TS_STYLES") != "":
		styles = []
		for ch in OS.get_environment("TS_STYLES"): styles.append("ABC".find(ch))
	var grass_b := OS.get_environment("TS_GRASS") == "B"
	for id in ids:
		Engine.time_scale = 1.0
		scene.goto_preset(id)
		# Settle with time running and rendering on (bounded by wall clock), then freeze shader time.
		var t0 := Time.get_ticks_msec()
		var frames := 0
		var limit := int(OS.get_environment("TS_SETTLE_MS")) if OS.get_environment("TS_SETTLE_MS") != "" else 300000
		# Drive the streamer by hand without rendering: a software-GL frame costs seconds, the jobs only need CPU.
		while frames < 40 or (not scene.veg.is_settled() and Time.get_ticks_msec()-t0 < limit):
			scene.veg._process(0.3)
			OS.delay_msec(15)
			frames += 1
		print("TS_SETTLED preset=%d frames=%d ms=%d settled=%s" % [id,frames,Time.get_ticks_msec()-t0,scene.veg.is_settled()])
		for _i in 3: await process_frame
		Engine.time_scale = 0.0
		for style in styles:
			scene.set_painted_grass(grass_b and style > 0)
			scene.set_style(style)
			for i in 4: await process_frame
			await RenderingServer.frame_post_draw
			var stats := FROverlay.sample(root)
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			var path := "%s/%s_preset%02d.jpg" % [out,["A","B","C"][style],id]
			img.save_jpg(path,0.92)
			stats["style"] = ["A","B","C"][style]
			stats["preset"] = id
			stats["camera"] = str(scene.cam.position)
			stats["settled"] = scene.veg.is_settled()
			stats["renderer"] = RenderingServer.get_current_rendering_method()
			stats["resolution"] = str(root.size)
			rows.append(stats)
			print("TS_SHOT ",JSON.stringify(stats))
			var f := FileAccess.open(out+"/metrics.json",FileAccess.WRITE)
			f.store_string(JSON.stringify(rows,"\t"))
	quit()
