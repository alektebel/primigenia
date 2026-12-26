extends SceneTree
## Creator package 1 (docs/briefs/creator-live-drag.md): a part in the hand moves alone, the body is built whole on release, nothing covers the part.
##   godot --headless --audio-driver Dummy --path godot --script res://studio/tests/test_live_drag.gd [-- quick]
## The button is a real one (Input.parse_input_event): the view asks Input whether the hand is down.

const View := preload("res://studio/creature_view_real.gd")
const Model := preload("res://studio/model.gd")
const STEPS := 20
const MEDIAN_MS := 8.0       # plan creator-smooth.md, section 5, package 1
const WORST_MS := 16.0
const CONTACT_MS := 33.0
const FASTER := 8.0          # than a full build in the same run
const PLACE_M := .002        # the fuzz bot's rule "same" (editor_fuzz.gd)
const FIRST := ["pua", "cuerno", "placa"]
const OTHERS := ["cresta", "ojo", "oreja", "antena", "tail_spike", "maza", "aleta", "arm_grasper", "wing_flap", "horn_crown", "eye_stalk", "tallo", "tail_hammer", "lure_lantern", "sac_spitter"]

var fails := 0
var checks := 0
var view: Node3D
var m
var cam: Camera3D

func ok(cond: bool, msg: String) -> bool:
	checks += 1
	if not cond:
		fails += 1
		printerr("FAIL: " + msg)
	return cond

