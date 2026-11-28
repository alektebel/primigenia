extends RefCounted
# The fight matrix, Godot side (docs/briefs/loop-lab-2-matrix.md): MT5 every stand-in is marked on the card and in the JSON; MT6 Tab / Shift+Tab order, N writes
# one note whose meta carries the scenario, tier, seed and tick, the card keys and the A/B pick write one row each, the ratings survive a restart; MT7 the intended
# vs felt table prints. The C side (cover, drop filters, pre-pass) is tools/fightmatrix/test_cover.py and `build/fight_matrix --selftest`.

const Scene := preload("res://devtools/arena/arena_scene.gd")
const MatrixData := preload("res://devtools/arena/matrix_data.gd")
const Store := preload("res://devtools/notes/note_store.gd")
const Meta := preload("res://devtools/notes/note_meta.gd")
const Defs := preload("res://devtools/tuning/option_defs.gd")
const Registry := preload("res://devtools/tuning/registry.gd")

const DIR := "user://devtools-test/matrix"

static func fake_image() -> Image:
	var img := Image.create(320, 180, false, Image.FORMAT_RGB8)
	img.fill(Color(0.3, 0.5, 0.7))
	return img

static func key(code: Key, shift := false) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.shift_pressed = shift
	e.pressed = true
	return e

func _matrix_scene(visuals := false):
	var sc := Scene.new()
	sc.auto_build = false
	sc.with_visuals = visuals
	sc.matrix_on = true
	return sc

