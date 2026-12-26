extends SceneTree
# ED-2 item 4: eyes are removable like any part, refund included; the core accepts a body without eyes.
# godot --headless --audio-driver Dummy --path godot --script res://game/tests/editor_eye_test.gd
const Parts := preload("res://studio/parts_db.gd")
const Studio := preload("res://studio/ui/studio.gd")
const Profile := preload("res://game/stage/profile.gd")
const Genome := preload("res://studio/genome.gd")
var checks := 0
var failures := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + what)
	else:
		print("  ok ", what)

func _init() -> void:
	call_deferred("run")

func run() -> void:
	# --- standalone editor: every removal path takes an eye away and the DNA comes back
	var ui = Studio.new()
	root.add_child(ui)
	await process_frame
	await process_frame
	var m = ui.model
	m.new_from_seed("Starter E")
	while _eyes(m) > 0:                               # it has its own eyes since 2026-12-23: start from none, as this test always did
		m.remove_part(_first_eye(m))
	var eye: int = m.add_part("ojo", .85, .9)
	check(eye >= 0, "an eye is added to the starter")
	var cost_with: int = m.standalone_cost(m.doc)
	m.select(eye)
	ui.on_key_delete()
	check(_eyes(m) == 0, "Delete removes the eye")
	check(m.standalone_cost(m.doc) == cost_with - 5, "the eye's 5 DNA come back (%d -> %d)" % [cost_with, m.standalone_cost(m.doc)])
	m.undo()
	check(_eyes(m) == 1, "undo brings the eye back")
	# the panel button
	eye = _first_eye(m)
	m.select(eye)
	ui._rebuild_panel()
	var btn: Button = null
	for b in ui.panel_box.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with("Quitar pieza") or (b as Button).text.begins_with("Remove part"):
			btn = b
	check(btn != null, "the panel has a Remove part button for an eye")
	if btn != null:
		btn.pressed.emit()
		check(_eyes(m) == 0, "the panel button removes the eye")
	m.undo()
	# drag out of the body: press on the eye, move it off the creature
	await process_frame
	ui.frame_creature()
	await process_frame
	await process_frame
	eye = _first_eye(m)
	var vc = ui.view
	var nodes := []
	for e in vc.creature.parts:
		if e.index == eye:
			nodes.append(e.node.find_child("Globe", true, false))      # what a person aims at; the box of the whole eye has the skirt of its lids in it
			break  # Aim at one eye. The centre of the pair can be bare skin.
	var c: Vector2 = vc._screen_box(ui.camera, nodes).get_center()
	var near := c                                     # seen edge-on there is a gap of 2 to 4 px between lid and globe (it was there before the eye was sunk): up to 6 px beside it is the eye too
	for k in 25:
		var q := c + Vector2(k % 5 - 2, k / 5 - 2) * 3.0
		if vc.pick_part(ui.camera, q).get("part", -1) == eye and (near == c or q.distance_to(c) < near.distance_to(c)):
			near = q
	c = near
	_mouse(ui, c, true, false)
	check(ui._drag.get("kind") == "part" and m.selected == eye, "press starts a drag on the eye")
	_mouse(ui, c + Vector2(30, -30), false, true)
	_mouse(ui, Vector2(1100, 600), false, true)       # far off the body
	_mouse(ui, Vector2(1100, 600), false, false)
	check(_eyes(m) == 0, "dragging the eye off the body removes it (%d eyes left)" % _eyes(m))
	m.undo()
	# no eyes at all and no rule objects
	m.new_from_seed("Starter E")
	while _eyes(m) > 0:
		m.remove_part(_first_eye(m))
	check(_eyes(m) == 0 and m.validate().ok, "a body with zero eyes is a valid document")
	# --- the core: a nest body without eyes
	var w := CporeWorld.new()
	var setup := CporeWorld.default_setup(42)
	setup.terrain = 1
	setup.wild = []
	setup.obstacles = []
	setup["family"] = [Vector2(-4, 2), Vector2(4, 2), Vector2(0, 7)]
	var nests: Array = setup.get("nests", [])
	nests.append({"kind": 0, "x": 0.0, "z": 0.0, "hp": 0.0, "leader": -1, "members": []})
	setup["nests"] = nests
	check(w.reset(setup) == 0, "world resets with a nest family")
	check(w.quest_award(0, 120) == 0, "120 DNA earned")
	var db := Parts.new()
	var genome: Dictionary = Genome.parse(Profile.load_json("res://game/data/merodeador.json"), db.by_id).genome
	var starter: Dictionary = genome.duplicate(true)
	starter.parts = [{"type": "pico", "t": 1.0, "ang": 0.0, "size": 1.0, "level": 1, "tier": 0}, {"type": "ojo", "t": .9, "ang": .95, "size": .6, "level": 1, "tier": 0}]
	var counts: Array = []
	counts.resize(64)
	counts.fill(0)
	counts[2] = 1
	var profile := Profile.from_studio(starter, Profile.load_json("res://game/data/parts.json"))
	check(w.lineage_form(JSON.stringify(starter), profile.profile, counts, starter.name, false) == 0, "the lineage's first form has an eye")
	var editor := Studio.new()
	editor.nest_world = w
	editor.nest_genome = genome
	root.add_child(editor)
	await process_frame
	editor.model.import_doc(starter)
	var eye2: int = _first_eye(editor.model)
	check(eye2 >= 0, "the nest editor holds a body with an eye")
	editor.model.select(eye2)
	editor.on_key_delete()
	check(_eyes(editor.model) == 0, "the eye is removed in the nest editor")
	var rc: int = w.nest_apply(JSON.stringify(editor._nest_doc()))
	print("  nest_apply without the eye: rc ", rc)
	var rc2: int = w.nest_edit(JSON.stringify(editor._nest_doc()))
	print("  nest_edit without the eye: rc ", rc2)
	check(rc == 0 or rc == -23, "the core does not refuse the body for lacking an eye on apply (rc %d; -23 = parts changed, use Evolve)" % rc)
	check(rc2 == 0, "the core evolves a body without eyes (rc %d)" % rc2)
	print("eye test: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _eyes(m) -> int:
	var n := 0
	for p in m.doc.parts:
		if p.type in ["ojo", "tallo", "eye_triad"]:
			n += 1
	return n

func _first_eye(m) -> int:
	for i in m.doc.parts.size():
		if m.doc.parts[i].type in ["ojo", "tallo", "eye_triad"]:
			return i
	return -1

func _mouse(ui, pos: Vector2, press: bool, moving: bool) -> void:
	if moving:
		var e := InputEventMouseMotion.new()
		e.position = pos
		e.global_position = pos
		ui._stage_input(e)
	else:
		var b := InputEventMouseButton.new()
		b.position = pos
		b.global_position = pos
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = press
		ui._stage_input(b)
