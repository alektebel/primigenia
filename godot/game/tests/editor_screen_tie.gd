extends SceneTree
# EV-3: the real nest editor (studio.gd) against the screen automaton of tools/proof/editor_model.py. For each class of pending change (none, free, a
# change that can be paid, below the first-growth DNA, costs more than the balance) and each input (Enter, Esc, Done, Cancel; on a panel: Enter, Esc, the
# default row, the second row) the model says what happens: leave, stay in the editor, or which panel opens. This runs the same inputs on the real editor.
#   godot --headless --audio-driver Dummy --path godot --script res://game/tests/editor_screen_tie.gd -- table=<json from editor_model.py --screen-table>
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

func press(editor, inp: String) -> void:
	match inp:
		"Enter": editor._unhandled_key_input(key(KEY_ENTER))
		"Esc": editor._unhandled_key_input(key(KEY_ESCAPE))
		"Done": editor.done_button.pressed.emit()
		"Cancel": editor.cancel_button.pressed.emit()
		"Primary":
			var b = editor._confirm.find_child("*Primary*", true, false)
			if b != null: b.pressed.emit()
		"Secondary":
			var b = editor._confirm.find_child("*Secondary*", true, false)
			if b != null: b.pressed.emit()

func label(editor, left: Array) -> String:
	if left[0] > 0:
		return "exit"
	if editor._confirm == null:
		return "edit"
	var texts := []
	for l in editor._confirm.find_children("*", "Label", true, false):
		texts.append((l as Label).text)
	if "Descartar los cambios" in " ".join(texts):
		return "panel_cancel"
	var prim = editor._confirm.find_child("*Primary*", true, false)
	return "panel_done:evolve" if prim != null and (prim as Button).text.begins_with("Evolucionar") else "panel_done:refuse"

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
		if r.panel == "panel_cancel":
			press(editor, "Cancel")
		elif String(r.panel).begins_with("panel_done"):
			press(editor, "Done")
		var before := label(editor, left)
		var want_before: String = "panel_cancel" if r.panel == "panel_cancel" else String(r.panel)
		if r.panel != "" and before != want_before:
			checks += 1
			fails += 1
			printerr("FAIL: class %d: reaching '%s' gave '%s'" % [r.cls, r.panel, before])
			editor.queue_free()
			await process_frame
			continue
		press(editor, String(r.input))
		var got := label(editor, left)
		checks += 1
		if got != String(r.result):
			fails += 1
			printerr("FAIL: class %d %s %s -> the editor says '%s', the model says '%s'" % [r.cls, r.panel, r.input, got, r.result])
		editor.queue_free()
		await process_frame
	print("editor-screen-tie: %d checks, %d failures" % [checks, fails])
	quit(1 if fails else 0)
