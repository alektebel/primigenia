extends SceneTree
## Frames of one hit with the impact pass on (software GL): the foe's wind-up wedge, the wedge turning bright, a lunge landing (flash, burst, number), the hit-stop, the knockback,
## the number rising, the DODGE / OPENING pop, and the low-health HUD. Foe brains are off; the moves are started by hand, the lab's own _process draws everything.
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 --path godot \
##     --script res://lab/blobs/tests/impact_evidence.gd -- <out dir>
const Shapes := preload("res://lab/blobs/core/shapes.gd")
const DT := 1.0 / 60.0
var lab = null
var out := "../docs/evidence/lab/blobs/impact"

func _initialize() -> void:
	_run.call_deferred()

func _grab(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_jpg(out.path_join(name), 0.88)
	print("wrote ", name)

func _tick(ctrl: Dictionary) -> void:
	lab.sim.player_ctrl = ctrl
	lab.sim.step(DT)
	lab.fx.on_events(lab.sim.events)
	lab.sim.clear_events()

func _frames(n: int, ctrl := {}) -> void:
	for i in n:
		_tick(ctrl)
		lab._process(DT)
		await process_frame

func _snap(id: String, dmg: float) -> Dictionary:
	var m: Dictionary = lab.sim._snapshot(lab.sim.tuning.move("bite"))
	m["id"] = id
	m["damage"] = dmg
	m["status"] = "none"
	m["status_ticks"] = 0
	m["flags"] = []
	return m

func _run() -> void:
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
	lab.chase.set_zoom(0.15, true)
	lab.chase.cut()
	lab.chase.orbit_active = true                                      # a side view: the two blobs are left and right, not one behind the other
	lab.chase.orbit(330.0, 40.0)
	var sim = lab.sim
	sim.tuning.set_value("pointer.aim_cursor", 0)
	var foes: Array = sim.blobs.filter(func(b): return b.team == "foe")
	for f in foes:
		f.brain = null
		f.hp = 400.0
		f.hp_max = 400.0
	foes[1].pos = Vector2(8, 6)
	var f = foes[0]
	f.pos = Vector2(0, -3.0)
	sim.player.pos = Vector2(0, -4.9)
	sim.player.yaw = 0.0
	sim.player.hp = 225.0
	await _frames(3)
	# 1 and 2: the foe winds up on you (600 ms); the wedge grows, the body pulls back, then the wedge turns bright
	f.yaw = Shapes.yaw_of(sim.player.pos - f.pos)
	sim.start_move(f, "bite")
	f.mv.windup_s = 0.6
	await _frames(18)
	await _grab("1_windup_wedge.jpg")
	await _frames(15)
	await _grab("2_wedge_bright.jpg")
	# 3: you lunge out sideways: the wedge misses (DODGE), the foe is open
	var p = sim.player
	_tick({"click": {"pos": p.pos + Vector2(6, 0), "pick": -2}})
	await _frames(36)
	await _grab("3_dodge_opening.jpg")
	# 4: you lunge back through it: contact (flash, burst, number)
	p.pos = Vector2(0, -4.9)
	sim.cancel_move(p)
	sim.player.rs["pt"].cd = 0.0
	f.pos = Vector2(0, -3.0)
	f.hp = 400.0
	sim.cancel_move(f)
	f.stagger = 0.0
	f.yaw = Shapes.yaw_of(p.pos - f.pos)
	sim.start_move(f, "bite")
	f.mv.windup_s = 0.6
	await _frames(20)
	_tick({"click": {"pos": f.pos + Vector2(0, 3), "pick": -2}})
	var n := 0
	var seen := false
	while not seen and n < 60:
		_tick({})
		lab._process(DT)
		await process_frame
		seen = f.hp < 400.0
		n += 1
	await _frames(1)
	await _grab("4_contact_flash_burst.jpg")
	# 5: hit-stop: both bodies frozen, the squash springs still wobble
	await _frames(3)
	await _grab("5_hitstop_squash.jpg")
	# 6: the knockback under way
	await _frames(14)
	await _grab("6_knockback_interrupted.jpg")
	# 7: the number has risen
	await _frames(18)
	await _grab("7_number_rising.jpg")
	# 8: low health: pulsing bar, vignette, hit counter
	sim.player.hp = 40.0
	sim.impact.combo = 3
	await _frames(20)
	await _grab("8_low_health_hud.jpg")
	Engine.time_scale = 1.0
	quit()
