extends SceneTree
# ED-2 skip audit: every sequence that makes the player wait can be skipped: any key, click or gamepad button (Esc always), from its first frame,
# a key held from before does not skip it, and the end state after a skip equals the end state of the full run.
#   godot --headless --audio-driver Dummy --path godot --script res://game/tests/skip_test.gd
const Gate := preload("res://ui/skip_gate.gd")
const Sheet := preload("res://game/tests/hatch_sheet.gd")
var checks := 0
var fails := 0

func ok(c: bool, m: String) -> void:
	checks += 1
	if not c:
		fails += 1
		printerr("FAIL: ", m)

func key(code: int, pressed := true, echo := false) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = pressed
	e.echo = echo
	return e

func click() -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.pressed = true
	e.button_index = MOUSE_BUTTON_LEFT
	return e

func pad() -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.pressed = true
	e.button_index = JOY_BUTTON_A
	return e

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	t_gate()
	await t_hatch()
	await t_opening()
	await t_end_card()
	t_death()
	print("skip tests: %d checks, %d failures" % [checks, fails])
	quit(1 if fails else 0)

func t_gate() -> void:
	var g = Gate.new()
	g.held_override_keys = [KEY_ENTER, KEY_W]
	g.begin()
	ok(g.wants_skip(key(KEY_SPACE)), "gate: a fresh key press skips")
	ok(not g.wants_skip(key(KEY_SPACE, true, true)), "gate: auto-repeat never skips")
	ok(not g.wants_skip(key(KEY_SPACE, false)), "gate: a release never skips")
	ok(g.wants_skip(click()), "gate: a click skips")
	ok(g.wants_skip(pad()), "gate: a gamepad button skips")
	ok(g.wants_skip(key(KEY_ESCAPE)), "gate: Esc skips")
	ok(not g.wants_skip(key(KEY_ENTER)), "gate: Enter held from before the sequence does not skip it")
	ok(not g.wants_skip(key(KEY_W)), "gate: W held from before does not skip it")
	ok(not g.wants_skip(key(KEY_W, false)), "gate: its release is not a skip")
	ok(g.wants_skip(key(KEY_W)), "gate: after the release the same key counts again")
	ok(g.wants_skip(key(KEY_ENTER, false)) == false and g.wants_skip(key(KEY_ENTER)), "gate: Enter counts after its release")
	ok(Gate.hint() != "" and Gate.hint(true) != "", "gate: the hint exists")
	for lang in ["es", "en"]:
		root.get_node("Game").settings["language"] = lang
		ok(Gate.hint().to_lower().contains("salt" if lang == "es" else "skip"), "gate: hint is in " + lang + ": " + Gate.hint())

func _hatch_state(isl, host, cam, cam0, seq_finished: Array) -> Dictionary:
	return {"finished": seq_finished.size(), "host_visible": host.visible, "host_scale": host.scale.is_equal_approx(Vector3.ONE),
		"cam_back": cam.global_transform.origin.distance_to(cam0.origin) < 0.001, "chase": isl.chase_enabled}

func _hatch_run(skip_at: float, ev: InputEvent) -> Dictionary:
	var sh = Sheet.new()
	sh.Genomes = load("res://devtools/zoo/zoo_genomes.gd")
	sh.ActorHost = load("res://game/actors/actor_host.gd")
	var Seq = load("res://game/stage/hatch_sequence.gd")
	Seq.version = "current"
	var isl = Sheet.FakeIsland.new()
	root.add_child(isl)
	var cam := Camera3D.new()
	isl.add_child(cam)
	cam.position = Vector3(2.0, 2.0, -4.0)
	cam.look_at(Vector3(0, 0.4, 0))
	isl.camera = cam
	var host = sh.make_host(isl, sh.body_genome("starter"))
	isl.hosts[0] = host
	var cam0 := cam.global_transform
	var seq = Seq.new()
	var fin := []
	seq.finished.connect(func() -> void: fin.append(1))
	seq.start(isl, true)
	seq.set_process(false)
	var hint_there: bool = seq._hint != null and seq._hint.visible and seq._hint.text != ""
	var t := 0.0
	var sent := false
	if skip_at == 0.0 and ev != null:
		seq._input(ev)
		sent = true
	while not seq.done and t < Seq.DURATION + 1.0:
		seq._process(1.0 / 30.0)
		t += 1.0 / 30.0
		if not sent and ev != null and t >= skip_at:
			seq._input(ev)
			sent = true
	var st := _hatch_state(isl, host, cam, cam0, fin)
	st["skipped"] = seq.skipped
	st["hint"] = hint_there
	isl.queue_free()
	return st

