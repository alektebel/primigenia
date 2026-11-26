extends SceneTree
# Fight ring evidence sheets (software GL):
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 --path godot \
#     --script res://devtools/tests/ring_evidence.gd -- <out dir>
# ring_full_1280x720.jpg (one frame, whole HUD), ring_runner_sheet.jpg (bite a fleeing runner, overlays on, 4 frames),
# ring_dummy_sheet.jpg (a dummy fight, 4 frames), ring_kiter_sheet.jpg (the kiter, 2 frames).

var Scene = null
const TW := 640
const TH := 360

func _initialize() -> void:
	Scene = load("res://devtools/ring/ring_scene.gd")
	_run.call_deferred()

func _shot(sc, ticks: int) -> Image:
	for i in ticks:
		sc.session.stage.step_ticks(1)
		sc._process(0.1)
	sc.session.stage.paused = true
	sc._process(0.0)
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	return img

func _sheet(imgs: Array, path: String, cols := 2) -> void:
	var rows := (imgs.size() + cols - 1) / cols
	var sheet := Image.create(TW * cols, TH * rows, false, Image.FORMAT_RGB8)
	for i in imgs.size():
		var im: Image = imgs[i]
		im.resize(TW, TH, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(im, Rect2i(0, 0, TW, TH), Vector2i((i % cols) * TW, (i / cols) * TH))
	sheet.save_jpg(path, 0.85)

func _scene(preset: String, overlays: bool):
	var sc = Scene.new()
	sc.auto_build = false
	root.add_child(sc)
	sc.build(preset)
	sc.set_overlays(overlays)
	sc.session.stage.paused = false
	await process_frame
	return sc

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp/ring-evidence"
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	# runner
	var sc = await _scene("runner", true)
	var frames: Array = [await _shot(sc, 2)]
	sc.handle_key(KEY_1)
	sc.session.stage.paused = false
	frames.append(await _shot(sc, 10))
	sc.session.stage.paused = false
	frames.append(await _shot(sc, 12))
	sc.session.stage.paused = false
	frames.append(await _shot(sc, 60))
	var full: Image = frames[3].duplicate()
	full.save_jpg(out.path_join("ring_full_1280x720.jpg"), 0.88)
	_sheet(frames, out.path_join("ring_runner_sheet.jpg"))
	print("runner: ", sc.session.summary_line())
	sc.queue_free()
	await process_frame
	# dummy
	sc = await _scene("dummy", true)
	frames = [await _shot(sc, 2)]
	sc.handle_key(KEY_1)
	sc.session.stage.paused = false
	frames.append(await _shot(sc, 25))
	sc.session.stage.paused = false
	frames.append(await _shot(sc, 25))
	sc.session.stage.paused = false
	frames.append(await _shot(sc, 100))
	_sheet(frames, out.path_join("ring_dummy_sheet.jpg"))
	print("dummy: ", sc.session.summary_line())
	sc.queue_free()
	await process_frame
	# kiter
	sc = await _scene("kiter", true)
	frames = [await _shot(sc, 5)]
	sc.session.stage.paused = false
	frames.append(await _shot(sc, 40))
	_sheet(frames, out.path_join("ring_kiter_sheet.jpg"))
	sc.queue_free()
	quit(0)
