extends SceneTree
# Face-off evidence (faceoff-4, software GL): the fight ring with the lock-on camera. One 6-frame sheet of a scripted fight against a Garfio:
# circle (D held), wind-up, lunge, recovery, dodge, leave; and the counters of the fight.
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 --path godot \
#     --script res://devtools/tests/faceoff4_evidence.gd -- <out dir>
const TW := 640
const TH := 360
var Scene = null
var shots: Array = []
var labels: Array = []
var keys := {"forward": false, "back": false, "left": false, "right": false, "sprint": false, "run": false}

func _initialize() -> void:
	Scene = load("res://devtools/ring/ring_scene.gd")
	_run.call_deferred()

func _grab(sc, label: String) -> void:
	sc.session.stage.paused = true
	sc._process(0.0)
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.resize(TW, TH, Image.INTERPOLATE_BILINEAR)
	shots.append(img)
	labels.append(label)
	sc.session.stage.paused = false

func _wild(sc) -> Dictionary:
	for f in sc.session.stage.cur.get("combat", {}).get("fighters", []):
		if int(f.get("world_id", -1)) == 1 and bool(f.get("alive", false)):
			return f
	return {}

func _sheet(path: String) -> void:
	var cols := 3
	var rows := (shots.size() + cols - 1) / cols
	var sheet := Image.create(TW * cols, TH * rows, false, Image.FORMAT_RGB8)
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(0, 0, TW, TH), Vector2i((i % cols) * TW, (i / cols) * TH))
	sheet.save_jpg(path, 0.85)

# Leaving (S + Shift): against a dummy that never moves, so the gap shows the 24 m rule: the player turns and runs, and the fight ends FLED.
func _leave(out: String) -> void:
	var sc = Scene.new()
	sc.auto_build = false
	root.add_child(sc)
	sc.build("dummy")
	sc.set_overlays(false)
	sc.player_input.keys_override = keys
	var st = sc.session.stage
	st.paused = false
	await process_frame
	var mid := false
	var gap := 0.0
	var fought := false
	var act_t := 0
	for k in 900:
		keys.back = false; keys.sprint = false; keys.run = false
		var active: bool = int(st.cur.get("active", -1)) >= 0
		fought = fought or active
		if k == 1:
			sc.handle_key(KEY_1)
		if active and k % 2 == 0:
			st.debug_now({"op": 4, "id": 0, "x": -1.0, "z": -1.0})
		if active:
			act_t += 1
		if active and act_t > 8:
			keys.back = true
			keys.sprint = true
			keys.run = true
			var p: Dictionary = st.cur.entities[0]
			var e: Dictionary = st.cur.entities[1]
			gap = Vector2(float(p.x) - float(e.x), float(p.z) - float(e.z)).length()
			if gap >= 10.0 and not mid:
				mid = true
				await _grab(sc, "leave: S + Shift turns the player round and it runs; the camera keeps both in frame (centre gap %.1f m)" % gap)
		elif fought and not active:
			labels.append("the fight ended FLED at a centre gap of about %.1f m" % gap)
			break
		if k % 40 == 0 and OS.get_environment("DBG") == "1":
			print("leave k ", k, " active ", active, " act_t ", act_t, " gap ", gap, " P ", st.cur.entities[0].x, ",", st.cur.entities[0].z, " F ", st.cur.entities[1].dead, " hp ", st.cur.entities[0].hp, " ph ", st.cur.combat.fighters.map(func(f): return [f.move, f.phase, f.fo_mode]))
		st.step_ticks(1)
		sc._process(0.1)
	sc.queue_free()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp/faceoff4-evidence"
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	var sc = Scene.new()
	sc.auto_build = false
	root.add_child(sc)
	sc.build("garfio")
	sc.set_overlays(false)
	sc.player_input.keys_override = keys
	sc.session.stage.paused = false
	await process_frame
	var st = sc.session.stage
	var want := {"circle": false, "wind": false, "lunge": false, "recover": false, "dodge": false, "leave_mid": false}
	var phase := 0                      # the scripted player: 0 close in, 1 circle (D), 2 fight (bite), 3 dodge, 4 leave
	var t_phase := 0
	var left_gap := 0.0
	for k in 1600:
		t_phase += 1
		if k % 50 == 0 and OS.get_environment("DBG") == "1":
			print("k ", k, " phase ", phase, " active ", int(st.cur.get("active", -1)), " gap ", Vector2(float(st.cur.entities[0].x) - float(st.cur.entities[1].x), float(st.cur.entities[0].z) - float(st.cur.entities[1].z)).length(), " hp ", st.cur.entities[1].hp, " P ", st.cur.entities[0].x, ",", st.cur.entities[0].z, " F ", st.cur.entities[1].x, ",", st.cur.entities[1].z, " view ", sc.player_input.view_yaw, " camyaw ", sc.cam_yaw, " sample ", sc.player_input.sample())
		var w := _wild(sc)
		if k % 4 == 0 and int(st.cur.get("active", -1)) >= 0:
			st.debug_now({"op": 4, "id": 0, "x": -1.0, "z": -1.0})       # the evidence run keeps the player alive: it shows the movement, not the balance
		var active: bool = int(st.cur.get("active", -1)) >= 0
		keys.forward = false; keys.right = false; keys.back = false; keys.sprint = false; keys.run = false
		match phase:
			0:
				if t_phase == 1:
					sc.handle_key(KEY_1)          # the attack order runs the player in; the Garfio never starts a fight on its own (A31)
				if active and t_phase > 20:
					phase = 1; t_phase = 0
			1:
				keys.right = true
				if t_phase == 5 and not want.circle:
					want.circle = true
					await _grab(sc, "circle: D held, both face each other")
				if t_phase > 40:
					phase = 2; t_phase = 0
			2:
				if t_phase % 12 == 3 and not want.wind:
					sc.handle_key(KEY_1)
				if not w.is_empty():
					var mv := int(w.get("move", -1))
					var ph := int(w.get("phase", 0))
					if mv >= 0 and mv != 2 and mv != 5 and ph == 1 and not want.wind and int(w.get("phase_tick", 0)) >= 1:
						want.wind = true
						await _grab(sc, "wind-up: the Garfio crouches and draws back")
					elif mv >= 0 and ph == 2 and not want.lunge and want.wind:
						want.lunge = true
						await _grab(sc, "lunge")
					elif mv >= 0 and ph == 3 and not want.recover and want.lunge:
						want.recover = true
						await _grab(sc, "recovery: the punish window")
				if want.recover and t_phase > 30:
					phase = 3; t_phase = 0
			3:
				if t_phase == 2:
					st.queue_order({"verb": 9, "dir": 2})
				if t_phase == 8 and not want.dodge:
					want.dodge = true
					await _grab(sc, "dodge: a quick hop, facing kept")
				if t_phase > 30:
					break
		st.step_ticks(1)
		sc._process(0.1)
	sc.queue_free()
	await process_frame
	await _leave(out)
	_sheet(out.path_join("ring_fight_sheet.jpg"))
	var f := FileAccess.open(out.path_join("ring_fight_sheet.txt"), FileAccess.WRITE)
	f.store_string("\\n".join(PackedStringArray(labels)) + "\\nframes: %d\\n" % shots.size())
	f.close()
	print("faceoff4 evidence: ", labels, " last gap ", left_gap)
	quit(0)
