extends SceneTree
## Blob lab stage 2 evidence (software GL): one still per movement mode with an attack shape on screen, and a mixed-modes still.
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 --path godot \
##     --script res://lab/blobs/tests/blob_lab_modes_evidence.gd -- <out dir>
const Blob := preload("res://lab/blobs/core/blob.gd")
const Arena := preload("res://lab/blobs/core/arena_def.gd")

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

func _grab(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_jpg(path, 0.88)
	print("wrote ", path)

func _until(b, phase: int, frac := 0.85, max_steps := 400) -> void:
	for i in max_steps:
		await _frames(1)
		if b.move != "" and b.phase == phase and (phase != Blob.PH_WINDUP or b.t >= frac * b.mv.windup_s):
			return

## Camera: behind the player looking toward `look_yaw` (the chase camera's yaw), zoomed out a few notches so the ground shapes and the height are both in view.
func _cam(look_yaw: float, zoom_out := 3.0) -> void:
	lab.chase.cut()
	lab.chase.yaw = look_yaw
	lab.chase.view_yaw = look_yaw
	lab.chase.set_zoom(minf(lab.START_ZOOM + zoom_out * 0.06, 0.55), true)
	for i in 3:
		lab._process(1.0 / 60.0)

func _foe_dummy(mode := "") -> void:
	for b in lab.sim.blobs:
		if b.team == "foe":
			b.brain = null
			b.hp = 1e5
			b.hp_max = 1e5

func _run() -> void:
	out = "docs/evidence/lab/blobs/modes"
	for a in OS.get_cmdline_user_args():
		out = a
	DirAccess.make_dir_recursive_absolute(out)
	await _fly()
	await _canopy()
	await _dig()
	await _swim()
	await _climb()
	await _mixed()
	quit()

func _fly() -> void:
	await _make("melee::fly:ground")
	var s = lab.sim
	s.config.foe_kit = "biter"
	s.apply_foe_config()
	s.reset_fight()
	_foe_dummy()
	var p = s.player
	var f = s.blobs[1]
	f.pos = Vector2(0, 3.0)
	f.yaw = PI
	p.pos = Vector2(0, -3.5)
	p.yaw = 0.0
	p.ms["fly"] = true
	p.ms["speed"] = 9.0
	p.z = 5.5
	p.vel = p.fwd() * 9.0
	s.tuning.set_value("fly.dive_aim_deg", 0)
	_cam(PI, 4.0)
	await _frames(20, {"move": Vector2(0, 1)})
	s.start_move(p, "dive")
	await _until(p, Blob.PH_WINDUP, 0.95)
	lab.last_mark = "fly: dive winding up (the yellow lane on the ground is where it lands)"
	await _grab(out + "/still_fly.jpg")

func _canopy() -> void:
	await _make("melee::canopy:ground")
	var s = lab.sim
	_foe_dummy()
	var p = s.player
	var f = s.blobs[1]
	s.mode._place(p, 0, 0.5)
	p.yaw = PI * 0.5
	f.pos = Vector2(-8.6, -14.0)
	f.yaw = 0.0
	p.pos = Vector2(-8.6, -14.0)
	_cam(PI * 0.5 + 0.6, 4.0)
	# a second blob of yours on the narrow branch shows the balance bar: put yourself there
	s.mode._place(p, 2, 0.55)
	p.pos = Vector2(-14.0, -9.5)
	f.pos = Vector2(-14.0, -9.5) + Vector2(0.8, 0.0)
	f.z = 0.0
	p.ms["bal"] = 0.45
	p.yaw = PI
	_cam(PI * 0.5 + 0.7, 4.0)
	await _frames(5)
	p.ms["bal"] = 0.45
	s.start_move(p, "drop_attack")
	await _until(p, Blob.PH_WINDUP, 0.9)
	p.ms["bal"] = 0.45
	lab.last_mark = "canopy: drop_attack winding up on the 0.6 m branch (balance marker near the right limit)"
	await _grab(out + "/still_canopy.jpg")

func _dig() -> void:
	await _make("melee::dig:ground")
	var s = lab.sim
	_foe_dummy()
	var p = s.player
	var f = s.blobs[1]
	f.mode = s.registry.get_item("modes", "ground")
	p.pos = Vector2(14, -14)
	s.step(1.0 / 60.0)
	await _frames(2, {"act": true})
	await _frames(50)
	f.pos = p.pos + Vector2(1.2, 2.5)
	f.yaw = PI
	f.vel = Vector2.ZERO
	p.pos += Vector2(1.0, 0.0) * 0.0
	s.start_move(p, "ambush")
	_cam(PI, 3.5)
	await _until(p, Blob.PH_WINDUP, 0.8)
	lab.last_mark = "dig: you are underground (dashed outline), the ambush winds up as a mound and a circle under the foe"
	await _grab(out + "/still_dig.jpg")

func _swim() -> void:
	await _make("melee::swim:ground")
	var s = lab.sim
	_foe_dummy()
	var p = s.player
	var f = s.blobs[1]
	f.mode = s.registry.get_item("modes", "ground")
	p.pos = Vector2(-10, 6) + Vector2(3.0, 0.0)
	p.yaw = PI * 0.5
	f.pos = Vector2(-10, 6) + Vector2(7.5, 0.5)
	f.yaw = -PI * 0.5
	f.vel = Vector2.ZERO
	_cam(PI * 0.5 + 0.5, 3.5)
	await _frames(20)
	s.start_move(p, "lunge_from_water")
	await _until(p, Blob.PH_WINDUP, 0.9)
	lab.last_mark = "swim: lunge_from_water winding up at the pond's edge (the lane ends on the shore)"
	await _grab(out + "/still_swim.jpg")

func _climb() -> void:
	await _make("melee::climb:ground")
	var s = lab.sim
	_foe_dummy()
	var p = s.player
	var f = s.blobs[1]
	f.mode = s.registry.get_item("modes", "ground")
	p.pos = Vector2(-14, 17.5)
	p.z = 4.0
	p.ms["wall"] = true
	f.pos = Vector2(-14, 12.0)
	f.yaw = 0.0
	f.vel = Vector2.ZERO
	_cam(0.0, 4.0)
	await _frames(10)
	s.start_move(p, "leap_off")
	await _until(p, Blob.PH_WINDUP, 0.9)
	lab.last_mark = "climb: leap_off winding up from 4 m up the wall (the lane is where the leap reaches the ground)"
	await _grab(out + "/still_climb.jpg")

func _mixed() -> void:
	await _make("melee:biter")
	var s = lab.sim
	s.config.n_foes = 1
	s.reset_fight()
	s.add_foe_in("fly")
	s.add_foe_in("canopy")
	s.add_foe_in("dig")
	s.auto_reset = false
	var brain = s.registry.get_item("foes", "brawler")
	_cam(PI, 4.5)
	for i in 240:
		s.player_ctrl = brain.ctrl(s, s.player, 1.0 / 60.0)
		s.step(1.0 / 60.0)
		s.clear_events()
		lab._process(1.0 / 60.0)
		await process_frame
	lab.last_mark = "four foes of mixed modes: ground, fly, canopy, dig"
	await _grab(out + "/still_mixed_foes.jpg")
