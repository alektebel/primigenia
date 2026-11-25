extends SceneTree
## Evidence for the planet step. Software GL under xvfb:
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a nice -n 10 timeout 900 godot --rendering-driver opengl3 --path godot \
##     --script res://game/planet/planet_capture.gd -- OUT_DIR [quick]
const Metrics = preload("res://game/planet/planet_metrics.gd")
const NAMES := ["cell", "creature", "band", "realm", "industry", "space"]
var _planet

func _initialize() -> void:
	_run.call_deferred()

func _shot(e: float, size: Vector2i) -> Image:
	_planet.render_size = size
	_planet.epoch = e
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = _planet.capture_image()
	img.convert(Image.FORMAT_RGB8)
	return img

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "/tmp/planet-evidence"
	var quick := args.has("quick")
	DirAccess.make_dir_recursive_absolute(out)
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	root.add_child(holder)
	_planet = load("res://game/planet/planet.tscn").instantiate()
	holder.add_child(_planet)
	_planet.size = Vector2(1280, 720)
	_planet.frozen_clock = 20.0
	_planet.libration = false
	var sizes := [Vector2i(1280, 720)] if quick else [Vector2i(1280, 720), Vector2i(1920, 1080)]
	var small: Array = []
	for sz in sizes:
		for e in 6:
			var img := await _shot(float(e), sz)
			img.save_jpg("%s/epoch%d-%s-%dx%d.jpg" % [out, e, NAMES[e], sz.x, sz.y], 0.9)
			if sz.x == 1280:
				var m := Metrics.analyze(img, float(e))
				print("epoch %d  night %.3f  lit %.3f  day mean %.1f std %.1f white %.3f" % [e, m.night_share, m.lit_fraction, m.day_mean, m.day_std, m.day_white])
	# grey sheet at 200 px, from 640x360 renders like the test
	var tiles: Array = []
	for e in 6:
		var img := await _shot(float(e), Vector2i(640, 360))
		var g := Metrics.to_grey_image(Metrics.grey_small(img))
		tiles.append(g)
	var tw: int = tiles[0].get_width()
	var th: int = tiles[0].get_height()
	var sheet := Image.create(3 * tw + 4 * 8, 2 * th + 3 * 8, false, Image.FORMAT_RGB8)
	sheet.fill(Color(0.02, 0.02, 0.02))
	for i in 6:
		sheet.blit_rect(tiles[i], Rect2i(0, 0, tw, th), Vector2i(8 + (i % 3) * (tw + 8), 8 + (i / 3) * (th + 8)))
	sheet.save_jpg(out + "/grey-sheet-200px.jpg", 0.95)
	# morph mid-frames
	var mids := Image.create(5 * 640 + 6 * 8, 360 + 16, false, Image.FORMAT_RGB8)
	mids.fill(Color(0.02, 0.02, 0.02))
	for i in 5:
		var img := await _shot(float(i) + 0.5, Vector2i(640, 360))
		mids.blit_rect(img, Rect2i(0, 0, 640, 360), Vector2i(8 + i * 648, 8))
	mids.save_jpg(out + "/morph-midframes.jpg", 0.9)
	quit(0)