func hand(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func ms(f: Callable) -> float:
	var t := Time.get_ticks_usec()
	f.call()
	return (Time.get_ticks_usec() - t) / 1000.0

func median(a: Array) -> float:
	var b := a.duplicate()
	b.sort()
	return b[b.size() / 2]

func load_body(body: String) -> void:
	if view != null:
		view.free()
	m = Model.new()
	if body == "hatchling":
		m.import_doc(JSON.parse_string(FileAccess.get_file_as_string("res://game/data/starters/e_first.json")))
	else:
		m.new_from_seed(body)
	view = View.new()
	root.add_child(view)
	m.changed.connect(func(_live): apply())
	m.selection_changed.connect(func(): view.set_selection(m.selected))
	apply()

## What the studio does for every change (studio.gd _apply_model).
func apply() -> void:
	view.set_genome(m.doc)
	view.set_selection(m.selected)

func entries(c, i: int) -> Array:
	return c.parts.filter(func(e): return e.index == i)

func box_of(e: Dictionary) -> AABB:
	var out := AABB()
	var first := true
	for mi in e.node.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (e.node.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out

## Every mesh of the drawn body against a body built from nothing: same count, places and boxes.
func same_as_fresh(label: String) -> void:
	var f = load("res://creature/creature.gd").new()
	root.add_child(f)
	f.load_genome(m.doc)
	var c = view.creature
	ok(f.parts.size() == c.parts.size() and f.legs.size() == c.legs.size(), "%s: %d parts, a fresh body has %d" % [label, c.parts.size(), f.parts.size()])
	var a: Array = f.mesh_instances()
	var b: Array = c.mesh_instances()
	if not ok(a.size() == b.size(), "%s: %d meshes, a fresh body has %d" % [label, b.size(), a.size()]):
		f.free()
		return
	var worst := 0.0
	c.reset_spine_pose()
	for i in a.size():
		var x: Transform3D = f.global_transform.affine_inverse() * a[i].global_transform
		var y: Transform3D = c.global_transform.affine_inverse() * b[i].global_transform
		for k in 8:
			worst = maxf(worst, (x * a[i].get_aabb().get_endpoint(k)).distance_to(y * b[i].get_aabb().get_endpoint(k)))
	ok(worst < 1e-4, "%s: a mesh box is %.5f m from the fresh body's" % [label, worst])
	f.free()

## The held part in the middle of a drag: at the place a fresh body gives it, and about as big.
func near_fresh(label: String, i: int) -> float:
	var f = load("res://creature/creature.gd").new()
	root.add_child(f)
	f.load_genome(m.doc)
	view.creature.reset_spine_pose()
	var a := entries(f, i)
	var b := entries(view.creature, i)
	var off := 0.0
	if ok(a.size() == b.size() and a.size() > 0, "%s: %d copies in the hand, a fresh body has %d" % [label, b.size(), a.size()]):
		for k in a.size():
			var x: Transform3D = f.global_transform.affine_inverse() * a[k].node.global_transform
			var y: Transform3D = view.creature.global_transform.affine_inverse() * b[k].node.global_transform
			ok(a[k].side == b[k].side and x.origin.distance_to(y.origin) < PLACE_M, "%s: side %d is %.4f m from its place" % [label, a[k].side, x.origin.distance_to(y.origin)])
			ok(a[k].bone == b[k].bone, "%s: carried by bone %d, not %d" % [label, b[k].bone, a[k].bone])
			ok(x.basis.orthonormalized().get_rotation_quaternion().angle_to(y.basis.orthonormalized().get_rotation_quaternion()) < .01 if x.basis.determinant() > 0 else true, "%s: turned otherwise" % label)
			var sx := box_of(a[k]).size * x.basis.get_scale().abs()
			var sy := box_of(b[k]).size * y.basis.get_scale().abs()
			off = maxf(off, absf(sy.length() / maxf(sx.length(), 1e-6) - 1.0))
	f.free()
	return off

func body_id() -> int:
	return view.creature.body_mesh.get_instance_id()

func marks() -> Array:
	var out := []
	if view._ring_green.visible: out.append("green ring")
	for r in view._rings:
		if r.visible: out.append("gold ring")
	if view.spine_alpha() > .02: out.append("vertebrae")
	if view._rot_bead.visible: out.append("bead")
	if view._leg_group.get_children().any(func(n): return not n.is_queued_for_deletion()): out.append("joints")
	return out

func wash(i: int) -> bool:
	return view._part_meshes(i).any(func(mi): return mi.material_overlay != null)

## A drag from the palette: contact, 20 steps along the body, over the back once, release.
func palette_drag(body: String, type: String, timed: bool) -> void:
	var label := "%s, %s" % [body, type]
	var full := []
	for i in 5:
		full.append(ms(func(): view.creature.load_genome(m.doc)))
	view._raw = {}
	view._doc_key = ""
	apply()
	await process_frame
	var whole := body_id()
	hand(true)
	m.begin()
	var idx := [-1]
	var contact := ms(func(): idx[0] = m.add_part(type, .4, .7))
	var i: int = idx[0]
	if not ok(i >= 0, label + ": the part goes on"):
		hand(false)
		m.cancel()
		return
	ok(body_id() == whole and view._live, label + ": first contact does not rebuild the body")
	var steps := []
	var off := 0.0
	for k in STEPS:
		var u := float(k + 1) / STEPS
		var t := lerpf(.4, .78, u)
		var ang := lerpf(.7, 1.6, u) if k < 14 else lerpf(.02, 1.2, (u - .7) / .3)     # the last third starts on the middle line
		steps.append(ms(func():
			m.place_part(i, t, ang)
			m.refit_part(i)))
		if k % 5 == 2 or k == 14:
			off = maxf(off, near_fresh("%s, step %d" % [label, k], i))
		if k == 14:
			await process_frame
			ok(marks().is_empty() and not wash(i), "%s: drawn over the held part: %s%s" % [label, marks(), ", the wash" if wash(i) else ""])
	ok(body_id() == whole, label + ": no step rebuilt the body")
	if timed:
		print("  %-22s contact %5.1f  step median %4.1f worst %4.1f  full build %5.1f ms  size off %.0f %%" % [label, contact, median(steps), steps.max(), median(full), off * 100])
		ok(contact < CONTACT_MS, "%s: first contact %.1f ms" % [label, contact])
		ok(median(steps) < MEDIAN_MS and steps.max() < WORST_MS, "%s: step median %.1f, worst %.1f ms" % [label, median(steps), steps.max()])
		ok(median(steps) * FASTER < median(full), "%s: a step is only %.1f times faster than a full build" % [label, median(full) / median(steps)])
	else:
		print("  %-22s contact %5.1f  step median %4.1f worst %4.1f  size off %.0f %%" % [label, contact, median(steps), steps.max(), off * 100])
	# an eye's lids lie on the skin where it was drawn, so its box differs where the skin bends otherwise
	ok(off < (.2 if type in ["ojo", "tallo", "eye_stalk"] else .15), "%s: the held part is %.0f %% off its size" % [label, off * 100])
	hand(false)
	m.end()
	ok(not view._live and view.held_part() < 0, label + ": whole again on release")
	same_as_fresh(label + ", released")
	await process_frame
	ok(marks().count("green ring") + marks().count("gold ring") <= 1 and not wash(i), label + ": more than one ring, or a wash, after the drop: %s" % [marks()])

## A part already on the body: moved, turned, let go off the body and back, cancelled.
func placed_drag(body: String) -> void:
	for type in FIRST:
		load_body(body)
		var i: int = m.add_part(type, .45, .8)
		var label := "%s, placed %s" % [body, type]
		var whole := body_id()
		hand(true)
		m.begin()
		for k in 6:
			m.place_part(i, .45 + .03 * k, .8 + .1 * k)
		ok(body_id() == whole, label + ": moved alone")
		ok(near_fresh(label + ", moved", i) < .15, label + ": another size in the hand")
		view.hide_part(i, true)
		await process_frame
		ok(marks().is_empty(), label + ": off the body, still drawn: %s" % [marks()])
		view.hide_part(i, false)
		m.place_part(i, .3, .05)
		near_fresh(label + ", on the middle line", i)
		hand(false)
		view.hide_part(-1, false)
		m.end()
		same_as_fresh(label + ", released")
		# turned by the bead: the bead stays, the rings go
		whole = body_id()
		hand(true)
		m.begin()
		m.set_param(i, "rot", .7)
		m.set_param(i, "tilt", .4)
		await process_frame
		ok(body_id() == whole and marks().filter(func(x): return x != "vertebrae") == ["bead"], label + ": while it turns only the bead stays: %s" % [marks()])
		near_fresh(label + ", turned", i)
		hand(false)
		m.end()
		same_as_fresh(label + ", turned and released")
		# Esc with the button still down
		hand(true)
		m.begin()
		m.place_part(i, .7, 1.2)
		m.cancel()
		view.hide_part(-1, false)
		ok(not view._live, label + ": Esc builds whole at once")
		same_as_fresh(label + ", Esc")
		# the button comes up and nobody says so (the window lost it): the next frame builds whole
		m.begin()
		m.place_part(i, .7, 1.2)
		hand(false)
		await process_frame
		await process_frame
		ok(not view._live, label + ": whole on the next frame")
		same_as_fresh(label + ", lost release")
		m.end()
		# in, out and in again from the palette, then out for good
		hand(true)
		m.begin()
		var j: int = m.add_part(type, .5, .5)
		m.remove_part(j)
		ok(entries(view.creature, j).is_empty(), label + ": off the body it is gone")
		j = m.add_part(type, .6, .5)
		near_fresh(label + ", back in", j)
		m.remove_part(j)
		hand(false)
		m.cancel()
		same_as_fresh(label + ", let go off the body")

## Legs and mouths change the skin: every step is a full build, and the marks go just the same. Without a button every change is a full build.
func full_path() -> void:
	load_body("hatchling")
	for type in ["pata", "fauces"]:
		var i := -1
		for k in m.doc.parts.size():
			if m.doc.parts[k].type == type:
				i = k
		m.select(i)
		var before := body_id()
		hand(true)
		m.begin()
		m.place_part(i, float(m.doc.parts[i].t) - .04, m.doc.parts[i].ang)
		ok(body_id() != before and not view._live, type + ": a step builds the whole body")
		await process_frame
		ok(marks().is_empty() and not wash(i), type + ": nothing over it in the hand: %s" % [marks()])
		same_as_fresh(type + " in the hand")
		hand(false)
		m.end()
		same_as_fresh(type + " released")
		await process_frame
		ok("green ring" in marks() and view.held_part() < 0, type + ": its ring comes back: %s" % [marks()])
	var p: int = m.add_part("pua", .5, .5)
	var b := body_id()
	m.nudge_part(p, .02, 0.0)
	ok(body_id() != b and not view._live, "a key builds the whole body")
	same_as_fresh("nudged")

## hit_body skips the skull's search far from the head: the same answer as asking it for every point of the skin.
func picks() -> void:
	for body in ["hatchling", "Merodeador", "Zancuda"]:
		load_body(body)
		var c = view.creature
		var far := 0
		for i in 40:
			for j in 12:
				var a: Dictionary = c.anchor(i / 39.0, TAU * j / 12.0)
				var h: Dictionary = view._ray_mesh(c.body_mesh, a.p + a.n * .3, -a.n)
				var got: Dictionary = view.hit_body(a.p + a.n * .3, -a.n)
				if h.is_empty() or c.jaw_bone < 0:
					continue
				var asked: Dictionary = c.weld_pick(h.face, view.to_local(h.point))
				if not asked.is_empty():
					far += int(absf(asked.t - got.t) > 1e-6 or absf(asked.ang - got.ang) > 1e-6)
		ok(far == 0, "%s: %d points of the skin are picked otherwise" % [body, far])

## Parts the hand can put near a leg's root, and more than CROWD_LOW copies of one (drawn at low detail).
func special() -> void:
	load_body("Merodeador")
	hand(true)
	m.begin()
	var i: int = m.add_part("pua", .5, .9)
	for k in 10:
		m.place_part(i, .4 + .03 * k, 2.0)      # over the hips and shoulders (legs at t .44 and .7, ang 2.1)
	near_fresh("over the legs", i)
	hand(false)
	m.end()
	same_as_fresh("over the legs, released")
	m.set_part_key(i, "single", -1)
	hand(true)
	m.begin()
	m.place_part(i, .5, .9)
	near_fresh("one side only", i)
	hand(false)
	m.end()
	same_as_fresh("one side only, released")

func point(p: Vector2, down: bool) -> void:
	var e := InputEventMouseMotion.new()
	e.position = root.get_final_transform() * p
	e.global_position = e.position
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	Input.parse_input_event(e)
	Input.flush_buffered_events()

## The same through the real studio: a part from the palette and then taken again, by window events. The time is the whole event: finding the
## body under the pointer, the step, the panel's numbers.
func in_studio(body: String) -> void:
	if view != null:
		view.free()
		view = null
	var ui = load("res://studio/ui/studio.gd").new()
	root.add_child(ui)
	for i in 6:
		await process_frame
	ui.model.new_from_seed(body) if body != "hatchling" else ui.model.import_doc(JSON.parse_string(FileAccess.get_file_as_string("res://game/data/starters/e_first.json")))
	ui.frame_creature()
	for i in 6:
		await process_frame
	view = ui.view
	m = ui.model
	var at := func(t: float, ang: float) -> Vector2: return ui.camera.unproject_position(view.part_anchor_at(t, ang)) + ui.stage.global_position
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(20, 300)
	press.global_position = press.position
	hand(true)
	ui._palette_input(press, "pua")
	ui._drag["moved"] = true
	var whole := body_id()
	var steps := []
	for k in STEPS + 1:
		var p: Vector2 = at.call(lerpf(.4, .75, float(k) / STEPS), .5)
		steps.append(ms(func(): point(p, true)))
		await process_frame
		if k == 10:
			ok(marks().is_empty() and not wash(m.selected), "studio, %s: drawn over the carried part: %s" % [body, marks()])
	ok(view._live and body_id() == whole, "studio, %s: no step rebuilt the body" % body)
	var contact: float = steps.pop_front()
	print("  studio, %-13s contact %5.1f  whole event median %4.1f worst %4.1f ms" % [body, contact, median(steps), steps.max()])
	var release := ms(func(): hand(false))
	ok(ui._drag.is_empty() and not view._live, "studio, %s: released and whole" % body)
	print("  studio, %-13s release %5.1f ms" % [body, release])
	same_as_fresh("studio, %s, released" % body)
	ok(m.can_undo(), "one edit to undo")
	m.undo()
	same_as_fresh("studio, %s, undone" % body)
	ui.queue_free()
	view = null
	await process_frame

## The knee and foot balls: as wide on screen on a small and a big body, at any zoom and window size, and the area that answers covers them.
func joints() -> void:
	if view != null:
		view.free()
		view = null
	var was := root.size
	for size in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = size
		var ui = load("res://studio/ui/studio.gd").new()
		root.add_child(ui)
		for body in ["hatchling", "Merodeador"]:
			if body == "hatchling":
				ui.model.import_doc(JSON.parse_string(FileAccess.get_file_as_string("res://game/data/starters/e_first.json")))
			else:
				ui.model.new_from_seed(body)
			ui.frame_creature()
			for i in 6:
				await process_frame
			var leg := -1
			for k in ui.model.doc.parts.size():
				if ui.parts_db.is_leg(ui.model.doc.parts[k].type):
					leg = k
			ui.model.select(leg)
			var near: float = ui._dist
			for zoom in [1.0, .5, 2.0]:
				ui._dist = near * zoom
				ui._dist_goal = near * zoom
				for i in 3:
					await process_frame
				var label := "%s at %dx%d, distance x%.1f" % [body, size.x, size.y, zoom]
				var balls: Array = ui.view._leg_group.get_children().filter(func(n): return n is MeshInstance3D and n.mesh is SphereMesh and not n.is_queued_for_deletion())
				ok(balls.size() == 4, "%s: %d balls for a pair of legs" % [label, balls.size()])
				var most := 0.0
				for b in balls:
					if ui.camera.is_position_behind(b.global_position):
						continue
					var c: Vector2 = ui.camera.unproject_position(b.global_position)
					var rim: float = c.distance_to(ui.camera.unproject_position(b.global_position + ui.camera.global_basis.y * b.mesh.radius * b.global_basis.x.length()))
					most = maxf(most, rim)
					ok(rim > 7.5 and rim < 11.0, "%s: a ball is %.1f px in radius" % [label, rim])
					for way in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
						ok(not ui._near_joint(c + way * rim).is_empty(), label + ": the rim of a ball does not answer")
						ok(not ui._near_joint(c + way * 12.0).is_empty(), label + ": the pointer 12 px from a ball gets no answer")
				if zoom == 1.0:
					print("  joints, %-40s %.1f px in radius on the canvas, %.1f on the window" % [label, most, most * root.get_final_transform().get_scale().x])
		ui.queue_free()
		await process_frame
	root.size = was

func _init() -> void:
	await process_frame
	cam = Camera3D.new()
	cam.position = Vector3(6, 3, 4)
	root.add_child(cam)
	cam.look_at(Vector3(0, 1, 0))
	cam.current = true
	var quick := OS.get_cmdline_user_args().has("quick")
	for body in ["hatchling", "Merodeador"]:
		for type in FIRST:
			load_body(body)
			await palette_drag(body, type, true)
		if not quick:
			for type in OTHERS:
				load_body(body)
				await palette_drag(body, type, false)
			await placed_drag(body)
	await full_path()
	special()
	picks()
	for body in ["hatchling", "Merodeador"]:
		await in_studio(body)
	await joints()
	print("live_drag checks: %d, failures: %d" % [checks, fails])
	quit(int(fails > 0))
