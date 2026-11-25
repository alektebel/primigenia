extends SceneTree
## Single frames of the planet for evidence: epochs, longitudes, size, optional pole view.
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a nice -n 10 timeout 600 godot --rendering-driver opengl3 --path godot \
##     --script res://game/planet/planet_shots.gd -- OUT_DIR [epochs=1,4] [phases=0] [w=1920] [q=0.85] [tilt=60] [full=1] [tag=x]
## `tilt` and `full` use the evidence hooks (a tilt override, the whole disc in frame); the default is the launch framing.
var _planet

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "/tmp/planet-shots"
	var epochs := PackedStringArray(["1"])
	var phases := PackedStringArray(["0"])
	var w := 1920
	var q := 0.85
	var tilt := -999.0
	var full := false
	var tag := ""
	for a in args:
		if a.begins_with("epochs="):
			epochs = a.get_slice("=", 1).split(",")
		elif a.begins_with("phases="):
			phases = a.get_slice("=", 1).split(",")
		elif a.begins_with("w="):
			w = int(a.get_slice("=", 1))
		elif a.begins_with("q="):
			q = float(a.get_slice("=", 1))
		elif a.begins_with("tilt="):
			tilt = float(a.get_slice("=", 1))
		elif a.begins_with("full="):
			full = a.get_slice("=", 1) == "1"
		elif a.begins_with("tag="):
			tag = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out)
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	root.add_child(holder)
	_planet = load("res://game/planet/planet.tscn").instantiate()
	holder.add_child(_planet)
	_planet.frozen_clock = 20.0
	_planet.spin = false
	_planet.render_size = Vector2i(w, w * 9 / 16)
	if tilt > -900.0:
		_planet.debug_tilt = tilt
	if full:
		_planet.debug_center_frac = Vector2(0.5, 0.5)
		_planet.debug_radius_frac = 0.46
	for ps in phases:
		_planet.phase_deg = float(ps)
		for es in epochs:
			_planet.epoch = float(es)
			for k in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			var img: Image = _planet.capture_image()
			img.convert(Image.FORMAT_RGB8)
			img.save_jpg("%s/%se%s-p%s.jpg" % [out, tag, es, ps], q)
	quit(0)
