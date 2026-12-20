extends SceneTree
## Blob lab evidence (software GL): one still per style with an attack shape on screen, a contact sheet of all 15 moves in wind-up and active, and the
## frame time with 1 and 4 foes.
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 --path godot \
##     --script res://lab/blobs/tests/blob_lab_evidence.gd -- <out dir>
const Blob := preload("res://lab/blobs/core/blob.gd")

var out := ""
var lab = null

func _initialize() -> void:
	_run.call_deferred()

func _make(args: String):
	if lab != null:
		lab.queue_free()
		await process_frame
	lab = load("res://lab/blobs/blob_lab.tscn").instantiate()
	lab.args = args
	root.add_child(lab)
	lab.set_physics_process(false)
	lab.sim.auto_reset = false
	lab.marks.dir = "user://blob_lab_evidence"
	await process_frame
	return lab

func _frames(n: int, ctrl := {}) -> void:
	for i in n:
		lab.sim.player_ctrl = ctrl.duplicate()
		lab.sim.step(1.0 / 60.0)
		lab.sim.clear_events()
		lab._process(1.0 / 60.0)
		await process_frame

func _grab(path: String, w := 0, h := 0) -> Image:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if w > 0:
		img.resize(w, h, Image.INTERPOLATE_BILINEAR)
	if path != "":
		img.save_jpg(path, 0.88)
		print("wrote ", path)
	return img

## Steps until `b` is `frac` of the way through its wind-up (or in `phase`), keeping the camera settling.
func _until(b, phase: int, frac := 0.85, max_steps := 400) -> void:
	for i in max_steps:
		await _frames(1)
		if b.move != "" and b.phase == phase and (phase != Blob.PH_WINDUP or b.t >= frac * b.mv.windup_s):
			return

func _run() -> void:
	out = "docs/evidence/lab/blobs"
	for a in OS.get_cmdline_user_args():
		out = a
	DirAccess.make_dir_recursive_absolute(out)
	await _style_stills()
	await _four_foes()
	await _move_sheet()
	await _frame_time()
	quit()

func _place(player_pos: Vector2, foe_pos: Vector2) -> void:
	var s = lab.sim
	s.player.pos = player_pos
	s.player.yaw = atan2(foe_pos.x - player_pos.x, foe_pos.y - player_pos.y)
	for b in s.blobs:
		if b.team == "foe":
			b.pos = foe_pos
			b.yaw = atan2(player_pos.x - foe_pos.x, player_pos.y - foe_pos.y)
			b.hp = 1e5
			b.hp_max = 1e5
	lab.chase.cut()
	lab.chase.yaw = PI
	lab.chase.view_yaw = PI

func _style_stills() -> void:
	# duel: you lunge a charge at a locked foe; the lock ring, the lane and the wind-up fill
	await _make("duel:charger")
	lab.sim.config.foe_brain = "dummy"
	lab.sim.apply_foe_config()
	_place(Vector2(0, -4), Vector2(0, 2.5))
	await _frames(90)
	lab.sim.start_move(lab.sim.player, "charge")
	await _until(lab.sim.player, Blob.PH_WINDUP, 0.8)
	await _grab(out + "/still_duel.jpg")
	# melee: a foe winds up a stomp next to you (full circle), you can walk out of it
	await _make("melee:biter")
	lab.sim.config.foe_kit = "charger"
	lab.sim.config.foe_brain = "dummy"
	lab.sim.apply_foe_config()
	_place(Vector2(-1.2, -2.6), Vector2(0.8, 0.6))
	await _frames(60)
	lab.sim.start_move(lab.sim.blobs[1], "stomp")
	await _until(lab.sim.blobs[1], Blob.PH_WINDUP, 0.85)
	await _grab(out + "/still_melee.jpg")
	# target: spit winding up toward a picked foe
	await _make("target:spitter")
	lab.sim.config.foe_brain = "dummy"
	lab.sim.apply_foe_config()
	_place(Vector2(0, -5), Vector2(0, 2.0))
	await _frames(1, {"cycle_target": true})
	await _frames(60)
	lab.sim.start_move(lab.sim.player, "quill_volley")
	await _until(lab.sim.player, Blob.PH_WINDUP, 0.85)
	await _grab(out + "/still_target.jpg")
	# softlock: flame cone active while strafing with the lock held
	await _make("softlock:fire")
	lab.sim.config.foe_brain = "dummy"
	lab.sim.apply_foe_config()
	_place(Vector2(-1.0, -3.0), Vector2(0.3, 0.0))
	await _frames(40, {"hold": true})
	lab.sim.start_move(lab.sim.player, "flame")
	await _until(lab.sim.player, Blob.PH_ACTIVE)
	await _frames(8, {"hold": true, "move": Vector2(1, 0)})
	await _grab(out + "/still_softlock.jpg")

