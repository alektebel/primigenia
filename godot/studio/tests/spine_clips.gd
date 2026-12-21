extends SceneTree
## SPINE-V evidence clips and timing. Scripted input only: events go to the same `_stage_input` a real mouse reaches; no real mouse is used.
## Frames are written as JPG into <out>/<clip>/NNNN.jpg (the caller encodes and deletes them). A square marks the scripted pointer.
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --resolution 1280x720 --path godot \
##     --script res://studio/tests/spine_clips.gd -- <out> <clip: orbit|middle|head|scroll|eye|perf> [tag]
## Works on main as well (orbit and perf only use APIs that exist on both).
var ui
var m
var out := "/tmp"
var clip := "orbit"
var tag := "now"
var frame_i := 0
var pointer := Vector2(-1, -1)
var dir_path := ""
var live_mouse := false

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	clip = args[1]
	if args.size() > 2:
		tag = args[2]
	dir_path = out.path_join(clip + "-" + tag)
	DirAccess.make_dir_recursive_absolute(dir_path)
	ui = load("res://studio/ui/studio.gd").new()
	root.add_child(ui)
	await frames(8)
	m = ui.model
	m.new_from_seed("Starter E")
	m.select(-1)
	ui.frame_creature()
	await frames(20)
	call(clip)
	await _done
	quit()

signal _done

func frames(n: int, shoot := false) -> void:
	for i in n:
		ui._idle = 0.0
		await process_frame
		if shoot:
			await shot()

func shot() -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if pointer.x >= 0:
		var r := Rect2i(Vector2i(pointer) - Vector2i(8, 8), Vector2i(16, 16))
		img.fill_rect(r, Color("1d2a35"))
		img.fill_rect(r.grow(-3), Color("ffc24a"))
	img.save_jpg("%s/%04d.jpg" % [dir_path, frame_i], .9)
	frame_i += 1

