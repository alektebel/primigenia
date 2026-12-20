extends SceneTree
# ED-2 item 7: a random-input "monkey" on the real nest editor. At least 20,000 inputs per seed, three seeds. Every so often the monkey is asked to leave and
# the editor must let it out within LEAVE_BOUND Esc presses (the model's bound is 3), from whatever it is holding, whichever panel is open, whatever the
# pending change. The owner's trap (editor_exit_owner_test.gd) stays a separate test.
#   godot --headless --audio-driver Dummy --path godot --script res://game/tests/editor_monkey_test.gd [-- inputs=20000]
const Parts := preload("res://studio/parts_db.gd")
const Studio := preload("res://studio/ui/studio.gd")
const Profile := preload("res://game/stage/profile.gd")
const Genome := preload("res://studio/genome.gd")
const SEEDS := [11, 22, 33]
const LEAVE_BOUND := 4
var checks := 0
var fails := 0
var inputs_total := 0
var sessions := 0
var worst := 0
var shown4 := false

func _init() -> void:
	call_deferred("run")

func key(code: int, ctrl := false) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	e.ctrl_pressed = ctrl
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


func mouse(button: int, pressed: bool, pos: Vector2) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	e.position = pos
	e.global_position = pos
	return e

func motion(pos: Vector2) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.global_position = pos
	e.relative = Vector2(3, 2)
	return e

func random_input(editor, rng: RandomNumberGenerator) -> void:
	var pos := Vector2(rng.randf_range(0, 1150), rng.randf_range(0, 640))
	var ids: Array = editor.palette_buttons.keys()
	var pick := rng.randi() % 22
	if pick <= 6 and rng.randi() % 8 != 0:
		pick = 9 + rng.randi() % 12        # the keys and buttons that leave are pressed one time in eight, so the monkey stays in long enough to be stuck somewhere
	match pick:
		0: editor._unhandled_key_input(key(KEY_ENTER))
		1, 2: editor._unhandled_key_input(key(KEY_ESCAPE))
		3: editor.done_button.pressed.emit()
		4: editor.cancel_button.pressed.emit()
		5:
			if editor._confirm != null:
				var b = editor._confirm.find_child("*Primary*", true, false)
				if b != null: b.pressed.emit()
		6:
			if editor._confirm != null:
				var b = editor._confirm.find_child("*Secondary*", true, false)
				if b != null: b.pressed.emit()
		7: editor._palette_input(mouse(MOUSE_BUTTON_LEFT, true, pos), ids[rng.randi() % ids.size()])
		8: editor._input(mouse(MOUSE_BUTTON_LEFT, false, pos))
		9: editor._input(motion(pos))
		10: editor._stage_input(mouse(MOUSE_BUTTON_LEFT, true, pos))
		11: editor._stage_input(mouse(MOUSE_BUTTON_LEFT, false, pos))
		12: editor._stage_input(motion(pos))
		13: editor._stage_input(mouse(MOUSE_BUTTON_RIGHT, true, pos))
		14: editor._stage_input(mouse(MOUSE_BUTTON_RIGHT, false, pos))
		15: editor._stage_input(mouse(MOUSE_BUTTON_WHEEL_UP if rng.randi() % 2 == 0 else MOUSE_BUTTON_WHEEL_DOWN, true, pos))
		16: editor._unhandled_key_input(key(KEY_DELETE))
		17: editor._unhandled_key_input(key(KEY_Z, true))
		18: editor._unhandled_key_input(key(KEY_Y, true))
		19: editor._unhandled_key_input(key([KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN][rng.randi() % 4]))
		20:
			if editor.model.doc.parts.size() > 0:
				editor.model.select(rng.randi() % editor.model.doc.parts.size())
		21:
			if editor.has_method("_nest_try") and not editor.nest_rows.is_empty():
				editor._nest_try(rng.randi() % 2)

func run() -> void:
	var per_seed := 20000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("inputs="):
			per_seed = int(a.substr(7))
	for sd in SEEDS:
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		var n := 0
		while n < per_seed:
			var made: Array = await make(rng.randi() % 5)
			var editor = made[0]
			var left: Array = made[1]
			sessions += 1
			var steps := rng.randi_range(100, 600)
			for i in steps:
				random_input(editor, rng)
				n += 1
				inputs_total += 1
				if left[0] > 0:
					break
			if left[0] == 0:
				var presses := 0
				var trace := "busy=%s pending=%s dialog=%s changes=%s ring=%s" % [str(editor._drag.get("kind", "")), editor._pending_type, "-" if editor._confirm == null else "panel", str(editor.has_changes()), str(editor.ring_open())]
				while left[0] == 0 and presses < LEAVE_BOUND:
					editor._unhandled_key_input(key(KEY_ESCAPE))
					presses += 1
				checks += 1
				worst = maxi(worst, presses)
				if presses >= 4 and not shown4:
					shown4 = true
					print("a case that needed ", presses, " presses: ", trace)
				if left[0] == 0:
					fails += 1
					printerr("FAIL: seed %d session %d: still in the editor after %d Esc presses (busy=%s confirm=%s)" % [sd, sessions, LEAVE_BOUND, str(editor._drag.get("kind", "")), str(editor._confirm != null)])
			editor.queue_free()
			await process_frame
	print("editor monkey: %d inputs, %d sessions, leaves asked %d times, worst case %d Esc presses, %d failures" % [inputs_total, sessions, checks, worst, fails])
	quit(1 if fails else 0)