func _four_foes() -> void:
	# four skirmishing foes against a bot-driven player for a few seconds (the real brains), a still of the melee
	await _make("melee:spitter")
	lab.sim.config.n_foes = 4
	lab.sim.config.foe_kit = "spitter"
	lab.sim.config.foe_brain = "skirmisher"
	lab.sim.reset_fight()
	lab.sim.auto_reset = false
	lab.chase.cut()
	var brain = lab.registry.get_item("foes", "brawler")
	for i in 150:
		lab.sim.player_ctrl = brain.ctrl(lab.sim, lab.sim.player, 1.0 / 60.0)
		lab.sim.step(1.0 / 60.0)
		lab.sim.clear_events()
		lab._process(1.0 / 60.0)
		await process_frame
	await _grab(out + "/still_four_foes.jpg")

func _move_sheet() -> void:
	await _make("melee:biter")
	var moves: Array = ["bite", "claw_swipe", "tail_strike", "stomp", "roar", "flame", "charge", "pounce", "peck", "spit", "quill_volley", "spine_volley", "guard", "curl_up", "dodge"]
	var cols := 3
	var tw := 640
	var th := 360
	var shots: Array = []
	for m in moves:
		for phase in [Blob.PH_WINDUP, Blob.PH_ACTIVE]:
			lab.sim.config.foe_brain = "dummy"
			lab.sim.reset_fight()
			var foe_at := Vector2(0, 3.0) if m not in ["tail_strike"] else Vector2(0, -3.0)
			_place(Vector2(0, -2.0), Vector2(0, 2.5) if m != "tail_strike" else Vector2(0, -4.5))
			if m == "tail_strike":
				lab.sim.player.yaw = 0.0
			lab.chase.cut()
			await _frames(30)
			lab.sim.start_move(lab.sim.player, m, {"dir": Vector2(1, 0)} if m == "dodge" else {})
			await _until(lab.sim.player, phase, 0.85)
			if phase == Blob.PH_ACTIVE:
				await _frames(2)
			lab.last_mark = "%s  %s" % [m, "wind-up" if phase == Blob.PH_WINDUP else "active"]
			var img: Image = await _grab("", tw, th)
			shots.append(img)
	# two sheets: 15 moves x (wind-up, active) = 30 cells, 6 per row pair
	var per_sheet := 10
	for si in 3:
		var sheet := Image.create(tw * 2, th * 5, false, Image.FORMAT_RGB8)
		for k in per_sheet:
			var idx := si * per_sheet + k
			if idx >= shots.size():
				break
			sheet.blit_rect(shots[idx], Rect2i(0, 0, tw, th), Vector2i((k % 2) * tw, (k / 2) * th))
		sheet.save_jpg("%s/moves_sheet_%d.jpg" % [out, si + 1], 0.85)
		print("wrote ", "%s/moves_sheet_%d.jpg" % [out, si + 1])

func _frame_time() -> void:
	var res := {}
	for n in [1, 4]:
		await _make("melee:biter")
		lab.sim.config.n_foes = n
		lab.sim.config.foe_kit = "spitter"
		lab.sim.config.foe_brain = "brawler"
		lab.sim.reset_fight()
		lab.sim.auto_reset = true
		lab.set_physics_process(true)
		lab.frame_ms.clear()
		await process_frame
		var t0 := Time.get_ticks_usec()
		var frames := 240
		for i in frames:
			lab.edges["fire"] = 0
			await process_frame
		var wall := float(Time.get_ticks_usec() - t0) / 1000.0 / float(frames)
		var mean := 0.0
		var mx := 0.0
		for v in lab.frame_ms:
			mean += v
			mx = maxf(mx, v)
		mean /= maxf(1.0, float(lab.frame_ms.size()))
		res[str(n)] = {"wall_ms_per_frame": snappedf(wall, 0.01), "lab_process_ms_mean": snappedf(mean, 0.01), "lab_process_ms_max": snappedf(mx, 0.01)}
		print("FRAME TIME foes=%d  wall %.2f ms/frame  lab _process mean %.2f max %.2f ms" % [n, wall, mean, mx])
	var f := FileAccess.open(out + "/frame_time.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(res, "\t"))
