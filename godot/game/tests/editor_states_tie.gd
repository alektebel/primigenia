extends SceneTree
# ED-2: the real nest editor (studio.gd) against the full-state automaton of tools/proof/editor_states.py. For each thing the player can have in hand
# (nothing, a palette part being dragged, a clicked palette part waiting for the body, a drag of the camera / a part) and each class of pending change,
# the model says what Enter, Esc, Done, Cancel and a mouse release do: stay, drop what is in hand, open a panel or leave. This runs the same inputs on the
# real editor. It also ties the assumption "the game accepts a body without a mouth, without legs, without eyes, without parts" to the real core.
#   godot --headless --audio-driver Dummy --path godot --script res://game/tests/editor_states_tie.gd -- table=<json from editor_states.py --tie-table>
const Parts := preload("res://studio/parts_db.gd")
const Studio := preload("res://studio/ui/studio.gd")
const Profile := preload("res://game/stage/profile.gd")
const Genome := preload("res://studio/genome.gd")
var checks := 0
var fails := 0

func _init() -> void:
	call_deferred("run")

func key(code: int) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	return e

func world_for(cls: int) -> Array:
	var w := CporeWorld.new()
	var setup := CporeWorld.default_setup(42)
	setup.terrain = 1
	setup.wild = []
	setup.obstacles = []
	setup["family"] = [Vector2(-4, 2), Vector2(4, 2), Vector2(0, 7)]
	var nests: Array = setup.get("nests", [])
	nests.append({"kind": 0, "x": 0.0, "z": 0.0, "hp": 0.0, "leader": -1, "members": []})
	setup["nests"] = nests
	w.reset(setup)
	var need := int(w.state().social.first_growth_dna)
	# GAP: below the first-growth DNA. COST: at the need but the change (two levels of the starter part) costs more than the balance. OK: plenty.
	var dna := need - 1 if cls == 3 else (need if cls == 4 else need + 100)
	w.quest_award(0, dna)
	var db := Parts.new()
	var genome: Dictionary = Genome.parse(Profile.load_json("res://game/data/merodeador.json"), db.by_id).genome
	var starter: Dictionary = genome.duplicate(true)
	starter.parts = [{"type": "pico", "t": 1.0, "ang": 0.0, "size": 1.0, "level": 1, "tier": 0}]
	var counts: Array = []
	counts.resize(64)
	counts.fill(0)
	counts[2] = 1
	var profile := Profile.from_studio(starter, Profile.load_json("res://game/data/parts.json"))
	w.lineage_form(JSON.stringify(starter), profile.profile, counts, starter.name, false)
	return [w, starter]

func make(cls: int) -> Array:
	var made := world_for(cls)
	var editor := Studio.new()
	editor.nest_world = made[0]
	editor.nest_genome = made[1]
	root.add_child(editor)
	await process_frame
	editor.set_lang("es")
	var left := [0]
	editor.exit_requested.connect(func() -> void: left[0] += 1)
	editor.nest_confirmed.connect(func(_g: Dictionary) -> void: left[0] += 1)      # Evolve accepted: the host reloads the new body, the editor is gone
	match cls:
		1:
			var doc: Dictionary = editor.model.get_doc()
			doc.skin.cA = "#00ff00"
			editor.model.import_doc(doc)
		2, 3:
			editor.nest_choice.select(0)
			editor._nest_try(0)
		4:
			editor.nest_choice.select(0)
			editor._nest_try(0)
			editor._nest_try(0)
	return [editor, left]


