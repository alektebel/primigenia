extends SceneTree
# Bite beat card evidence (BITE-1, software GL): the card in grey-box and in the full look, one strip of wind-up frames per look, and the measured numbers.
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 --path godot \
#     --script res://devtools/arena/tests/beats_evidence.gd -- <out dir>
# A222: the strips and cards are at the default 600 ms foe wind-up; numbers.json also holds, for every choice (300 / 500 / 600 / 800 ms) and every look, the wind-up and the tell measured.
# Writes card_greybox.jpg, card_fulllook.jpg, strip_<look>.jpg (both, crouch, draw_back, grey), numbers.json. The stage is stepped by hand (paused) and the scene's own _process is off, so
# every frame is the state of a tick plus j+1 steps of 10 ms (as the engine: the stage advances first, then the scene draws): the same fight for every look (the C world does not see
# the look), the tell measured at 10 ms.

const MatrixData := preload("res://devtools/arena/matrix_data.gd")
const BeatCards := preload("res://devtools/arena/beat_cards.gd")
var Scene = null
const SUB := 10                                 # frames per tick: 10 ms of sim time each
const LOOKS := ["both", "crouch", "draw_back", "grey"]
const FRAMES := [-50, 30, 100, 200, 300, 400, 500, 610]    # ms into the wind-up of the frames of a strip (A222: the foe's bite lands at 600)

var out := ""
var numbers := {}

func _initialize() -> void:
	Scene = load("res://devtools/arena/arena_scene.gd")
	_run.call_deferred()

func _open():
	var sc = Scene.new()
	sc.auto_build = false
	sc.matrix_on = true
	root.add_child(sc)
	sc.matrix_open("beats", ["bite"])
	sc.note_log.write_csv = false
	sc.checks.write_file = false
	sc.set_process(false)
	sc.beats.practice = false
	sc.session.stage.paused = true
	await process_frame
	return sc

func _set_look(sc, look: String) -> void:
	sc.beats.greybox = look == "grey"
	if look != "grey":
		for i in sc.beats.variants().size():
			if str(sc.beats.variants()[i].id) == look:
				sc.beats.variant_i = i

## One tick of sim, then SUB frames; `grab` is called with the sub-frame index and the elapsed ms of the foe's wind-up (-1 when it has none) after each frame.
func _tick(sc, grab = null) -> void:
	sc.session.stage.acc = 0.0
	sc.session.stage.step_ticks(1)
	for j in SUB:
		sc.session.stage.acc = float(j + 1) * 0.1 / float(SUB)
		sc._process(0.1 / float(SUB))
		if grab != null:
			await grab.call(j)

