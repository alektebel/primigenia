extends SceneTree
## Three stills of the move-dash brief (software GL): the move (left click on the ground, the walk and its mark), the dash preview (right button held: bright line, two pips),
## and the friends with their target lines (pack).
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 --path godot \
##     --script res://lab/blobs/tests/move_dash_evidence.gd -- <out dir>
const Bots := preload("res://lab/blobs/tests/exp_bots.gd")
const DT := 1.0 / 60.0
var lab = null
var out := "../docs/evidence/lab/blobs/move-dash"

func _initialize() -> void:
	_run.call_deferred()

func _grab(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_jpg(out.path_join(name), 0.88)
	print("wrote ", name)

func _start(id: String) -> void:
	if lab != null:
		lab.free()
	lab = load("res://lab/blobs/blob_lab.tscn").instantiate()
	lab.args = "x:" + id
	root.add_child(lab)
	lab.set_physics_process(false)
	lab.sim.auto_reset = false
	lab.marks.dir = "user://blob_lab_evidence"
	lab.sim.seed_it(1003)
	await process_frame

func _frames(n: int, ctrl: Dictionary) -> void:
	for i in n:
		lab.sim.player_ctrl = ctrl.duplicate()
		lab.sim.step(DT)
		lab.fx.on_events(lab.sim.events)
		lab.sim.clear_events()
		lab._process(DT)
		await process_frame

func _run() -> void:
	var a: Array = OS.get_cmdline_user_args()
	if a.size() > 0:
		out = str(a[0])
	DirAccess.make_dir_recursive_absolute(out)
	await _start("pointer")
	var sim = lab.sim
	for f in sim.blobs.filter(func(b): return b.team == "foe"):
		f.brain = null
		f.hp = 400.0
		f.hp_max = 400.0
	var foes: Array = sim.blobs.filter(func(b): return b.team == "foe")
	foes[0].pos = Vector2(5, 3)
	foes[1].pos = Vector2(-5, 4)
	sim.player.pos = Vector2(0, -6)
	lab.chase.set_zoom(0.4, true)
	lab.chase.cut()
	await _frames(3, {})
	var dest := Vector2(-3, -1)
	await _frames(1, {"click": {"pos": dest, "pick": -2}, "cursor": dest})
	await _frames(25, {"cursor": dest})
	await _grab("still_move.jpg")
	sim.player.pos = Vector2(0, -3)
	sim.player.vel = Vector2.ZERO
	await _frames(40, {})
	var cur := Vector2(4, 4)
	await _frames(1, {"rmb_down": {"pos": cur}, "cursor": cur})
	await _frames(14, {"cursor": cur})
	await _grab("still_dash_preview.jpg")
	await _frames(1, {"rmb_up": {"pos": cur}, "cursor": cur})
	await _frames(40, {"cursor": cur})
	await _start("pack")
	sim = lab.sim
	lab.chase.set_zoom(0.3, true)
	lab.chase.cut()
	var mem := {}
	sim.tuning.set_value("pointer.aim_cursor", 0)
	for i in 300:
		sim.player_ctrl = Bots.ctrl(sim, "careful", mem)
		sim.step(DT)
		lab.fx.on_events(sim.events)
		sim.clear_events()
		if i % 3 == 0:
			lab._process(DT)
			await process_frame
	await _frames(2, {})
	await _grab("still_friends.jpg")
	quit()
