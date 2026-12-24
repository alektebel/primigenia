extends SceneTree
## ED-2 item 1: under the pointer a part (eyes first) wins over the spine; hover shows what a click takes.
##   godot --headless --audio-driver Dummy --path godot --script res://studio/tests/test_picking_order.gd
var fails := 0
var checks := 0
var ui
var m

func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		printerr("FAIL: " + msg)

func _frames(n := 3) -> void:
	for i in n:
		await process_frame

func motion(pos: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.global_position = pos
	ui._stage_input(e)

func button(pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = pos
	e.global_position = pos
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	ui._stage_input(e)

func press_kind(pos: Vector2) -> String:
	ui._cancel_drag()
	motion(Vector2(5, 5))
	motion(pos)
	button(pos, true)
	var k: String = ui._drag.get("kind", "")
	button(pos, false)
	m.cancel()
	return k

func screen(p: Vector3) -> Vector2:
	return ui.camera.unproject_position(p)

## Aim at one drawn copy. The midpoint between mirrored eyes can be bare skin.
func part_pos(i: int) -> Vector2:
	var v = ui.view
	var nodes := []
	for e in v.creature.parts:
		if e.index == i:
			nodes.append(e.node)
			break
	for l in v.creature.legs:
		if l.part_index == i:
			nodes.append_array([l.upper, l.lower, l.foot])
	if m.doc.parts[i].type == "ojo" and nodes.size() > 1:
		# Aim at the nearer eye instead of the gap between the pair.
		nodes.sort_custom(func(a, b): return ui.camera.global_position.distance_to(a.global_position) < ui.camera.global_position.distance_to(b.global_position))
		nodes.resize(1)
	var box: Rect2 = v._screen_box(ui.camera, nodes)
	return box.get_center()

func fresh(seed_name: String, dist := -1.0) -> void:
	m.new_from_seed(seed_name)
	ui.frame_creature()
	if dist > 0.0:
		ui._dist = dist
		ui._dist_goal = dist
		ui._place_camera()
	m.select(-1)
	await _frames(25)

func node_pos(i: int) -> Vector2:
	return screen(ui.view.spine_node_positions()[i])

func _init() -> void:
	await process_frame
	ui = load("res://studio/ui/studio.gd").new()
	root.add_child(ui)
	await _frames(6)
	m = ui.model
	await t_eye_on_spine()
	await t_hit_area()
	await t_hover()
	await t_overlap()
	await t_mouth_vs_arrow()
	await t_fine_grab()
	print("picking order checks: %d, failures: %d" % [checks, fails])
	quit(1 if fails > 0 else 0)

func t_eye_on_spine() -> void:
	for seed_name in ["Starter E", "Merodeador"]:
		await fresh(seed_name)
		var N: Array = m.doc.nodes
		# an eye on the top of the body (ang 0 is straight up from the spine) so it sits right over a vertebra handle
		var best_t := .8
		var best_a := 0.0
		var best_d := INF
		var cr = ui.view.creature
		for ti in range(5, 10):
			for ai in range(-8, 9):
				var tt := float(ti) / 10.0
				var aa := float(ai) * .2
				var an: Dictionary = cr.anchor(tt, aa)
				var sp := screen(cr.transform * an["p"])
				for i in N.size():
					var dd := node_pos(i).distance_to(sp)
					if dd < best_d:
						best_d = dd
						best_t = tt
						best_a = aa
		var nk := 0
		var eye: int = m.add_part("ojo", best_t, best_a)
		m.select(-1)
		await _frames(10)
		var c := part_pos(eye)
		# a pointer position where the eye mesh is under the ray AND a vertebra handle is in reach
		var vp := Vector2(-1, -1)
		var v = ui.view
		var nodes := []
		for e in v.creature.parts:
			if e.index == eye:
				nodes.append(e.node)
		var box: Rect2 = v._screen_box(ui.camera, nodes)
		var yy := box.position.y
		while yy <= box.end.y and vp.x < 0.0:
			var xx := box.position.x
			while xx <= box.end.x and vp.x < 0.0:
				var q := Vector2(xx, yy)
				var rr: Array = ui._stage_ray(q)
				if v.hit_part(rr[0], rr[1]) == eye and v.pick_node(ui.camera, q) >= 0:
					vp = q
				xx += 2.0
			yy += 2.0
		ok(vp.x >= 0.0, "%s: setup: a pointer position over the eye mesh is also within reach of a vertebra handle (box %s)" % [seed_name, str(box)])
		c = vp
		ok(press_kind(c) == "part", "%s: pointer over an eye on the spine picks the eye, not the vertebra (got %s)" % [seed_name, press_kind(c)])
		# beside it: a vertebra far from every part picks the vertebra
		var far := -1
		for i in N.size():
			if node_pos(i).distance_to(c) > 60.0 and (ui.view.pick_part(ui.camera, node_pos(i)).is_empty()):
				far = i
		ok(far >= 0, "%s: setup: a vertebra away from the eye exists" % seed_name)
		if far >= 0:
			# The first and last vertebra are the spine's ends: pressing one starts an end drag (studio.gd, pk.kind node, i == 0 or last).
			# With the welded mouth no part covers the last vertebra any more, so it can be the one found here.
			var want := "end" if (far == 0 or far == N.size() - 1) else "node"
			ok(press_kind(node_pos(far)) == want, "%s: beside the eye the vertebra is picked (got %s, want %s)" % [seed_name, press_kind(node_pos(far)), want])
		# the eye can be removed once picked (no rule keeps it): select by click, Delete
		press_kind(c)
		m.select(eye)
		var before: int = m.doc.parts.size()
		ui.on_key_delete()
		ok(m.doc.parts.size() == before - 1, "%s: the picked eye is removed" % seed_name)

## Another part with one of its drawn copies (a pair has two, as pick_part measures them) nearer to `pos` than `px`; half a pixel more is a tie to pick_part, which
## then asks which is in front: at 45 m the starter's own eye, 10.35 px away.
func other_nearer(but: int, pos: Vector2, px: float) -> String:
	var v = ui.view
	var copies := []
	for e in v.creature.parts:
		copies.append([e.index, [e.node]])
	for l in v.creature.legs:
		copies.append([l.part_index, [l.upper, l.lower, l.foot]])
	for c in copies:
		var box: Rect2 = v._screen_box(ui.camera, c[1])
		if c[0] != but and box.size.x >= 0.0 and box.get_center().distance_to(pos) <= px + .5:
			return m.doc.parts[c[0]].type
	return ""

func t_hit_area() -> void:
	var skipped := 0
	for dist in [4.0, 13.0, 45.0]:
		await fresh("Starter E", dist)
		var eye: int = m.add_part("ojo", .55, 1.0)
		m.select(-1)
		await _frames(10)
		for e in ui.view.creature.parts:
			if e.index != eye:
				continue
			var c: Vector2 = ui.view._screen_box(ui.camera, [e.node]).get_center()
			for off in [Vector2(10, 0), Vector2(-10, 0), Vector2(0, 10), Vector2(0, -10)]:
				var pk: Dictionary = ui._pick(c + off)
				var closer := other_nearer(eye, c + off, 10.0)      # a drawn copy of another part is nearer to the pointer than this eye: the order rule hands it the pick
				if closer != "":
					skipped += 1
					print("  zoom %.0f, %s: %s is nearer" % [dist, off, closer])
					continue
				var vp: Dictionary = ui.view.pick_part(ui.camera, c + off)
				# 24 px reach: the eye is picked, unless another part's mesh is exactly under that pointer (it wins by the order rule) and shows there:
				# one that lies under the skin gives way (plan creator-smooth, row 14), to the eye before the vertebra (ED-2: eyes first).
				ok(pk["kind"] == "part" and (pk["part"] == eye or (not vp.is_empty() and vp["exact"])), "zoom %.0f: 10 px from an eye's centre picks the eye or an exact part (%s)" % [dist, str(pk)])
			ok(ui._pick(c)["part"] == eye or ui.view.pick_part(ui.camera, c).get("exact", false), "zoom %.0f: the eye's own centre picks it" % dist)
	ok(skipped <= 8, "most places were really tried (%d of 24 left out)" % skipped)

func t_hover() -> void:
	await fresh("Starter E")
	var eye: int = m.add_part("ojo", .8, 0.0)
	m.select(-1)
	await _frames(10)
	# A251: the smaller starter's projected eye box has empty space at
	# its centre. Aim at the mount and verify the ray hits the drawn eye.
	var c := part_pos(eye)
	for entry in ui.view.creature.parts:
		if entry.index == eye:
			c = screen(entry.node.global_position)
			break
	var ray: Array = ui._stage_ray(c)
	ok(ui.view.hit_part(ray[0], ray[1]) == eye, "hover probe hits the eye mesh")
	motion(Vector2(5, 5))
	motion(c)
	ok(ui.view._hover_part == eye and ui._hover_node == -1, "hover over the eye highlights the eye and no vertebra (part %d node %d)" % [ui.view._hover_part, ui._hover_node])
	var N: Array = m.doc.nodes
	for i in N.size():
		var p := node_pos(i)
		if p.distance_to(c) > 60.0 and ui.view.pick_part(ui.camera, p).is_empty():
			motion(p)
			ok(ui._hover_node == i and ui.view._hover_part == -1, "hover over a vertebra highlights the vertebra only (node %d part %d)" % [ui._hover_node, ui.view._hover_part])
			break

func t_overlap() -> void:
	await fresh("Starter E")
	var big: int = m.add_part("ojo", .6, 0.6)
	m.set_param(big, "size", .7)
	var small: int = m.add_part("ojo", .6, 0.6)
	m.set_param(small, "size", .5)
	m.select(-1)
	await _frames(10)
	var c := part_pos(small)
	var r: Array = ui._stage_ray(c)
	var both_exact: bool = ui.view.hit_part(r[0], r[1]) >= 0
	var pk: Dictionary = ui.view.pick_part(ui.camera, c)
	ok(not pk.is_empty(), "overlapping parts: something is picked")
	ok(pk.get("part", -1) == small or pk.get("part", -1) == big, "overlapping parts: one of the two eyes is picked")
	# two parts hit at the same depth: the smaller on screen first
	var p2: Dictionary = ui.view.pick_part(ui.camera, c)
	ok(pk == p2, "picking is deterministic")
	ok(both_exact, "setup: the ray goes through the eye mesh")

func t_mouth_vs_arrow() -> void:
	await fresh("Starter E")
	var N: Array = m.doc.nodes
	var mouth := -1
	for i in m.doc.parts.size():
		if m.doc.parts[i].type in ["romo", "pico", "fauces"]:
			mouth = i
	ok(mouth >= 0, "starter has a mouth")
	if mouth >= 0:
		m.select(-1)
		ui._spine_hover = true
		await _frames(5)
		var c := part_pos(mouth)
		var pk: Dictionary = ui._pick(c)
		ok(pk["kind"] == "part" and pk["part"] == mouth, "pointer on the mouth picks the mouth (not an arrow or vertebra): %s" % str(pk))

func t_fine_grab() -> void:
	await fresh("Starter E")
	ui._yaw = PI / 2
	ui._pitch = .09
	ui.frame_creature()
	var v = ui.view
	var column = v.column
	var mid: int = column.points.size() / 2
	var p: Vector3 = column.points[mid]
	var pos := screen(p)
	var start: String = m.snapshot()
	motion(pos)
	ok(v.hovered_node() == mid and ui._pick(pos).node == mid, "exact fine hover and pick")
	ok(v.pick_node(ui.camera, pos + Vector2.UP * 23) >= 0, "24 px reach")
	button(pos, true)
	ok(ui._drag.kind == "node", "real mid-body press")
	for i in 8:
		var target := p + Vector3(0, .04, .016) * (i + 1)
		motion(screen(target))
		var active: int = v._active_node
		ok(active >= 0 and column.points[active].distance_to(target) < .03, "visible link follows pointer at frame %d" % i)
	button(pos, false)
	ok(m.undo() and m.snapshot() == start, "one undo restores the exact starter")
	var control: int = v.control_for(mid)
	var radius: float = m.doc.nodes[control].r
	ui._stage_wheel(1, pos)
	ui._close_wheel_tx()
	ok(m.doc.nodes[control].r > radius, "scroll changes the nearest radius")
	m.undo()
	# Without occluding parts, every spool including both ends must be addressable.
	while m.doc.parts.size() > 0:
		m.remove_part(0)
	for i in column.points.size():
		var at := screen(column.points[i])
		ok(ui._pick(at).node == i, "unobscured spool %d picks itself" % i)
	for tail in [true, false]:
		var end: Vector3 = column.points[0 if tail else -1]
		var at := screen(end)
		var count: int = column.points.size()
		button(at, true)
		ok(ui._drag.kind == "end", "direct end press")
		for step in 12:
			motion(screen(end + Vector3(0, 0, -1 if tail else 1)))
			ok(absi(column.points.size() - count) <= 1, "one visible link per step")
			count = column.points.size()
		button(at, false)
		m.undo()