func _image() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	return img

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		out = a
	DirAccess.make_dir_recursive_absolute(out)
	MatrixData.labels_path_override = "user://beats-evidence-labels.json"
	BeatCards.marks_path_override = out.path_join("beat_checks.json")
	if FileAccess.file_exists(BeatCards.marks_path_override):
		DirAccess.remove_absolute(BeatCards.marks_path_override)
	# 1. find the first wind-up of the bite: its start tick (the same world every time)
	var sc = await _open()
	var t0 := -1
	for k in 400:
		await _tick(sc)
		var w: Dictionary = sc.beats.foe_windup()
		if not w.is_empty():
			t0 = int(w.start)
			break
	numbers["first_windup_start_tick"] = t0
	sc.queue_free()
	await process_frame
	# 2. per look: a strip of frames from 100 ms before the wind-up to the tick the bite lands, and the tell the layer measured
	var strips := {}
	for look in LOOKS:
		sc = await _open()
		_set_look(sc, look)
		var frames: Array = []
		var tell_first := -1.0
		while int(sc.session.stage.cur.tick) < t0 - 2:
			await _tick(sc)
		# the frames: (tick offset from the start, sub-frame) -> label in ms into the wind-up
		var grab := func(j: int) -> void:
			var ms := (int(sc.session.stage.cur.tick) - t0) * 100 + (j + 1) * 10          # sim ms into the wind-up the frame shows
			if FRAMES.has(ms):
				var img: Image = await _image()
				frames.append({"ms": ms, "img": img})
		await _tick(sc, grab)                    # tick t0 - 1: the frame at -50 ms is taken here
		for k in 8:
			await _tick(sc, grab)
		var r: Dictionary = sc.beats.last
		strips[look] = frames
		numbers[look] = {"windup_ms": int(r.get("windup_ms", 0)), "result": str(r.get("result", "")), "tell_first_ms": snappedf(float(r.get("tell_first", -1.0)), 0.1), "tell_ms": snappedf(float(r.get("tell_ms", 0.0)), 0.1)}
		sc.queue_free()
		await process_frame
		if look == "grey" or look == "both":
			await _card(look, t0)
	# 3. the tell at every foe wind-up choice, every look
	numbers["choices"] = {}
	for fi in BeatCards.FOE_WINDUPS.size():
		var ms: int = int(BeatCards.FOE_WINDUPS[fi]) * 100
		numbers["choices"][str(ms)] = {}
		for look in LOOKS:
			sc = await _open()
			sc.beats.foe_i = fi
			sc.beats_load()
			sc.session.stage.paused = true
			_set_look(sc, look)
			for k in 120:
				await _tick(sc)
				if sc.beats.bites >= 1:
					break
			var r2: Dictionary = sc.beats.last
			numbers["choices"][str(ms)][look] = {"windup_ms": int(r2.get("windup_ms", 0)), "result": str(r2.get("result", "")), "tell_first_ms": snappedf(float(r2.get("tell_first", -1.0)), 0.1), "tell_ms": snappedf(float(r2.get("tell_ms", 0.0)), 0.1), "dodge_room_ms": snappedf(float(r2.get("tell_ms", 0.0)) - float(BeatCards.DODGE_START_MS), 0.1)}
			sc.queue_free()
			await process_frame
	for look in LOOKS:
		_strip(strips[look], out.path_join("strip_%s.jpg" % look), look)
	var f := FileAccess.open(out.path_join("numbers.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(numbers, "\t") + "\n")
	f.close()
	print("NUMBERS ", JSON.stringify(numbers))
	quit()

## The whole screen at about 350 ms into a 600 ms wind-up (the card with its panel and the fighters above it).
func _card(look: String, t0: int) -> void:
	# a fresh world to the same moment, with the layers warm
	var sc2 = await _open()
	_set_look(sc2, look)
	while int(sc2.session.stage.cur.tick) < t0:
		await _tick(sc2)
	for k in 3:
		await _tick(sc2)
	sc2.session.stage.acc = 0.05
	numbers["card_%s_tick" % look] = int(sc2.session.stage.cur.tick)
	sc2._process(0.01)
	var img: Image = await _image()
	img.save_jpg(out.path_join("card_%s.jpg" % ("greybox" if look == "grey" else "fulllook")), 0.9)
	sc2.queue_free()
	await process_frame

## The frames side by side, cropped to the fighters (the middle of the picture above the card). Left to right: -50, 30, 100, 200, 300, 400, 500, 610 ms into the wind-up.
func _strip(frames: Array, path: String, look: String) -> void:
	if frames.is_empty():
		return
	var cw := 400
	var ch := 300
	var sheet := Image.create(cw * frames.size(), ch + 22, false, Image.FORMAT_RGB8)
	sheet.fill(Color(0.05, 0.05, 0.06))
	for i in frames.size():
		var img: Image = frames[i].img
		var crop := Rect2i(img.get_width() / 2 - cw / 2, 40, cw, ch)
		sheet.blend_rect(img.get_region(crop), Rect2i(0, 0, cw, ch), Vector2i(i * cw, 22))
	sheet.save_jpg(path, 0.9)
