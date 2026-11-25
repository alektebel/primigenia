extends SceneTree
## Longitude sheets of the planet: for each epoch, N longitudes around the world, rendered at 1920x1080 and shown at half size in a 4 x 2 sheet.
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a nice -n 10 timeout 1200 godot --rendering-driver opengl3 --path godot \
##     --script res://game/planet/planet_sheet.gd -- OUT_DIR [epochs=0,1,2,3,4,5] [w=1920] [n=8] [q=0.85]
var _planet

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "/tmp/planet-sheets"
	var epochs := PackedStringArray(["0", "1", "2", "3", "4", "5"])
	var w := 1920
	var n := 8
	var q := 0.85
	for a in args:
		if a.begins_with("epochs="):
			epochs = a.get_slice("=", 1).split(",")
		elif a.begins_with("w="):
			w = int(a.get_slice("=", 1))
		elif a.begins_with("n="):
			n = int(a.get_slice("=", 1))
		elif a.begins_with("q="):
			q = float(a.get_slice("=", 1))
	var h := w * 9 / 16
	DirAccess.make_dir_recursive_absolute(out)
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	root.add_child(holder)
	_planet = load("res://game/planet/planet.tscn").instantiate()
	holder.add_child(_planet)
	_planet.size = Vector2(1280, 720)
	_planet.frozen_clock = 20.0
	_planet.spin = false
	_planet.render_size = Vector2i(w, h)
	var tw := w / 2
	var th := h / 2
	for es in epochs:
		var e := float(es)
		var cols := (n + 1) / 2
		var sheet := Image.create(cols * tw, 2 * th, false, Image.FORMAT_RGB8)
		for i in n:
			_planet.phase_deg = 360.0 * float(i) / float(n)
			_planet.epoch = e
			for k in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			var img: Image = _planet.capture_image()
			img.convert(Image.FORMAT_RGB8)
			img.resize(tw, th, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(img, Rect2i(0, 0, tw, th), Vector2i((i % cols) * tw, (i / cols) * th))
		sheet.save_jpg("%s/lon-epoch%d.jpg" % [out, int(e)], q)
		print("sheet epoch ", e)
	quit(0)