func t_hatch() -> void:
	var full := _hatch_run(99.0, null)
	ok(full.finished == 1 and full.host_visible and full.host_scale and full.cam_back and full.chase, "hatch: the full run hands everything back")
	ok(full.hint, "hatch: the hint is on screen from the first frame")
	var names := ["key", "click", "gamepad", "Esc"]
	var evs := [key(KEY_SPACE), click(), pad(), key(KEY_ESCAPE)]
	for i in 4:
		for when in [0.0, 1.8, 3.5]:         # the first frame, half way, the last moments (DURATION 3.6)
			var st := _hatch_run(when, evs[i])
			var same: bool = st.finished == 1 and st.host_visible == full.host_visible and st.host_scale == full.host_scale and st.cam_back == full.cam_back and st.chase == full.chase
			ok(same and st.skipped, "hatch: %s at %.1f s lands in the full run's end state" % [names[i], when])
	# a key held from before does not skip
	var HeldSeq = load("res://game/stage/hatch_sequence.gd")
	var sh = Sheet.new()
	sh.Genomes = load("res://devtools/zoo/zoo_genomes.gd")
	sh.ActorHost = load("res://game/actors/actor_host.gd")
	var isl = Sheet.FakeIsland.new()
	root.add_child(isl)
	var cam := Camera3D.new()
	isl.add_child(cam)
	isl.camera = cam
	isl.hosts[0] = sh.make_host(isl, sh.body_genome("starter"))
	var seq = HeldSeq.new()
	seq.gate.held_override_keys = [KEY_ENTER]
	seq.start(isl, true)
	seq.gate.held_override_keys = [KEY_ENTER]
	seq.gate.begin()
	seq.set_process(false)
	seq._input(key(KEY_ENTER))
	ok(not seq.done, "hatch: Enter held from before (the editor's Done) does not skip it")
	seq._input(key(KEY_ENTER, false))
	seq._input(key(KEY_ENTER))
	ok(seq.done, "hatch: after releasing it, a new press does")
	isl.queue_free()
	await process_frame

func t_opening() -> void:
	var game = root.get_node("Game")
	game.persist_settings = false
	game.settings["force_opening"] = true
	game.settings["language"] = "en"
	var results := {}
	for mode in ["full", "first", "mid", "last", "joy", "click"]:
		var m = load("res://game/menu/main_menu.tscn").instantiate()
		root.add_child(m)
		await process_frame
		var s = m.start
		if s == null or not s.opening_active:
			ok(false, "opening: starts (%s)" % mode)
			m.queue_free()
			continue
		if mode == "full":
			ok(s._skip_hint != null and s._skip_hint.text.contains("skip"), "opening: the skip hint is on screen from the first frame")
		var sent := false
		var n := 0
		var ev: InputEvent = key(KEY_SPACE)
		if mode == "joy":
			ev = pad()
		elif mode == "click":
			ev = click()
		while s.opening_active and n < 2000:
			if not sent:
				if mode in ["first", "joy", "click"] or (mode == "mid" and s.opening_t >= 2.0) or (mode == "last" and s.opening_t >= 4.0):
					s._input(ev)
					sent = true
			await process_frame
			n += 1
		results[mode] = {"done": not s.opening_active, "text": s._text_a.duplicate(), "planet": s._planet_a}
		ok(results[mode].done, "opening: %s ends (%d frames)" % [mode, n])
		m.queue_free()
		await process_frame
	for mode in results:
		var a: Dictionary = results[mode]
		var b: Dictionary = results["full"]
		ok(a.text == b.text and is_equal_approx(a.planet, b.planet), "opening: %s lands in the full run's end state (text %s planet %s)" % [mode, str(a.text), str(a.planet)])
	game.settings["force_opening"] = false

func t_end_card() -> void:
	var Card = load("res://ui/end_card.gd")
	var cases := [["Esc", key(KEY_ESCAPE)], ["Enter", key(KEY_ENTER)], ["Space", key(KEY_SPACE)], ["gamepad A", pad()]]
	for c in cases:
		for when in [0, 6, 20]:           # the first frame, in the fade, after it
			var card = Card.new()
			root.add_child(card)
			await process_frame
			card.show_card()
			for i in when:
				await process_frame
			var kept := []
			card.keep_playing.connect(func() -> void: kept.append(1))
			card.handle_input(c[1])
			ok(not card.open and kept.size() == 1 and not root.get_node("Game").modal_open, "end card: %s after %d frames keeps playing and releases the modal" % [c[0], when])
			card.queue_free()
			await process_frame
	var card2 = Card.new()
	root.add_child(card2)
	await process_frame
	card2.show_card()
	card2.handle_input(key(KEY_Z))
	ok(card2.open, "end card: a stray letter does not dismiss the decision card")
	card2.keep()
	card2.queue_free()
	await process_frame

func t_death() -> void:
	var S = load("res://game/stage/stage_ui.gd").new()
	S._dying = true
	S._death_clock = 0.0
	S._death_gate.begin()
	S._input(key(KEY_SPACE))
	ok(S._death_clock > 2.6, "death fog: a key press ends it at once (clock %.2f > 2.6)" % S._death_clock)
	for i in 3:
		S._death_clock = 0.0
		S._input([click(), pad(), key(KEY_ESCAPE)][i])
		ok(S._death_clock > 2.6, "death fog: " + ["click", "gamepad", "Esc"][i])
	S._death_clock = 0.0
	S._death_gate.held_override_keys = [KEY_W]
	S._death_gate.begin()
	S._input(key(KEY_W))
	ok(S._death_clock == 0.0, "death fog: W held while dying does not skip it")
	S._dying = false
	S._death_clock = 0.0
	ok(not S.skip_death() and S._death_clock == 0.0, "death fog: nothing to skip when not dying")
	S.free()