func mouse(button: int, pressed: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	e.position = Vector2(300, 300)
	e.global_position = e.position
	return e

func set_busy(editor, busy: String) -> void:
	match busy:
		"new":
			editor._palette_input(mouse(MOUSE_BUTTON_LEFT, true), "ojo")
			editor._drag["moved"] = true                  # past the 6 px: a drag, not a click
		"pending":
			editor._palette_input(mouse(MOUSE_BUTTON_LEFT, true), "ojo")
			editor._finish_new_drag(Vector2.ZERO)         # released without moving: a click, the part waits for the body
		"other":
			editor._stage_input(mouse(MOUSE_BUTTON_RIGHT, true))      # a camera drag

func busy_of(editor) -> String:
	var k: String = editor._drag.get("kind", "")
	if k == "new":
		return "new"
	if not editor._drag.is_empty():
		return "other"
	if editor._pending_type != "":
		return "pending"
	return "none"

func dialog_of(editor) -> String:
	if editor._confirm == null:
		return "none"
	var texts := []
	for l in editor._confirm.find_children("*", "Label", true, false):
		texts.append((l as Label).text)
	if "Descartar los cambios" in " ".join(texts):
		return "cancel"
	var prim = editor._confirm.find_child("*Primary*", true, false)
	return "evolve" if prim != null and (prim as Button).text.begins_with("Evolucionar") else "refuse"

func result_of(editor, left: Array) -> String:
	if left[0] > 0:
		return "exit"
	return "busy=%s dialog=%s" % [busy_of(editor), dialog_of(editor)]

func press(editor, inp: String) -> void:
	match inp:
		"Enter": editor._unhandled_key_input(key(KEY_ENTER))
		"Esc": editor._unhandled_key_input(key(KEY_ESCAPE))
		"Done": editor.done_button.pressed.emit()
		"Cancel": editor.cancel_button.pressed.emit()
		"Release":
			if busy_of(editor) == "new":
				editor._input(mouse(MOUSE_BUTTON_LEFT, false))
			else:
				editor._stage_input(mouse(MOUSE_BUTTON_RIGHT, false))

func run() -> void:
	var path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("table="):
			path = a.substr(6)
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string(path))
	for r in rows:
		var made: Array = await make(int(r.cls))
		var editor = made[0]
		var left: Array = made[1]
		await process_frame
		set_busy(editor, String(r.busy))
		var before := busy_of(editor)
		checks += 1
		if before != String(r.busy):
			fails += 1
			printerr("FAIL: class %d: could not reach busy=%s (got %s)" % [r.cls, r.busy, before])
			editor.queue_free()
			await process_frame
			continue
		press(editor, String(r.input))
		var got := result_of(editor, left)
		checks += 1
		if got != String(r.result):
			fails += 1
			printerr("FAIL: class %d busy=%s %s -> the editor says '%s', the model says '%s'" % [r.cls, r.busy, r.input, got, r.result])
		editor.queue_free()
		await process_frame
	# the assumption behind property d (the setting "the game accepts any body"): the real core takes a body without each of these
	await core_accepts()
	# no first-visit explanation: a fresh editor shows no panel and holds nothing
	var fresh: Array = await make(0)
	checks += 1
	if fresh[0]._confirm != null or busy_of(fresh[0]) != "none":
		fails += 1
		printerr("FAIL: a freshly opened editor is not idle")
	print("editor-states-tie: %d checks, %d failures" % [checks, fails])
	quit(1 if fails else 0)

func core_accepts() -> void:
	var db := Parts.new()
	var genome: Dictionary = Genome.parse(Profile.load_json("res://game/data/merodeador.json"), db.by_id).genome
	var leg := {"type": "pata", "t": .4, "ang": 2.1, "w": .1, "k": [.1, -.2, .1], "f": [.1, -.4, 0.0], "level": 1, "tier": 0}
	var mouth := {"type": "pico", "t": 1.0, "ang": 0.0, "size": 1.0, "level": 1, "tier": 0}
	var eye := {"type": "ojo", "t": .9, "ang": .9, "size": .3, "level": 1, "tier": 0}
	var variants := {"no mouth": [leg, eye], "no legs": [mouth, eye], "no eyes": [mouth, leg], "no parts at all": []}
	for name in variants:
		var made := world_for(2)
		var w = made[0]
		var starter: Dictionary = genome.duplicate(true)
		starter.parts = [mouth.duplicate(true), leg.duplicate(true), eye.duplicate(true)]
		var counts: Array = []
		counts.resize(64)
		counts.fill(0)
		counts[2] = 1
		var profile := Profile.from_studio(starter, Profile.load_json("res://game/data/parts.json"))
		w.lineage_form(JSON.stringify(starter), profile.profile, counts, starter.name, false)
		var d: Dictionary = starter.duplicate(true)
		d.schema = "cpore.creature/5"
		d.parts = (variants[name] as Array).duplicate(true)
		var rc: int = w.nest_edit(JSON.stringify(d))
		checks += 1
		if rc != 0 or not Genome.parse(d, db.by_id).ok:
			fails += 1
			printerr("FAIL: the core or the genome parser refuses a body with %s (rc %d): the model's setting 'the game accepts any body' would be wrong" % [name, rc])
