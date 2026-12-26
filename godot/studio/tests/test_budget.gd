extends SceneTree
## ED-2 item 3: a part that costs more than the DNA left cannot be added by any path; the palette says so.
##   godot --headless --audio-driver Dummy --path godot --script res://studio/tests/test_budget.gd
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

func mm(pos: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.global_position = pos
	ui._stage_input(e)

func mb(pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = pos
	e.global_position = pos
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	ui._stage_input(e)

func _init() -> void:
	await process_frame
	ui = load("res://studio/ui/studio.gd").new()
	root.add_child(ui)
	await _frames(6)
	m = ui.model
	await t_standalone()
	print("budget checks: %d, failures: %d" % [checks, fails])
	quit(1 if fails > 0 else 0)

func fill_to(left: int) -> void:
	# add the cheapest parts until `left` DNA remain (the model's own add path)
	m.new_from_seed("Starter E")
	while ui.dna_left() > left:
		var before: int = m.doc.parts.size()
		m.add_part("ojo")
		if m.doc.parts.size() == before:
			break
	await _frames(3)

func t_standalone() -> void:
	m.new_from_seed("Starter E")
	await _frames(3)
	ok(ui.dna_left() > 0, "starter has DNA left (%d)" % ui.dna_left())
	# every starter and seed fits
	for sd in m.SEEDS.keys() + ["Starter E"]:
		m.new_from_seed(sd)
		ok(m.standalone_cost(m.doc) <= ui.DNA_BUDGET, "%s fits the budget (%d)" % [sd, m.standalone_cost(m.doc)])
	m.new_from_seed("Starter E")
	await _frames(3)
	var dna_view: int = ui.dna_value()
	ok(dna_view == m.standalone_cost(m.doc), "the model's cost equals the creature's stats DNA (%d vs %d)" % [dna_view, m.standalone_cost(m.doc)])
	# fill the body until a costly part (fauces 25) no longer fits but an eye (5) still does
	m.new_from_seed("Starter E")
	var guard := 0
	while ui.dna_left() >= 25 and guard < 200:
		m.add_part("fauces")
		guard += 1
	await _frames(4)
	var left: int = ui.dna_left()
	ok(left < 25 and left >= 0, "filled the body: %d DNA left" % left)
	ok(not ui.can_afford("fauces"), "fauces (25) does not fit in %d" % left)
	ok(ui.palette_buttons["fauces"].get_meta("fits") == false and ui.palette_buttons["fauces"].modulate.a < .9, "its palette entry is dimmed")
	# A260.8 and .16: no sentence says it; the price does, in red
	ok(_red_price("fauces") and not _red_price("ojo"), "its price is red, the price of an eye, which still fits, is not")
	ui._palette_hover("fauces", true)
	ok(ui.palette_buttons["fauces"].tooltip_text in ["", ui.i18n.part_name("fauces")], "its tooltip explains nothing: '%s'" % ui.palette_buttons["fauces"].tooltip_text)
	ui._palette_hover("fauces", false)
	# path 1: model add
	var n0: int = m.doc.parts.size()
	ok(m.add_part("fauces") == -1 and m.doc.parts.size() == n0, "model.add_part refuses")
	ok(m.last_refusal.get("what", "") == "fauces", "the refusal names the part")
	# path 2: drag from the palette does not start
	ui._palette_input(_press_event(), "fauces")
	ok(ui._drag.get("kind", "") != "new", "dragging it out does not start")
	await _frames(3)
	ok(absf(ui.palette_buttons["fauces"].rotation) > 0.0, "the tile shakes its head")
	ok(ui.hint_label.text == "" or not ui.hint_label.visible, "and no sentence comes with it: '%s'" % ui.hint_label.text)
	ok(ui._pending_type == "", "a click on the palette does not arm a pending part")
	# path 3: click-then-click with a pending type armed by other means
	ui._pending_type = "fauces"
	var body_pt: Vector2 = ui.camera.unproject_position(ui.view.spine_node_positions()[3])
	mb(body_pt, true)
	mb(body_pt, false)
	ok(m.doc.parts.size() == n0, "the click path adds nothing over budget")
	# path 4: keyboard / API drop
	ok(ui.drop_part_at_t("fauces", .5, 0.0) == -1, "drop_part_at_t refuses")
	# path 5: vertebra add and end drag
	var nodes0: int = m.doc.nodes.size()
	var cost0: int = m.standalone_cost(m.doc)
	var guard2 := 0
	while ui.dna_left() >= 5 and guard2 < 40:
		m.add_vertebra(2)
		guard2 += 1
	ok(ui.dna_left() >= 0, "vertebra adds stop at the budget (left %d)" % ui.dna_left())
	var left_now: int = ui.dna_left()
	if left_now < 5:
		ok(not m.add_vertebra(2), "a vertebra that does not fit is refused")
		var N: Array = m.doc.nodes
		m.begin()
		m.bend_end(N.size() - 1, N[N.size() - 1].y, N[N.size() - 1].z + 6.0)
		m.end()
		ok(ui.dna_left() >= 0, "extending the neck cannot pass the budget (left %d)" % ui.dna_left())
	# eyes (5) still fit when 5 left; random sequence of adds never passes the budget
	m.new_from_seed("Starter E")
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var ids: Array = ui.parts_db.by_id.keys()
	for k in 400:
		var id: String = ids[rng.randi() % ids.size()]
		match rng.randi() % 4:
			0: m.add_part(id, rng.randf(), rng.randf_range(-3, 3))
			1: ui.drop_part_at_t(id, rng.randf(), rng.randf_range(-3, 3))
			2: m.add_vertebra(rng.randi() % (m.doc.nodes.size() - 1))
			3: if m.doc.parts.size() > 3: m.remove_part(rng.randi() % m.doc.parts.size())
		ok(m.standalone_cost(m.doc) <= ui.DNA_BUDGET, "random add %d stays in budget (%d)" % [k, m.standalone_cost(m.doc)])

func _red_price(id: String) -> bool:
	return (ui.palette_buttons[id].get_node("Cost").get_theme_stylebox("normal") as StyleBoxFlat).bg_color == Color("e0533d")

func _press_event() -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	return e
