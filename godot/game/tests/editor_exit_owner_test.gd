extends SceneTree
# EV-3 Part 0: "no me dejaba salir del editor" (owner, 2026-12-19/20; the notes 154540..154752 are the same editor session).
# The owner's case: the nest editor, a priced edit (a level-up of an owned part), 63 lifetime DNA, the first growth refused (-24).
# The rule from now on: the player can always leave the editor, by the mouse AND by the keyboard (Enter / Esc only), and a refusal says why.
#   godot --headless --audio-driver Dummy --path godot --script res://game/tests/editor_exit_owner_test.gd
# Runs on the package that was played (commit dbc582f1, `-- pkg`: prints the findings and does not fail) and on today's tree (fails on any miss).
const Parts := preload("res://studio/parts_db.gd")
const Studio := preload("res://studio/ui/studio.gd")
const Profile := preload("res://game/stage/profile.gd")
const Genome := preload("res://studio/genome.gd")
var checks := 0
var fails := 0
var report_only := false

func ok(c: bool, msg: String) -> void:
	checks += 1
	if not c:
		fails += 1
		printerr("FAIL: " + msg)
	else:
		print("  ok ", msg)

func _init() -> void:
	report_only = "pkg" in OS.get_cmdline_user_args()
	call_deferred("run")

func key(code: int) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	return e

## A nest world at the owner's point: a first-growth gate (family nest), one starter body, `dna` earned.
func make_world(dna: int) -> Array:
	var w := CporeWorld.new()
	var setup := CporeWorld.default_setup(42)
	setup.terrain = 1
	setup.wild = []
	setup.obstacles = []
	setup["family"] = [Vector2(-4, 2), Vector2(4, 2), Vector2(0, 7)]
	var nests: Array = setup.get("nests", [])
	nests.append({"kind": 0, "x": 0.0, "z": 0.0, "hp": 0.0, "leader": -1, "members": []})
	setup["nests"] = nests
	var rc0: int = w.reset(setup)
	if rc0 != 0:
		return []
	if dna > 0:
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
	return [w, genome, starter]

## A fresh editor in the owner's state with the priced edit made. Returns [editor, left_counter(Array of 1)].
func make_editor(dna: int, priced := true) -> Array:
	var made := make_world(dna)
	var editor := Studio.new()
	editor.nest_world = made[0]
	editor.nest_genome = made[1]
	root.add_child(editor)
	await process_frame
	editor.model.import_doc(made[2])
	editor.set_lang("es")
	var left := [0]
	editor.exit_requested.connect(func() -> void: left[0] += 1)
	if priced:
		editor.nest_choice.select(0)
		editor._nest_try(0)
	else:
		var doc: Dictionary = editor.model.get_doc()
		doc.skin.cA = "#00ff00"
		editor.model.import_doc(doc)
	return [editor, left]

## One input of the alphabet.
func press(editor, sym: String) -> void:
	match sym:
		"ENTER": editor._unhandled_key_input(key(KEY_ENTER))
		"ESC": editor._unhandled_key_input(key(KEY_ESCAPE))
		"DONE": editor.done_button.pressed.emit()
		"CANCEL": editor.cancel_button.pressed.emit()
		"PRIM":
			if editor._confirm != null:
				var b := editor._confirm.find_child("*Primary*", true, false) as Button
				if b != null: b.pressed.emit()
		"SEC":
			if editor._confirm != null:
				var b := editor._confirm.find_child("*Secondary*", true, false) as Button
				if b != null: b.pressed.emit()

## Every input sequence of length <= depth over the alphabet; returns the shortest sequence that leaves, or [] (and counts how many were tried).
func explore(dna: int, priced: bool, alphabet: Array, depth: int) -> Dictionary:
	var tried := 0
	var best: Array = []
	var seqs: Array = [[]]
	for d in depth:
		var next: Array = []
		for s in seqs:
			for a in alphabet:
				next.append(s + [a])
		for s in next:
			var made: Array = await make_editor(dna, priced)
			var editor = made[0]
			for a in s:
				await process_frame
				press(editor, a)
				if made[1][0] > 0:
					break
			tried += 1
			if made[1][0] > 0 and (best.is_empty() or s.size() < best.size()):
				best = s
			editor.queue_free()
			await process_frame
		seqs = next
		if not best.is_empty():
			break
	return {"best": best, "tried": tried}