func ev_motion(pos: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.global_position = pos
	ui._stage_input(e)
	pointer = pos

func ev_button(pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = pos
	e.global_position = pos
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	ui._stage_input(e)
	pointer = pos

func screen(p: Vector3) -> Vector2:
	return ui.camera.unproject_position(ui.view.to_global(p))

## Side view; `at` is the fraction of the column the camera looks at, `zoom` < 1 comes closer.
func side_view(at := .5, zoom := .62, lift := 0.0) -> void:
	ui._yaw = PI / 2
	ui._pitch = .09
	ui.frame_creature()
	var c = ui.view.column
	var focus: Vector3 = ui.view.to_global(c.points[clampi(roundi(at * (c.points.size() - 1)), 0, c.points.size() - 1)])
	focus.y += lift
	ui._target = focus
	ui._target_goal = focus
	ui._dist *= 1.12 * zoom
	ui._dist_goal = ui._dist
	ui._place_camera()

func glide(a: Vector2, b: Vector2, n: int, drag: bool) -> void:
	for i in range(1, n + 1):
		var t := float(i) / n
		t = t * t * (3 - 2 * t)
		ev_motion(a.lerp(b, t))
		await frames(1, true)

## A vertebra with no part over it (so a press takes the spine), counted from the middle of the column.
func free_vertebra(from: int) -> int:
	var c = ui.view.column
	for i in range(from, c.points.size()):
		var p: Vector2 = screen(c.points[i])
		if ui._pick(p).kind == "node" and ui._pick(p).node == i:
			return i
	return -1

func orbit() -> void:
	ui._spine_hover = true
	ui.view.set_spine_visible(true)
	ui._pitch = .2
	for i in 72:
		ui._yaw = TAU * i / 72.0
		ui.frame_creature()
		ui._dist *= 1.1
		ui._dist_goal = ui._dist
		ui._place_camera()
		await frames(1, true)
	_done.emit()

func middle() -> void:
	side_view()
	await frames(6)
	ui._spine_hover = true
	var i := free_vertebra(ui.view.column.points.size() / 2)
	var a := screen(ui.view.column.points[i])
	pointer = a + Vector2(60, 50)
	await frames(8, true)
	await glide(pointer, a, 8, false)
	ev_button(a, true)
	await frames(2, true)
	var b := a + Vector2(10, -85)
	await glide(a, b, 26, true)
	await frames(6, true)
	await glide(b, a + Vector2(-20, 30), 26, true)
	await frames(6, true)
	ev_button(pointer, false)
	await frames(6, true)
	_done.emit()

func head() -> void:
	side_view(.7, 1.0, .5)
	await frames(6)
	ui._spine_hover = true
	ui.view.set_spine_visible(true)
	await frames(4)
	var c = ui.view.column
	var idx := -1
	for i in range(c.points.size() - 1, c.points.size() - 6, -1):
		var q := screen(c.points[i])
		if q.y > 30 and ui._pick(q).kind == "node" and ui._pick(q).node == i:
			idx = i
			break
	print("head end press on vertebra ", idx, " of ", c.points.size())
	var a := screen(c.points[idx])
	pointer = a + Vector2(70, 90)
	await frames(8, true)
	await glide(pointer, a, 8, false)
	ev_button(a, true)
	print("drag kind ", ui._drag.get("kind"))
	await frames(2, true)
	var b := a + Vector2(-30, 110)
	await glide(a, b, 32, true)
	await frames(6, true)
	await glide(b, a + Vector2(70, 30), 32, true)
	await frames(6, true)
	ev_button(pointer, false)
	await frames(6, true)
	_done.emit()

func scroll() -> void:
	side_view()
	await frames(6)
	ui._spine_hover = true
	var i := free_vertebra(ui.view.column.points.size() / 2)
	var a := screen(ui.view.column.points[i])
	pointer = a + Vector2(60, 50)
	await frames(8, true)
	await glide(pointer, a, 8, false)
	ev_motion(a)
	await frames(6, true)
	ui._wheel_timer.wait_time = 60.0   # software GL frames are slow: keep one wheel edit open across the ticks, as a real fast scroll does
	for k in 6:
		print("wheel up pick ", ui._pick(a).kind, " r ", snappedf(m.doc.nodes[ui.view.control_for(i)].r, .001), " vertebrae ", ui.view.column.points.size() if ui.view.get("column") != null else -1)
		ui._stage_wheel(1, a)
		await frames(4, true)
	ui._close_wheel_tx()
	await frames(10, true)
	a = screen(ui.view.column.points[i])    # the view re-frames when the body gets thicker: aim again
	await glide(pointer, a, 6, false)
	for k in 10:
		print("wheel down pick ", ui._pick(a).kind, " r ", snappedf(m.doc.nodes[ui.view.control_for(i)].r, .001), " vertebrae ", ui.view.column.points.size())
		ui._stage_wheel(-1, a)
		await frames(4, true)
	ui._close_wheel_tx()
	await frames(8, true)
	_done.emit()

func eye() -> void:
	side_view(.72, .62)
	var cr = ui.view.creature
	var best := Vector2(.6, 0.0)
	var best_d := INF
	var N: Array = m.doc.nodes
	for ti in range(4, 9):
		for ai in range(-6, 7):
			var tt := float(ti) / 10.0
			var aa := float(ai) * .2
			var sp: Vector2 = ui.camera.unproject_position(cr.transform * cr.anchor(tt, aa)["p"])
			for p in ui.view.column.points:
				var d := screen(p).distance_to(sp)
				if d < best_d:
					best_d = d
					best = Vector2(tt, aa)
	var idx: int = m.add_part("ojo", best.x, best.y)
	m.select(-1)
	ui._spine_hover = true
	await frames(12)
	var v = ui.view
	var nodes := []
	for e in v.creature.parts:
		if e.index == idx:
			nodes.append(e.node)
	var box: Rect2 = v._screen_box(ui.camera, nodes)
	# a pointer spot where the eye wins although a vertebra is within reach
	var eye_at := Vector2(-1, -1)
	var yy := box.position.y
	while yy <= box.end.y and eye_at.x < 0:
		var xx := box.position.x
		while xx <= box.end.x and eye_at.x < 0:
			var q := Vector2(xx, yy)
			var pk: Dictionary = ui._pick(q)
			if pk.kind == "part" and pk.part == idx and v.pick_node(ui.camera, q) >= 0:
				eye_at = q
			xx += 2.0
		yy += 2.0
	if eye_at.x < 0:
		eye_at = box.get_center()
	# the nearest vertebra the eye does not cover
	var vert_at := Vector2(-1, -1)
	for i in v.column.points.size():
		var q := screen(v.column.points[i])
		if q.distance_to(eye_at) > 40 and ui._pick(q).kind == "node":
			if vert_at.x < 0 or q.distance_to(eye_at) < vert_at.distance_to(eye_at):
				vert_at = q
	print("eye picks part: ", ui._pick(eye_at).kind, " vertebra beside picks: ", ui._pick(vert_at).kind)
	pointer = eye_at + Vector2(-90, -70)
	ev_motion(pointer)
	await frames(8, true)
	await glide(pointer, eye_at, 14, false)
	await frames(14, true)
	await glide(pointer, vert_at, 16, false)
	await frames(14, true)
	await glide(pointer, eye_at, 16, false)
	await frames(8, true)
	ev_button(eye_at, true)
	await frames(3, true)
	ev_button(eye_at, false)
	await frames(10, true)
	_done.emit()

func perf() -> void:
	for seed_name in ["Starter E", "Merodeador", "Hatchling"]:
		m.new_from_seed(seed_name)
		m.select(-1)
		ui._spine_hover = true
		ui._apply_model()
		await frames(5)
		var t0 := Time.get_ticks_usec()
		for i in 40:
			ui._apply_model()
		var apply_ms := (Time.get_ticks_usec() - t0) / 40000.0
		# one full frame (build + draw) while the spine is dragged
		var t1 := Time.get_ticks_usec()
		for i in 30:
			var N: Array = m.doc.nodes
			m.begin()
			m.move_node(3, N[3].y + .002 * (i % 5), N[3].z)
			m.end()
			ui._idle = 0.0
			await process_frame
			await RenderingServer.frame_post_draw
		var frame_ms := (Time.get_ticks_usec() - t1) / 30000.0
		var count: int = ui.view.column.points.size() if ui.view.get("column") != null else ui.view.sphere_count()
		print("PERF %s vertebrae=%d apply_model_ms=%.2f edit_frame_ms=%.2f" % [seed_name, count, apply_ms, frame_ms])
	_done.emit()
