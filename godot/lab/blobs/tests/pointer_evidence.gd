extends SceneTree
## Two stills of the pointer style (software GL): the target ring with a bite, and a ground click (line, landing mark, cursor preview) with the lunge in progress.
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 --path godot \
##     --script res://lab/blobs/tests/pointer_evidence.gd -- <out dir>
const DT := 1.0 / 60.0
var lab = null

func _initialize() -> void:
	_run.call_deferred()

func _grab(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_jpg(path, 0.88)
	print("wrote ", path)

func _tick(ctrl: Dictionary) -> void:
	lab.sim.player_ctrl = ctrl
	lab.sim.step(DT)
	lab.sim.clear_events()

func _frames(n: int, ctrl: Dictionary) -> void:
	for i in n:
		_tick(ctrl)
		lab._process(DT)
		await process_frame

func _run() -> void:
	var out := "docs/evidence/lab/blobs/pointer"
	var a: Array = OS.get_cmdline_user_args()
	if a.size() > 0:
		out = str(a[0])
	DirAccess.make_dir_recursive_absolute(out)
	lab = load("res://lab/blobs/blob_lab.tscn").instantiate()
	lab.args = "x:pointer"
	root.add_child(lab)
	lab.set_physics_process(false)
	lab.sim.auto_reset = false
	lab.marks.dir = "user://blob_lab_evidence"
	await process_frame
	lab.chase.set_zoom(0.4, true)
	lab.chase.cut()
	lab.sim.tuning.set_value("global.hit_pause_ms", 0)
	var sim = lab.sim
	var foes: Array = sim.blobs.filter(func(b): return b.team == "foe")
	foes[1].brain = null                                          # the skirmisher stands still for the stills
	foes[0].brain = null
	foes[0].pos = Vector2(2.5, -2.0)
	foes[1].pos = Vector2(-3.5, 2.0)
	for f in foes:
		f.hp = 400.0
		f.hp_max = 400.0
	sim.player.pos = Vector2(0, -6)
	await _frames(3, {})
	# 1: click the near foe, run up, bite
	var c1 := {"click": {"pos": foes[0].pos, "pick": foes[0].id}, "cursor": Vector2(-4, 4)}
	_tick(c1)
	var n := 0
	while not (sim.player.move == "bite" and sim.player.phase == 2) and n < 600:
		await _frames(1, {"cursor": Vector2(-4, 4)})
		n += 1
	await _frames(1, {"cursor": Vector2(-4, 4)})
	await _grab(out.path_join("still_target_bite.jpg"))
	# 2: click the ground past the second foe: the lunge line, the landing mark, the cooldown ring
	await _frames(40, {"cursor": Vector2(-4, 4)})
	sim.player.pos = Vector2(1.5, -5.5)
	sim.player.target = -1
	sim.cancel_move(sim.player)
	var tgt: Vector2 = foes[1].pos + Vector2(-1.0, 1.5)
	await _frames(2, {"cursor": tgt})
	_tick({"click": {"pos": tgt, "pick": -2}, "cursor": tgt})
	await _frames(4, {"cursor": tgt})
	await _grab(out.path_join("still_ground_lunge.jpg"))
	quit()
