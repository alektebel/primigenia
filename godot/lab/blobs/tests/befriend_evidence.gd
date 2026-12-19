extends SceneTree
## Befriend evidence (software GL): copy (showing, your turn), gift (each step), strength pips, the loss card, the loop.
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 --path godot \
##     --script res://lab/blobs/tests/befriend_evidence.gd -- <out dir> [part ...]     (parts: copy gift strength loss loop)
const DT := 1.0 / 60.0
var out := ""
var lab = null

func _initialize() -> void:
	_run.call_deferred()

func _make(args: String, bond := "", scenario := ""):
	if lab != null:
		lab.queue_free()
		await process_frame
	lab = load("res://lab/blobs/blob_lab.tscn").instantiate()
	lab.args = args
	root.add_child(lab)
	lab.set_physics_process(false)
	lab.marks.dir = "user://blob_lab_evidence"
	if bond != "" and scenario == "":
		lab.sim.config.n_foes = 1
		lab.sim.config.foe_list = []
	if bond != "":
		lab.sim.bonding.set_style(bond)
		lab._sync_wild()
	lab.sim.auto_reset = false
	await process_frame
	return lab

func _frames(n: int, fn: Callable = Callable()) -> void:
	for i in n:
		if fn.is_valid():
			fn.call()
		lab.sim.step(DT)
		lab.sim.clear_events()
		if i % 2 == 0 or i == n - 1:
			lab._process(DT)
			await process_frame