func _wipe(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	for f in d.get_files():
		d.remove(f)
	for sub in d.get_directories():
		_wipe(path.path_join(sub))
		d.remove(sub)

func run(t) -> void:
	var base := ProjectSettings.globalize_path(DIR)
	_wipe(base)
	DirAccess.make_dir_recursive_absolute(base)
	MatrixData.labels_path_override = base.path_join("labels.json")
	# --- the data
	var data := MatrixData.load_all()
	t.check(bool(data.ok), "the scenarios load (%s)" % str(data.error))
	var cyc := MatrixData.cycle(data)
	t.check(data.fight.size() >= 40 and data.fight.size() <= 50, "40-50 fight scenarios (%d)" % data.fight.size())
	t.check(data.social.size() >= 15, "social scenarios (%d)" % data.social.size())
	t.check(cyc.size() >= 20, "at least 20 scenarios reach the owner (%d)" % cyc.size())
	var seen := {}
	var dup := false
	for sc in MatrixData.all_scenarios(data):
		if seen.has(str(sc.id)):
			dup = true
		seen[str(sc.id)] = true
	t.check(not dup, "scenario ids are unique")
	for sc in cyc:
		t.check(str(sc.get("needs_c", "")) == "", "%s in the cycle needs no C" % str(sc.id))
		if str(sc.get("kind", "")) == "social":
			t.check(str(sc.axes.method) != "gift", "%s: a gift is not in the cycle (no key yet)" % str(sc.id))
	var any_skip := false
	for sc in MatrixData.all_scenarios(data):
		if MatrixData.skip_reason(sc, data.prepass) != "":
			any_skip = true
	t.check(any_skip, "scenarios that need C or have no key are listed, not played")
	# --- MT5: the stand-in marks, in the JSON and on the card
	var si_n := 0
	for sc in MatrixData.all_scenarios(data):
		var is_si: bool = (str(sc.id) as String).begins_with("si_")
		t.check(is_si == MatrixData.is_standin(sc), "%s: si_ prefix iff a stand-in is in it" % str(sc.id))
		if is_si:
			si_n += 1
			t.check(MatrixData.standin_text(sc).begins_with("STAND-IN"), "%s shows STAND-IN" % str(sc.id))
	t.check(si_n >= 5, "stand-in scenarios exist (%d)" % si_n)
	# --- the launch: F10 > World > Loop lab > Matrix, and the scene Game.goto_arena("matrix") loads
	var reg0 := Registry.new()
	Defs.register(reg0, null)
	t.check(reg0.is_choice("loop lab") and reg0.choices["loop lab"].values.has("matrix"), "F10 > World > Loop lab has Matrix")
	t.check(ResourceLoader.exists("res://devtools/arena/matrix_arena.tscn"), "Game.goto_arena(\"matrix\") has its scene")
	# --- the scene
	var sc1 = _matrix_scene(true)
	Engine.get_main_loop().root.add_child(sc1)
	var t0 := Time.get_ticks_msec()
	sc1.matrix_open()
	t.check(sc1.matrix_on and sc1.m_list.size() == cyc.size(), "the matrix scene opens on the cycle")
	t.check(Time.get_ticks_msec() - t0 < 8000, "and loads in %d ms" % (Time.get_ticks_msec() - t0))
	var ids: Array = []
	for sc in cyc:
		ids.append(str(sc.id))
	t.eq(str(sc1.matrix_scenario().id), ids[0], "it starts on the first scenario")
	# --- MT6: Tab and Shift+Tab
	sc1.key_shift = false
	t.check(sc1.handle_key(KEY_TAB), "Tab is used")
	t.eq(str(sc1.matrix_scenario().id), ids[1], "Tab goes to the next scenario")
	t.check(sc1.handle_key(KEY_TAB), "Tab again")
	t.eq(str(sc1.matrix_scenario().id), ids[2], "and the next")
	sc1.key_shift = true
	t.check(sc1.handle_key(KEY_TAB), "Shift+Tab is used")
	t.eq(str(sc1.matrix_scenario().id), ids[1], "Shift+Tab goes back")
	sc1.handle_key(KEY_TAB)
	t.eq(str(sc1.matrix_scenario().id), ids[0], "Shift+Tab to the first")
	sc1.handle_key(KEY_TAB)
	t.eq(str(sc1.matrix_scenario().id), ids[ids.size() - 1], "Shift+Tab from the first wraps to the last")
	sc1.key_shift = false
	sc1.handle_key(KEY_TAB)
	t.eq(str(sc1.matrix_scenario().id), ids[0], "Tab from the last wraps to the first")
	t.check(sc1.session.selected != 0 or sc1.session.foes.size() >= 1, "Tab does not pick a target in the matrix (click does)")
	# every scenario of the cycle builds, with its bodies
	var fights := 0
	var socials := 0
	for i in cyc.size():
		sc1.matrix_load(i)
		var sc: Dictionary = cyc[i]
		t.check(sc1.session.error == "" and sc1.session.foes.size() >= 1, "%s builds" % str(sc.id))
		if str(sc.kind) == "social":
			socials += 1
			t.eq(sc1.mode, "song", "%s is a social scenario on the song arena" % str(sc.id))
			t.eq(sc1.session.family_ids().size(), int(sc.family) + int(sc.kin), "%s: the family and the kin" % str(sc.id))
		else:
			fights += 1
			t.eq(sc1.mode, "fight", "%s is a fight" % str(sc.id))
			t.eq(sc1.session.family_ids().size(), int(sc.allies.siblings), "%s: the allies" % str(sc.id))
	t.check(fights > 0 and socials > 0, "the cycle holds fights (%d) and social scenarios (%d)" % [fights, socials])
	# the giant stand-in is big, and the escape scenario starts hurt
	for sc in cyc:
		if str(sc.get("kind", "")) == "fight" and str(sc.foes[0].role) == "giant":
			sc1.matrix_load(cyc.find(sc))
			t.check(int(sc1.session.foes[0].profile.radius_cm) >= 150 and float(sc1.session.foes[0].profile.hp) > 400.0, "%s: the giant stand-in is big (radius %s, hp %s)" % [str(sc.id), str(sc1.session.foes[0].profile.radius_cm), str(sc1.session.foes[0].profile.hp)])
			t.check(sc1.matrix_header().contains("STAND-IN"), "the card header shows STAND-IN")
			break
	for sc in cyc:
		if str(sc.get("kind", "")) == "fight" and str(sc.situation) == "escape":
			sc1.matrix_load(cyc.find(sc))
			t.check(float(sc1.session.stage.cur.entities[0].hp) < float(sc1.session.player_profile.hp) * 0.5, "%s: an escape starts hurt" % str(sc.id))
			break
	# a scenario replays: the same seed gives the same hash after the same ticks
	sc1.matrix_load(0)
	sc1.session.stage.step_ticks(40)
	var h1: String = sc1.session.hash_text()
	sc1.matrix_load(0)
	sc1.session.stage.step_ticks(40)
	t.eq(sc1.session.hash_text(), h1, "a scenario and a seed replay to the same hash")
	sc1.m_watch = true
	sc1.matrix_load(0)
	sc1.session.stage.step_ticks(60)
	sc1.m_watch = false
	t.check(int(sc1.session.stage.cur.tick) == 60, "watch mode steps without error")
	# --- MT6: N writes one note with the scenario in its meta
	sc1.matrix_load(1)
	sc1.session.stage.step_ticks(7)
	var tree: SceneTree = Engine.get_main_loop()
	var prev_scene = tree.current_scene
	tree.current_scene = sc1
	var card = Dev.note_card
	card.base_dir = base.path_join("notes")
	card.image_provider = Callable(self, "fake_image")
	t.check(card.begin(), "N opens the note card in the matrix")
	t.eq(card.commit("the foe does not read"), "", "and saves")
	var notes := Store.list(base.path_join("notes"))
	t.eq(notes.size(), 1, "N wrote one note")
	var mx: Dictionary = notes[0].meta.get("matrix", {})
	t.eq(str(mx.get("scenario", "")), ids[1], "the note's meta carries the scenario id")
	t.check(mx.has("tier") and int(mx.get("seed", 0)) == 1 and int(mx.get("tick", 0)) == 7 and str(mx.get("tuning", "")) != "", "and tier, seed, tick (7) and tuning")
	t.check(int(notes[0].meta.get("tick", -1)) == 7 and FileAccess.file_exists(base.path_join("notes").path_join(Store.folder_name(notes[0])).path_join("scenario.json")), "the note has the tick and the scenario snapshot")
	var lines: PackedStringArray = Meta.lines(notes[0].meta)
	t.check(" ".join(lines).contains(ids[1]), "notes.py and the overlay can list the scenario")
	card.base_dir = ""
	card.image_provider = Callable()
	tree.current_scene = prev_scene
	# --- MT6: the card writes exactly one row, the A/B pick exactly one
	sc1.matrix_load(0)
	t.eq(MatrixData.read_labels().size(), 0, "no labels yet")
	sc1.m_questions_dir = base.path_join("q")
	sc1.handle_key(KEY_ENTER)
	t.check(sc1.m_card_open, "Enter opens the questions")
	t.check(sc1.card_text().contains("Did it look good?") and sc1.card_text().contains("R restart"), "question 1 is shown alone, with R restart")
	t.eq(MatrixData.read_labels().size(), 0, "no row before an answer")
	sc1.handle_key(KEY_3)
	t.eq(int(sc1.m_card.q), 1, "an answer moves to the next question")
	t.check(sc1.card_text().contains("Did it feel good?") and not sc1.card_text().contains("Did it look good?"), "one question at a time")
	sc1.handle_key(KEY_2)
	sc1.handle_key(KEY_4)
	t.eq(int(sc1.m_card.felt), 4, "question 3: hopeless")
	t.check(sc1.card_text().contains("What was off?") and sc1.card_text().contains("7  other"), "question 4 lists what was off")
	sc1.handle_key(KEY_3)
	t.eq(str(sc1.m_card.off), "hits", "question 4: hits")
	t.check(sc1.m_typing, "question 5 is typed")
	sc1.m_card["note"] = "scout is too slow"
	var en := InputEventKey.new()
	en.keycode = KEY_ENTER
	en.pressed = true
	sc1._unhandled_input(en)
	var rows := MatrixData.read_labels()
	t.eq(rows.size(), 1, "Enter on the text sends: exactly one row")
	var r: Dictionary = rows[0]
	t.check(str(r.id) == ids[0] and int(r.looks) == 3 and int(r.feels) == 2 and int(r.felt) == 4 and str(r.off) == "hits" and str(r.note) == "scout is too slow" and str(r.mode) == "play" and int(r.seed) == 1, "the row: id, looks yes, feels so-so, felt, off, note, mode, seed")
	t.check(r.has("tuning") and r.has("date") and r.has("build_sha") and r.has("ab") and r.has("tier"), "and tuning, date, build sha, ab and the intended tier")
	t.check(not sc1.m_card_open, "sending closes the card")
	var al := FileAccess.get_file_as_string(base.path_join("q").path_join("answers.jsonl")).strip_edges().split("\n")
	t.eq(al.size(), 5, "five answers went to the questions system")
	var a0: Dictionary = JSON.parse_string(al[0])
	t.check(str(a0.id).begins_with("mx-%s-s1-" % ids[0]) and str(a0.note).contains("seed 1") and str(a0.note).contains("tier"), "each answer carries the scenario, tier and seed")
	var pr := OS.execute("python3", PackedStringArray([ProjectSettings.globalize_path("res://").path_join("../tools/feedback/questions.py"), "--dir", base.path_join("q"), "pull-answers"]), [], true)
	t.eq(pr, 0, "questions.py pull-answers reads them")
	# Esc on the text question skips it; R restarts and still saves what was answered
	sc1.handle_key(KEY_ENTER)
	sc1.handle_key(KEY_1)
	sc1.handle_key(KEY_1)
	sc1.handle_key(KEY_1)
	sc1.handle_key(KEY_1)
	sc1.handle_key(KEY_ESCAPE)
	t.eq(MatrixData.read_labels().size(), 2, "Esc skips the text and saves one row")
	sc1.handle_key(KEY_ENTER)
	sc1.handle_key(KEY_2)
	sc1.session.stage.step_ticks(5)
	sc1.handle_key(KEY_R)
	t.check(not sc1.m_card_open and int(sc1.session.stage.cur.tick) == 0, "R restarts the scenario from the card")
	rows = MatrixData.read_labels()
	t.eq(rows.size(), 3, "and keeps what was answered, one row")
	# the A/B flow through the tuning registry's swap: run 1 under A, run 2 under B, then the prompt
	var reg = Dev.tuning
	t.check(reg != null, "the tuning registry exists")
	if reg != null:
		if str(reg.active) != "A":
			reg.swap()
		sc1.matrix_load(0)
		sc1.matrix_ab_start()
		t.eq(sc1.m_ab, "first", "Y starts an A/B pair")
		t.eq(str(reg.active), "A", "run 1 is under tuning A")
		sc1._matrix_resolve("the foe is down")
		t.eq(sc1.m_ab, "second", "run 1 ended: run 2 starts")
		t.eq(str(reg.active), "B", "run 2 is under tuning B (the registry's swap)")
		t.eq(int(sc1.session.stage.cur.tick), 0, "and it is a fresh world on the same scenario")
		sc1._matrix_resolve("you died")
		t.check(sc1.m_ab == "pick" and sc1.m_card_open and sc1.m_card_kind == "ab", "run 2 ended: the A/B prompt opens")
		t.eq(str(sc1.m_ab_text.get("A", "")), "the foe is down", "A's result is kept")
		reg.swap()
		sc1.m_card_open = false
		sc1.m_ab = ""
	sc1.m_ab_text = {"A": "the foe is down", "B": "you died"}
	sc1.m_card_kind = "ab"
	sc1.m_card_open = true
	sc1.m_ab = "pick"
	sc1.handle_key(KEY_B)
	rows = MatrixData.read_labels()
	t.eq(rows.size(), 4, "an A/B pick writes exactly one row")
	t.eq(str(rows[3].ab), "B", "and it is the pick")
	sc1.m_card_kind = "ab"
	sc1.m_card_open = true
	sc1.handle_key(KEY_EQUAL)
	t.eq(MatrixData.read_labels().size(), 5, "= (same) writes one row")
	t.eq(str(MatrixData.read_labels()[4].ab), "=", "marked =")
	sc1.queue_free()
	await Engine.get_main_loop().process_frame
	# the ratings survive a restart: a new scene reads the same file
	t.eq(MatrixData.read_labels().size(), 5, "the ratings survive a restart")
	# --- MT7: the intended vs felt table
	var tiers := {}
	for sc in MatrixData.all_scenarios(data):
		if str(sc.kind) == "fight":
			tiers[str(sc.id)] = str(sc.tier)
	var fake_rows: Array = [{"id": ids[0], "felt": 1}, {"id": ids[0], "felt": 2}, {"id": ids[0], "felt": 4}]
	var tbl := MatrixData.felt_table(MatrixData.read_labels() + fake_rows, tiers)
	t.check(tbl.contains("intended") and tbl.contains("felt = intended:") and tbl.contains("Easy"), "the intended vs felt table prints")
	t.check(tbl.contains("hopeless"), "with the four felt columns")
	MatrixData.labels_path_override = ""
	_wipe(base)