func run() -> void:
	var probe := make_world(0)
	var need := 60
	if probe.size() > 0:
		var st: Dictionary = probe[0].state()
		need = int(st.social.get("first_growth_dna", 100))      # the package of 2026-12-19 did not export it: it was 100 there
	if probe.size() == 0 or not probe[0].state().social.has("first_growth_dna"):
		need = 100
	var dna := mini(63, need - 1)                                # the owner's 63 of 100 on the package; just below the need on a tree where it is 60
	print("first growth needs %d lifetime DNA; the editor opens with %d" % [need, dna])

	# 1. the owner's state, by the mouse: Done and Cancel each end in a way out
	var made: Array = await make_editor(dna)
	var editor = made[0]
	ok(editor.has_changes() and editor.nest_pending_cost() > 0, "owner's state: a priced edit is pending (%d DNA, balance %d)" % [editor.nest_pending_cost(), int(editor.nest_world.state().social.dna_balance)])
	var snap_before: String = str(hash(editor.nest_world.snapshot()))
	editor.request_cancel(true)
	var secondary := editor._confirm.find_child("*Secondary*", true, false) as Button
	secondary.pressed.emit()
	ok(made[1][0] == 1, "mouse: Cancel -> Discard leaves")
	ok(str(hash(editor.nest_world.snapshot())) == snap_before and editor.applied_genome.is_empty(), "mouse: Cancel restores the entry state exactly (world snapshot unchanged, nothing applied)")
	editor.queue_free()
	await process_frame

	# 2. the refusal says why and offers a way out in the same panel
	made = await make_editor(dna)
	editor = made[0]
	editor.request_done(true)
	var panel = editor._confirm
	ok(panel != null, "Done on a priced change opens a panel")
	var texts: Array = []
	for b in panel.find_children("*", "Button", true, false):
		texts.append((b as Button).text)
	for l in panel.find_children("*", "Label", true, false):
		texts.append((l as Label).text)
	print("  panel: ", texts)
	var all := " ".join(texts)
	ok(not ("-2" in all) and not ("(-" in all), "the panel shows no raw code")
	var prim := panel.find_child("*Primary*", true, false) as Button
	var has_discard: bool = "Descartar" in all
	ok(has_discard, "the panel offers Discard")
	# Enter on the panel presses its default: on the package that was Evolve (refused again, back in the editor)
	var default_text := prim.text if prim != null else ""
	print("  default of the Done panel: '", default_text, "'")
	editor.queue_free()
	await process_frame

	# 3. keyboard only (Enter / Esc): is there any sequence of 8 presses that leaves?
	var kb: Dictionary = await explore(dna, true, ["ENTER", "ESC"], 6)
	print("  keyboard only, priced edit refused: tried ", kb.tried, " sequences, shortest way out: ", kb.best)
	ok(not kb.best.is_empty(), "keyboard only (Enter / Esc, up to 6 presses): the player can leave the editor")
	var kb2: Dictionary = await explore(dna, false, ["ENTER", "ESC"], 4)
	print("  keyboard only, free repaint: tried ", kb2.tried, " sequences, shortest way out: ", kb2.best)
	ok(not kb2.best.is_empty(), "keyboard only, with a free change: the player can leave")
	# 4. mouse alphabet (buttons and panel rows), depth 3
	var ms: Dictionary = await explore(dna, true, ["DONE", "CANCEL", "PRIM", "SEC"], 3)
	print("  mouse only: tried ", ms.tried, " sequences, shortest way out: ", ms.best)
	ok(not ms.best.is_empty(), "mouse only: the player can leave")
	# 5. a keyboard player who never presses anything but Esc
	var esc: Dictionary = await explore(dna, true, ["ESC"], 6)
	print("  Esc only (6 presses): tried ", esc.tried, ", leaves with: ", esc.best)
	ok(not esc.best.is_empty(), "Esc, pressed again and again, leaves the editor")
	# 6. a keyboard player who never presses anything but Enter
	var ent: Dictionary = await explore(dna, true, ["ENTER"], 6)
	print("  Enter only (6 presses): tried ", ent.tried, ", leaves with: ", ent.best)
	print("  (Enter only: leaving by Enter alone is not required when it would spend DNA the player does not have)")

	print("editor exit (owner case): %d checks, %d failures" % [checks, fails])
	quit(0 if (fails == 0 or report_only) else 1)
