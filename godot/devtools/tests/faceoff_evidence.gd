extends SceneTree
# Face-off evidence (faceoff-3, software GL): the fight ring with overlays on against a Garfio, an Espinodo and a Rondo; the frames where the wild fighter is stalking,
# attacking (wind-up to recovery) and fleeing, six per mode, as one contact sheet per mode, and the counters table of each fight.
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 --path godot \
#     --script res://devtools/tests/faceoff_evidence.gd -- <out dir>
const Tracker := preload("res://devtools/ring/ring_tracker.gd")
const TW := 480
const TH := 270
const PER_MODE := 6
const MODES := ["stalk", "attack", "hold", "flee"]
var Scene = null
var shots := {}      ## mode -> Array of Images
var table := PackedStringArray()

func _initialize() -> void:
	Scene = load("res://devtools/ring/ring_scene.gd")
	for m in MODES:
		shots[m] = []
	_run.call_deferred()

func _grab() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.resize(TW, TH, Image.INTERPOLATE_BILINEAR)
	return img

func _sheet(imgs: Array, path: String) -> void:
	if imgs.is_empty():
		return
	var cols := 3
	var rows := (imgs.size() + cols - 1) / cols
	var sheet := Image.create(TW * cols, TH * rows, false, Image.FORMAT_RGB8)
	for i in imgs.size():
		sheet.blit_rect(imgs[i], Rect2i(0, 0, TW, TH), Vector2i((i % cols) * TW, (i / cols) * TH))
	sheet.save_jpg(path, 0.85)

func _wild_mode(sc) -> String:
	for f in sc.session.stage.cur.get("combat", {}).get("fighters", []):
		if int(f.get("world_id", -1)) == 1 and bool(f.get("alive", false)):
			return Tracker.fo_mode_name(f)
	return ""

func _fight(preset: String, ticks: int, out: String) -> void:
	var sc = Scene.new()
	sc.auto_build = false
	root.add_child(sc)
	sc.build(preset)
	sc.set_overlays(true)
	sc.session.stage.paused = false
	await process_frame
	var last := {}
	for k in ticks:
		if k % 14 == 2:
			sc.handle_key(KEY_1)
		sc.session.stage.step_ticks(1)
		sc._process(0.1)
		var mode := _wild_mode(sc)
		if mode == "" or not shots.has(mode) or shots[mode].size() >= PER_MODE:
			continue
		if k - int(last.get(mode, -99)) < 4:
			continue
		last[mode] = k
		sc.session.stage.paused = true
		sc._process(0.0)
		shots[mode].append(await _grab())
		sc.session.stage.paused = false
	table.append("| %s | %s |" % [preset, "; ".join(sc.session.tracker.fo_lines())])
	print("faceoff evidence ", preset, ": ", sc.session.tracker.fo_lines())
	sc.queue_free()
	await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp/faceoff-evidence"
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	for preset in ["garfio", "espinodo", "rondo"]:
		await _fight(preset, 700, out)
	for m in MODES:
		_sheet(shots[m], out.path_join("faceoff_%s_sheet.jpg" % m))
		print("mode ", m, ": ", shots[m].size(), " frames")
	var f := FileAccess.open(out.path_join("counters.md"), FileAccess.WRITE)
	f.store_string("| fight | face-off counters (player first, then the wild fighter) |\n|---|---|\n" + "\n".join(table) + "\n")
	f.close()
	quit(0)
