extends SceneTree
## Evidence frames for the creator feel batch (docs/briefs/creator-feel.md), our own editor only, software GL:
##   xvfb-run -a env LIBGL_ALWAYS_SOFTWARE=1 godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 30 --resolution 1280x720 \
##     --path godot --script res://studio/tests/creator_feel_evidence.gd -- <out_dir>
## Writes <out_dir>/NN_item_what.jpg and numbers.json. "before" frames are the same editor with the effect off (or the old build's frames in
## docs/evidence/creator-compare/ where the old code is the reference).

var out := "/tmp"
var ui
var m
var view
var nums := {}

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	_run()

func _frames(k: int) -> void:
	for i in k:
		await process_frame

func _shot(name: String) -> void:
	await _frames(2)
	root.get_texture().get_image().save_jpg(out.path_join(name + ".jpg"), .88)
	print("shot ", name)

func _mm(pos: Vector2) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.global_position = pos
	return e

func _mb(pos: Vector2, pressed: bool, idx := MOUSE_BUTTON_LEFT) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.position = pos
	e.global_position = pos
	e.button_index = idx
	e.pressed = pressed
	return e

func _fresh(seed_name: String) -> void:
	m.new_from_seed(seed_name)
	ui.frame_creature()
	m.select(-1)
	ui._cancel_drag()
	view.set_held_target(null)
	await _frames(40)