func _grab(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_jpg(path, 0.88)
	print("wrote ", path)

func _place(player_pos: Vector2, wild_pos: Vector2) -> void:
	var s = lab.sim
	s.player.pos = player_pos
	s.player.yaw = atan2(wild_pos.x - player_pos.x, wild_pos.y - player_pos.y)
	var w = s.blobs[1]
	w.pos = wild_pos
	w.yaw = atan2(player_pos.x - wild_pos.x, player_pos.y - wild_pos.y)
	w.brain_mem["home"] = wild_pos
	w.brain_mem["goal"] = wild_pos
	w.brain_mem["wait"] = 5.0
	lab.chase.cut()
	lab.chase.yaw = PI
	lab.chase.view_yaw = PI

func _run() -> void:
	out = "docs/evidence/lab/blobs/befriend"
	var only: Array = []
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = str(args[0])
	for i in range(1, args.size()):
		only.append(str(args[i]))
	DirAccess.make_dir_recursive_absolute(out)
	for part in ["copy", "gift", "strength", "loss", "loop", "teach"]:
		if (only.is_empty() or part in only) and has_method("_" + part):
			await call("_" + part)
	quit()

func _copy() -> void:
	await _make("x:pointer", "copy")
	var bc = lab.sim.bonding
	_place(Vector2(0, 0), Vector2(0, 4.5))
	await _frames(20)
	bc.start()
	var att: Dictionary = bc.att
	att["seq"] = ["left", "dash", "bow"]
	att["stage"] = 2
	bc.add_trust(att, 33.0)
	var guard := 0
	while not (str(att.ph) == "show" and int(att.i) == 1 and str(att.sub) == "do" and float(att.ph_t) > 0.25) and guard < 900:
		await _frames(1)
		guard += 1
	await _grab(out + "/still_copy_showing.jpg")
	guard = 0
	while str(att.ph) != "copy" and guard < 900:
		await _frames(1)
		guard += 1
	var p = lab.sim.player
	var to_w := Vector2(0, 1)
	bc.ctrl = {}
	lab.sim.player_ctrl = {"click": {"pos": p.pos + Vector2(1, 0) * 2.5, "pick": -2}}      # step left (the player's left is +x facing north)
	await _frames(40)
	await _grab(out + "/still_copy_turn.jpg")

## The teaching stills (owner, 2026-12-12): the copy legend and WATCH, the guided YOUR TURN, the song LISTEN and the song YOUR TURN with key caps.
## Steps the sim one tick with no drawing (the software renderer is slow).
func _quiet() -> void:
	lab.sim.step(DT)
	lab.sim.clear_events()

func _teach() -> void:
	await _make("x:pointer", "copy")
	var bc = lab.sim.bonding
	_place(Vector2(0, 0), Vector2(0, 4.5))
	await _frames(20)
	bc.start()
	var att: Dictionary = bc.att
	att["seq"] = ["left", "dash", "bow", "spin"]
	var guard := 0
	while not (str(att.ph) == "show" and int(att.i) == 1 and str(att.sub) == "do" and float(att.ph_t) > 0.25) and guard < 3000:
		_quiet()
		guard += 1
	await _frames(3)
	await _grab(out + "/still_teach_copy_watch.jpg")
	guard = 0
	while str(att.ph) != "copy" and guard < 3000:
		_quiet()
		guard += 1
	bc.ctrl = {}
	lab.sim.player_ctrl = {"rclick": {"pos": lab.sim.player.pos + Vector2(3, 0)}}                 # a wrong input: it says what was read, the cue stays, no miss
	await _frames(30)
	await _grab(out + "/still_teach_copy_turn_guided.jpg")
	await _make("x:pointer", "song")
	bc = lab.sim.bonding
	_place(Vector2(0, 0), Vector2(0, 4.5))
	await _frames(20)
	await _grab(out + "/still_teach_song_hint.jpg")
	bc.start()
	att = bc.att
	guard = 0
	while float(att.t) < 1.6 and guard < 3000:
		_quiet()
		guard += 1
	await _frames(3)
	await _grab(out + "/still_teach_song_listen.jpg")
	guard = 0
	while float(att.t) < float(att.round.t_ans) + 0.35 and guard < 3000:
		_quiet()
		guard += 1
	bc.on_key("1", bc.now(0.5))
	await _frames(2)
	await _grab(out + "/still_teach_song_turn.jpg")

func _gift() -> void:
	await _make("x:pointer", "gift")
	var bc = lab.sim.bonding
	var sim = lab.sim
	_place(Vector2(0, -7), Vector2(0, 5))
	await _frames(20)
	await _grab(out + "/still_gift_1_fetch.jpg")
	# step 2: a fruit in hand, walking up; the rings, the walk band, the meter and a word over the creature
	bc.fruits[0].state = "carried"
	bc.carried = 0
	_place(Vector2(0, -1.5), Vector2(0, 5))
	bc.start(sim.blobs[1])
	bc.add_trust(bc.att, 20.0)
	bc.att.fear = 0.55
	bc.pop(sim.blobs[1], "too fast")
	await _frames(6, func(): sim.player_ctrl = {"cursor": sim.player.pos + Vector2(1.2, 1.0)})
	await _grab(out + "/still_gift_2_approach.jpg")
	# step 3: close and calm: the green ring says where the fruit can go; then it is down and the orange ring shows where to back off to
	bc.add_trust(bc.att, 30.0)
	bc.att.fear = 0.0
	_place(Vector2(0, 0.5), Vector2(0, 5.5))
	await _frames(40)
	await _grab(out + "/still_gift_3_offer.jpg")
	sim.player_ctrl = {"click": {"pos": Vector2(0, 3.0), "pick": -2}}
	await _frames(30)
	await _grab(out + "/still_gift_3_back_off.jpg")

func _close_in() -> void:
	var sim = lab.sim
	var foes: Array = sim.blobs.filter(func(b): return b.team == "foe")
	for i in foes.size():
		foes[i].pos = Vector2(-6.0 + 4.0 * float(i), 3.0 + float(i % 2) * 1.5)
		foes[i].brain_mem["next_at"] = sim.time + 99.0
	lab.sim.player.pos = Vector2(0, -6)
	lab.chase.cut()

func _strength() -> void:
	await _make("x:pack")
	var sim = lab.sim
	sim.config.n_friends = 0
	sim.reset_fight()
	_close_in()
	await _frames(4)
	await _grab(out + "/still_strength_alone.jpg")
	sim.config.n_friends = 2
	sim.reset_fight()
	_close_in()
	await _frames(4)
	await _grab(out + "/still_strength_friends.jpg")

func _loss() -> void:
	await _make("x:pack")
	var sim = lab.sim
	sim.config.n_friends = 0
	sim.reset_fight()
	_close_in()
	await _frames(20)
	sim.player.hp = 0.0
	sim.player.alive = false
	await _frames(30)
	lab.card_shown = true
	await _frames(4)
	await _grab(out + "/still_loss_card.jpg")

func _loop() -> void:
	await _make("x:loop")
	var sim = lab.sim
	lab.chase.cut()
	await _frames(20)
	await _grab(out + "/still_loop_start.jpg")
	sim.config.n_friends = 2
	sim.config.n_foes = 4
	sim.config.foe_list = (sim.config.foe_list as Array).filter(func(f): return f.brain != "wild")
	sim.reset_fight()
	lab.chase.cut()
	await _frames(20)
	await _grab(out + "/still_loop_friends.jpg")