func _run() -> void:
	ui = load("res://studio/ui/studio.gd").new()
	root.add_child(ui)
	await _frames(10)
	m = ui.model
	view = ui.view
	await _fresh("Merodeador")
	# 1: reaction to the held part
	await _shot("01a_neutral")
	var sk: Skeleton3D = view.creature.skeleton
	var hf := sk.get_bone_global_rest(view.creature.head_bone)
	var target: Vector3 = hf.origin + hf.basis.x * 2.4 + hf.basis.z * .6 + hf.basis.y * .6
	var sp: Vector2 = ui.camera.unproject_position(target)
	ui._drag = {"kind": "new", "type": "placa", "moved": true, "idx": -1, "tx": false, "over": false}
	ui._mouse = sp
	await _frames(14)
	nums["1_head_yaw_deg"] = snappedf(rad_to_deg(view.head_yaw_actual()), .1)
	nums["1_lean_deg"] = snappedf(rad_to_deg(view.lean_angle()), .1)
	await _shot("01b_held_lean_head")
	ui._drag = {}
	await _frames(30)
	# 2: weight shift, two extremes
	var amp := 0.0
	for i in 400:
		await process_frame
		amp = maxf(amp, absf(view.pelvis_offset()))
		if view.pelvis_offset() > .85 * view.SWAY_FRAC * view._height() and i > 20:
			break
	nums["2_pelvis_cm_right"] = snappedf(view.pelvis_offset() * 100.0, .1)
	await _shot("02a_idle_weight_right")
	for i in 400:
		await process_frame
		if view.pelvis_offset() < -.85 * view.SWAY_FRAC * view._height():
			break
	nums["2_pelvis_cm_left"] = snappedf(view.pelvis_offset() * 100.0, .1)
	await _shot("02b_idle_weight_left")
	# 3: camera focus
	await _shot("03a_full_view")
	ui._drag = {"kind": "end", "head": true, "tx": false, "off": Vector2.ZERO}
	await _frames(12)
	nums["3_focus"] = snappedf(ui.focus_amount(), .01)
	await _shot("03b_focus_on_head_end")
	ui._drag = {}
	await _frames(12)
	# 4: attach moment
	var idx: int = ui.drop_part_at_t("placa", .55, .3)
	var pt: Vector3 = view.part_anchor_at(.55, .3)
	await _frames(3)
	ui._dropped(idx, pt)
	await process_frame
	await _shot("04a_attach_frame1")
	await _frames(14)
	nums["4_puff_alpha_at_0_6s"] = snappedf(ui.puff_alpha(), .01)
	await _shot("04b_attach_0_6s")
	# 5: gizmo
	await _fresh("Merodeador")
	m.select(1)
	await _frames(20)
	await _shot("05_gizmo_ring_and_grip")
	# 8: whole body drag, planted feet marked
	await _fresh("Merodeador")
	var marks := Node3D.new()
	ui.viewport.add_child(marks)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1, 0.1, 0.9)
	mat.no_depth_test = true
	for p in view.foot_spots():
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = .09
		sm.height = .18
		mi.mesh = sm
		mi.material_override = mat
		mi.position = p
		marks.add_child(mi)
	var press := Vector2.ZERO
	for ti in range(20, 90, 3):
		for ang in [.0, .5, -.5, 1.0]:
			var q: Vector2 = ui.camera.unproject_position(view.part_anchor_at(ti / 100.0, ang))
			var r: Array = ui._stage_ray(q)
			if press == Vector2.ZERO and not ui._hit_body(q).is_empty() and view.hit_node(r[0], r[1]) < 0 and view.hit_part(r[0], r[1]) < 0:
				press = q
	await _shot("08a_before_body_drag_feet_marked")
	ui._stage_input(_mm(press))
	ui._stage_input(_mb(press, true))
	for i in range(1, 13):
		ui._stage_input(_mm(press + Vector2(-8.0 * i, 0)))
		await process_frame
	nums["8_trunk_shift_m"] = snappedf(float(m.doc["nodes"][4]["z"]) - 0.4, .01)
	await _frames(4)
	await _shot("08b_after_body_drag_feet_planted")
	ui._stage_input(_mb(press, false))
	marks.queue_free()
	# 9: wheel over the knee only
	await _fresh("Merodeador")
	m.select(3)
	await _frames(20)
	await _shot("09a_before_knee_wheel")
	var knee := Vector2.ZERO
	for j in ui._joint_handles():
		if j["side"] == 1 and j["joint"] == "k":
			knee = j["screen"]
	ui._stage_input(_mm(knee))
	for i in 8:
		ui._stage_input(_mb(knee, true, MOUSE_BUTTON_WHEEL_UP))
		await process_frame
	ui._close_wheel_tx()
	nums["9_ks"] = snappedf(float(m.doc["parts"][3].get("ks", 1.0)), .01)
	await _frames(20)
	await _shot("09b_after_knee_wheel_only_knee")
	# 6: bare start (a second editor)
	ui.queue_free()
	await _frames(3)
	ui = load("res://studio/ui/studio.gd").new()
	ui.bare_start = true
	root.add_child(ui)
	await _frames(40)
	m = ui.model
	view = ui.view
	await _shot("06a_bare_start_rail_hidden")
	var mid: Vector2 = ui.camera.unproject_position(view.spine_node_positions()[4])
	ui._stage_input(_mm(mid))
	await _frames(15)
	await _shot("06b_after_first_hover_rail_in")
	# 7: payoff (nest editor so leaving only emits a signal)
	ui.queue_free()
	await _frames(3)
	var w := CporeWorld.new()
	var setup := CporeWorld.default_setup(42)
	setup.terrain = 1
	setup.wild = []
	setup.obstacles = []
	w.reset(setup)
	var mm = preload("../model.gd").new(preload("../parts_db.gd").new())
	mm.new_from_seed("Merodeador")
	ui = load("res://studio/ui/studio.gd").new()
	ui.nest_world = w
	ui.nest_genome = mm.doc
	ui.payoff_on = true
	root.add_child(ui)
	await _frames(40)
	view = ui.view
	await _shot("07a_before_done")
	ui.request_done()
	await _frames(10)
	await _shot("07b_payoff_0_3s")
	await _frames(20)
	await _shot("07c_payoff_1_0s")
	await _frames(24)
	await _shot("07d_payoff_1_8s")
	await _frames(30)
	nums["7_exited"] = not ui.payoff_running()
	var f := FileAccess.open(out.path_join("numbers.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(nums, "  "))
	f.close()
	print("numbers ", nums)
	quit()
